import CoreBluetooth
import NuimoCore
import os

/// Finds the Nuimo, keeps it connected and passes its input on.
@MainActor
final class NuimoConnection: NSObject {
    enum State: Equatable {
        case bluetoothOff, unauthorized, searching, connecting, connected
    }

    @MainActor
    private enum ID {
        static let battery = CBUUID(string: "2A19")
        static let picture = CBUUID(string: "F29B1524-CB19-40F3-BE5C-7241ECB82FD1")
        static let touch = CBUUID(string: "F29B1527-CB19-40F3-BE5C-7241ECB82FD2")
        static let dial = CBUUID(string: "F29B1528-CB19-40F3-BE5C-7241ECB82FD2")
        static let button = CBUUID(string: "F29B1529-CB19-40F3-BE5C-7241ECB82FD2")
        // Only the characteristics above are discovered, on purpose: one of the others
        // reboots the Nuimo into firmware-update mode when written.

        static let batteryService = CBUUID(string: "180F")
        static let informationService = CBUUID(string: "180A")
        static let pictureService = CBUUID(string: "F29B1523-CB19-40F3-BE5C-7241ECB82FD1")
        static let sensorService = CBUUID(string: "F29B1525-CB19-40F3-BE5C-7241ECB82FD2")

        static let characteristics = [
            batteryService: [battery],
            pictureService: [picture],
            sensorService: [touch, dial, button],
        ]
    }

    private static let knownNuimoKey = "knownNuimo"

    private(set) var state = State.bluetoothOff {
        didSet {
            guard state != oldValue else { return }
            log.notice("state \(String(describing: self.state), privacy: .public)")
            onStateChange(state)
        }
    }
    private(set) var battery: Int? {
        didSet {
            if let battery, battery != oldValue { onBatteryChange(battery) }
        }
    }

    var onStateChange: (State) -> Void = { _ in }
    var onInput: (NuimoInput) -> Void = { _ in }
    var onBatteryChange: (Int) -> Void = { _ in }

    private let log = Logger(subsystem: "com.p2lab.nuimo-mac", category: "bluetooth")
    private var central: CBCentralManager?
    private var nuimo: CBPeripheral?
    private var pictureCharacteristic: CBCharacteristic?
    private var batteryCharacteristic: CBCharacteristic?
    private var batteryReadAt = ContinuousClock.now
    private var reportsDial = false

    func start() {
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func write(_ picture: [UInt8]) {
        guard state == .connected, let nuimo, let pictureCharacteristic else { return }
        nuimo.writeValue(Data(picture), for: pictureCharacteristic, type: .withoutResponse)

        // It is unknown whether the Nuimo announces every change, so ask once an hour as well.
        if let batteryCharacteristic, ContinuousClock.now - batteryReadAt > .seconds(3600) {
            batteryReadAt = .now
            nuimo.readValue(for: batteryCharacteristic)
        }
    }

    /// macOS should complete a pending request after sleep by itself; asking again is harmless.
    func macWokeUp() {
        guard state != .connected else { return }
        findNuimo()
    }

    /// Asking for a known Nuimo needs no scan, and the request has no timeout: macOS
    /// completes it whenever the Nuimo shows up.
    private func findNuimo() {
        guard let central, central.state == .poweredOn else { return }
        if let saved = UserDefaults.standard.string(forKey: Self.knownNuimoKey).flatMap(UUID.init(uuidString:)),
           let known = central.retrievePeripherals(withIdentifiers: [saved]).first {
            connect(known)
        } else {
            state = .searching
            central.scanForPeripherals(withServices: [ID.batteryService, ID.informationService])
        }
    }

    private func connect(_ peripheral: CBPeripheral) {
        nuimo = peripheral
        peripheral.delegate = self
        state = .connecting
        central?.connect(peripheral)
    }

    /// The services are discovered in any order, so both parts have to be there.
    private func checkIfUsable() {
        if reportsDial, pictureCharacteristic != nil { state = .connected }
    }

    private func reset() {
        nuimo = nil
        pictureCharacteristic = nil
        batteryCharacteristic = nil
        reportsDial = false
        battery = nil
    }
}

extension NuimoConnection: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            findNuimo()
        case .unauthorized:
            reset()
            state = .unauthorized
        default:
            reset()
            state = .bluetoothOff
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        guard name == "Nuimo", nuimo == nil else { return }
        central.stopScan()
        connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: Self.knownNuimoKey)
        peripheral.discoverServices(Array(ID.characteristics.keys))
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        log.error("connecting failed: \(error?.localizedDescription ?? "unknown", privacy: .public)")
        reset()
        state = .searching
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.nuimo == nil else { return }
            self.findNuimo()
        }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        log.notice("disconnected: \(error?.localizedDescription ?? "no error", privacy: .public)")
        reset()
        guard central.state == .poweredOn else { return }
        connect(peripheral)
    }
}

extension NuimoConnection: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics(ID.characteristics[service.uuid], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case ID.picture:
                pictureCharacteristic = characteristic
                checkIfUsable()
            case ID.battery:
                batteryCharacteristic = characteristic
                batteryReadAt = .now
                peripheral.readValue(for: characteristic)
                peripheral.setNotifyValue(true, for: characteristic)
            default:
                // Never read these: a read returns 0, which would look like a swipe.
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            log.error("subscribing to \(characteristic.uuid, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        } else if characteristic.uuid == ID.dial {
            reportsDial = true
            checkIfUsable()
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        let bytes = [UInt8](data)
        let input: NuimoInput?
        switch characteristic.uuid {
        case ID.battery:
            battery = bytes.first.map(Int.init)
            return
        case ID.dial: input = .dial(bytes)
        case ID.button: input = .button(bytes)
        case ID.touch: input = .touch(bytes)
        default: return
        }
        if let input { onInput(input) }
    }
}
