import Foundation
import os

/// Records how the battery drains. The Nuimo reports nothing but the charge, so its condition
/// can only be judged from the curve. The system log does not reach back far enough for that.
@MainActor
enum BatteryLog {
    static let file = URL.applicationSupportDirectory.appending(path: "nuimo-mac/battery.csv")

    static func add(_ event: String, _ value: String) {
        let line = "\(Date.now.formatted(.iso8601)),\(event),\(value)\n"
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: file.path) {
                try Data("time,event,value\n".utf8).write(to: file, options: .withoutOverwriting)
            }
            let handle = try FileHandle(forWritingTo: file)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(line.utf8))
        } catch {
            Logger(subsystem: "com.p2lab.nuimo-mac", category: "battery")
                .error("writing failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
