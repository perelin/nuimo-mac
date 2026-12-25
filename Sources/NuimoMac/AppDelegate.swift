import AppKit
import ApplicationServices
import os

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let log = Logger(subsystem: "com.p2lab.nuimo-mac", category: "app")
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "dial.low", accessibilityDescription: "nuimo-mac")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item

        // scripts/install.sh reads this line to prove that a grant survives a rebuild.
        log.notice("started build \(Self.build, privacy: .public), accessibility \(AXIsProcessTrusted() ? "granted" : "missing", privacy: .public)")
    }

    private static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: "nuimo-mac (no connection code yet)", action: nil, keyEquivalent: "")
        menu.addItem(withTitle: "Build \(Self.build)", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        if AXIsProcessTrusted() {
            menu.addItem(withTitle: "Accessibility: granted", action: nil, keyEquivalent: "")
        } else {
            let grant = menu.addItem(withTitle: "Grant Accessibility Access…",
                                     action: #selector(grantAccessibility), keyEquivalent: "")
            grant.target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func grantAccessibility() {
        // The literal value of kAXTrustedCheckOptionPrompt, which Swift 6 rejects as mutable global state.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
}
