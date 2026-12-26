import AppKit
import ApplicationServices
import NuimoCore
import os
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let keepAwakeKey = "keepAwake"

    private let log = Logger(subsystem: "com.p2lab.nuimo-mac", category: "app")
    private let connection = NuimoConnection()
    private lazy var display = Display(keepsAwake: UserDefaults.standard.bool(forKey: Self.keepAwakeKey)) {
        [connection] in connection.write($0)
    }
    private let systemVolume = SystemVolume()
    private var volumeDial = VolumeDial()
    private var button = ButtonPress()
    private let settings = ConfigStore()
    private let commands = CommandRunner()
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
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(screenTurnedOff), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(screenTurnedOn), name: NSWorkspace.screensDidWakeNotification, object: nil)

        workspace.addObserver(self, selector: #selector(macWokeUp), name: NSWorkspace.didWakeNotification, object: nil)

        loadConfig()
        systemVolume.start()
        connection.onBatteryChange = { [log] in
            log.notice("battery \($0, privacy: .public) %")
            BatteryLog.add("battery", "\($0)")
        }
        BatteryLog.add("app", "started")
        connection.start()
    }

    private func connectionChanged(to state: NuimoConnection.State) {
        statusItem?.button?.appearsDisabled = state != .connected
        BatteryLog.add("connection", "\(state)")
        state == .connected ? display.connected() : display.disconnected()
        button.cancel()
    }

    @objc private func macWokeUp() {
        log.notice("the Mac woke up")
        BatteryLog.add("mac", "woke up")
        connection.macWokeUp()
    }

    @objc private func screenTurnedOff() {
        log.notice("screen off, the Nuimo may sleep")
        BatteryLog.add("screen", "off")
        display.isScreenOn = false
    }

    @objc private func screenTurnedOn() {
        log.notice("screen on")
        BatteryLog.add("screen", "on")
        display.isScreenOn = true
    }

    // MARK: Input

    private var uptime: Double { ProcessInfo.processInfo.systemUptime }

    private func handle(_ input: NuimoInput) {
        switch input {
        case .dial(let units):
            turn(units)
        case .button(isDown: true):
            let holdAt = button.down(at: uptime, holdSeconds: settings.config.holdSeconds)
            DispatchQueue.main.asyncAfter(deadline: .now() + (holdAt - uptime)) { [weak self] in
                guard let self, let gesture = self.button.holdIsDue(at: self.uptime) else { return }
                self.perform(gesture)
            }
        case .button(isDown: false):
            if let gesture = button.up(at: uptime) { perform(gesture) }
        case .swipe, .tap, .hold:
            if let gesture = Gesture(input) { perform(gesture) }
        }
    }

    private func perform(_ gesture: Gesture) {
        let action = settings.config.action(for: gesture)
        log.notice("\(gesture.rawValue, privacy: .public) -> \(String(describing: action), privacy: .public)")
        switch action {
        case .none: break
        case .playPause: press(.playPause, showing: .playPause)
        case .nextTrack: press(.next, showing: .next)
        case .previousTrack: press(.previous, showing: .previous)
        case .mute: toggleMute()
        case .command(let command): run(command, showing: .command(for: gesture))
        }
    }

    private func press(_ key: MediaKey, showing icon: LEDPicture) {
        guard AXIsProcessTrusted() else {
            log.error("Accessibility is missing, media keys do not work")
            display.show(.error)
            return
        }
        key.press()
        display.show(icon)
    }

    private func toggleMute() {
        systemVolume.toggleMute { [weak self] isMuted in
            guard let self else { return }
            switch isMuted {
            case true?: self.display.show(.mute)
            case false?: self.display.show(.level(self.systemVolume.current ?? 0))
            case nil: self.press(.mute, showing: .mute)
            }
        }
    }

    private func run(_ command: String, showing icon: LEDPicture) {
        let hasStarted = commands.run(command, timeout: settings.config.commandTimeoutSeconds) { [weak self] result in
            DispatchQueue.main.async { self?.commandEnded(result) }
        }
        if hasStarted {
            display.show(icon)
        } else {
            log.notice("ignored, another command is still running")
        }
    }

    private func commandEnded(_ result: CommandRunner.Result) {
        if case .succeeded(let output) = result {
            log.notice("command done: \(output, privacy: .public)")
        } else {
            log.error("command \(String(describing: result), privacy: .public)")
            display.show(.error)
        }
    }

    private func turn(_ units: Int) {
        let received = ContinuousClock.now
        let now = uptime
        if let current = systemVolume.current {
            let volume = volumeDial.turn(units, at: now, current: { current })
            systemVolume.set(volume, requested: received)
            display.show(.level(volume))
        } else {
            let presses = volumeDial.keyPresses(for: units, at: now)
            for _ in 0..<abs(presses) { (presses > 0 ? MediaKey.volumeUp : .volumeDown).press() }
        }
        log.debug("dial \(units, privacy: .public)")
    }

    private func loadConfig() {
        settings.load()
        volumeDial.speed = settings.config.dialSpeed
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
        keepAwake.toolTip = "Keeps the dial responsive while the screen is on. Uses more battery."
        let login = menu.addItem(withTitle: "Open at Login", action: #selector(toggleOpenAtLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        if !AXIsProcessTrusted() {
            let grant = menu.addItem(withTitle: "Grant Accessibility Access…",
                                     action: #selector(grantAccessibility), keyEquivalent: "")
            grant.target = self
        }
        menu.addItem(.separator())
        if let problem = settings.problem {
            let item = menu.addItem(withTitle: "Config error: \(problem)", action: nil, keyEquivalent: "")
            item.toolTip = "The last working config stays in effect."
        }
        menu.addItem(withTitle: "Edit Config…", action: #selector(editConfig), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Reload Config", action: #selector(reloadConfig), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Build \(Self.build)", action: nil, keyEquivalent: "")
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func toggleKeepAwake() {
        display.keepsAwake.toggle()
        UserDefaults.standard.set(display.keepsAwake, forKey: Self.keepAwakeKey)
        BatteryLog.add("keepAwake", display.keepsAwake ? "on" : "off")
    }

    @objc private func toggleOpenAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
            log.notice("open at login: \(SMAppService.mainApp.status == .enabled ? "on" : "off", privacy: .public)")
        } catch {
            log.error("open at login failed: \(error.localizedDescription, privacy: .public)")
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }

    @objc private func editConfig() { settings.edit() }
    @objc private func reloadConfig() { loadConfig() }

    @objc private func grantAccessibility() {
        // The literal value of kAXTrustedCheckOptionPrompt, which Swift 6 rejects as mutable global state.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
}
