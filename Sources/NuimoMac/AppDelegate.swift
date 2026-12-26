import AppKit
import ApplicationServices
import NuimoCore
import os

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let keepAwakeKey = "keepAwake"

    private let log = Logger(subsystem: "com.p2lab.nuimo-mac", category: "app")
    private let connection = NuimoConnection()
    private lazy var display = Display(keepsAwake: UserDefaults.standard.bool(forKey: Self.keepAwakeKey)) {
        [connection] in connection.write($0)
    }
    private var volumeDial = VolumeDial()
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [Self.keepAwakeKey: true])

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "dial.low", accessibilityDescription: "nuimo-mac")
        item.button?.appearsDisabled = true
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item

        // scripts/install.sh waits for this line.
        log.notice("started build \(Self.build, privacy: .public), accessibility \(AXIsProcessTrusted() ? "granted" : "missing", privacy: .public)")

        connection.onStateChange = { [weak self] in self?.connectionChanged(to: $0) }
        connection.onInput = { [weak self] in self?.handle($0) }
        connection.start()
    }

    private func connectionChanged(to state: NuimoConnection.State) {
        statusItem?.button?.appearsDisabled = state != .connected
        state == .connected ? display.connected() : display.disconnected()
    }

    // MARK: Input

    private func handle(_ input: NuimoInput) {
        switch input {
        case .dial(let units): turn(units)
        case .button, .swipe, .tap, .hold: log.info("not mapped yet: \(String(describing: input), privacy: .public)")
        }
    }

    private func turn(_ units: Int) {
        let start = ContinuousClock.now
        let now = ProcessInfo.processInfo.systemUptime
        if let current = SystemVolume.current {
            let volume = volumeDial.turn(units, at: now, current: { current })
            SystemVolume.set(volume)
            let elapsed = ContinuousClock.now - start
            display.show(.level(volume))
            log.debug("dial \(units, privacy: .public) volume \(volume, format: .fixed(precision: 3), privacy: .public) took \(elapsed / .microseconds(1), format: .fixed(precision: 0), privacy: .public) µs")
        } else {
            let presses = volumeDial.keyPresses(for: units, at: now)
            for _ in 0..<abs(presses) { (presses > 0 ? MediaKey.volumeUp : .volumeDown).press() }
        }
    }

    // MARK: Menu

    private static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
    }

    private var status: String {
        switch connection.state {
        case .bluetoothOff: "Bluetooth is off"
        case .unauthorized: "Bluetooth is not allowed for this app"
        case .searching, .connecting: "Searching. Press the Nuimo once."
        case .connected: connection.battery.map { "Connected, battery \($0) %" } ?? "Connected"
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: status, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let keepAwake = menu.addItem(withTitle: "Keep awake", action: #selector(toggleKeepAwake), keyEquivalent: "")
        keepAwake.target = self
        keepAwake.state = display.keepsAwake ? .on : .off
        keepAwake.toolTip = "Keeps the dial responsive when idle. Uses more battery."
        if !AXIsProcessTrusted() {
            let grant = menu.addItem(withTitle: "Grant Accessibility Access…",
                                     action: #selector(grantAccessibility), keyEquivalent: "")
            grant.target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Build \(Self.build)", action: nil, keyEquivalent: "")
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func toggleKeepAwake() {
        display.keepsAwake.toggle()
        UserDefaults.standard.set(display.keepsAwake, forKey: Self.keepAwakeKey)
    }

    @objc private func grantAccessibility() {
        // The literal value of kAXTrustedCheckOptionPrompt, which Swift 6 rejects as mutable global state.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
}
