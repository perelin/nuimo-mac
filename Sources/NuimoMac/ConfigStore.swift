import AppKit
import NuimoCore
import os
import UniformTypeIdentifiers

/// The config file. It is only ever created, never overwritten.
@MainActor
final class ConfigStore {
    private(set) var config = Config()
    /// Why the file could not be used. The last good config stays in effect.
    private(set) var problem: String?

    private let log = Logger(subsystem: "com.p2lab.nuimo-mac", category: "config")
    private let file = URL.applicationSupportDirectory.appending(path: "nuimo-mac/config.json")

    func load() {
        do {
            config = try Config(json: Data(contentsOf: file))
            problem = nil
            log.notice("config loaded")
        } catch CocoaError.fileReadNoSuchFile {
            config = Config()
            problem = nil
            log.notice("no config file, using the defaults")
        } catch {
            problem = (error as? ConfigError)?.description ?? error.localizedDescription
            log.error("config not usable: \(self.problem ?? "", privacy: .public)")
        }
    }

    func edit() {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: file.path) {
                try Data(Config.defaultFile.utf8).write(to: file, options: .withoutOverwriting)
            }
        } catch {
            log.error("creating the config failed: \(error.localizedDescription, privacy: .public)")
            return
        }
        guard let editor = NSWorkspace.shared.urlForApplication(toOpen: .plainText) else { return }
        NSWorkspace.shared.open([file], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
    }
}
