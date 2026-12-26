import Foundation

/// Runs one shell command at a time. The desk is the reason: two moves at once end at the
/// wrong height.
public final class CommandRunner: @unchecked Sendable {
    public enum Result: Equatable, Sendable {
        case succeeded(output: String)
        case failed(status: Int32, output: String)
        case timedOut(output: String)
        case notStarted(String)
    }

    private let lock = NSLock()
    private var isRunning = false

    public init() {}

    /// Returns false, and does nothing, while another command is running.
    /// `done` is called on a background thread.
    public func run(_ command: String, timeout: Double, done: @escaping @Sendable (Result) -> Void) -> Bool {
        let isFree = lock.withLock {
            defer { isRunning = true }
            return !isRunning
        }
        guard isFree else { return false }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Self.execute(command, timeout: timeout)
            self.lock.withLock { self.isRunning = false }
            done(result)
        }
        return true
    }

    private static func execute(_ command: String, timeout: Double) -> Result {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-c", command]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return .notStarted(error.localizedDescription) }

        let ended = DispatchSemaphore(value: 0)
        let isTimedOut = Flag()
        let watchdog = DispatchQueue.global(qos: .utility)
        watchdog.async {
            guard ended.wait(timeout: .now() + timeout) == .timedOut else { return }
            isTimedOut.set()
            process.terminate()
            if ended.wait(timeout: .now() + 2) == .timedOut { kill(process.processIdentifier, SIGKILL) }
        }

        // Reading until the end first, so that a full pipe cannot block the command.
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        process.waitUntilExit()
        ended.signal()
        if isTimedOut.isSet { return .timedOut(output: output) }
        return process.terminationStatus == 0
            ? .succeeded(output: output)
            : .failed(status: process.terminationStatus, output: output)
    }

    private final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        var isSet: Bool { lock.withLock { value } }
        func set() { lock.withLock { value = true } }
    }
}
