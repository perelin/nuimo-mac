/// Decides when which picture goes to the matrix: limits the rate, keeps only the newest
/// picture, and keeps the dial awake. Holds no timer; the caller passes the time in.
public struct DisplaySchedule: Sendable {
    /// Faster frames cannot be delivered over Bluetooth.
    public static let minimumInterval = 0.06
    /// Left without LED traffic for some minutes, the Nuimo stops reporting its dial.
    public static let keepAwakeInterval = 20.0
    /// The Nuimo plays its own animation after connecting and would overwrite a picture.
    public static let settleTime = 2.0

    public enum Step: Equatable, Sendable {
        case write([UInt8])
        case wait(until: Double, isKeepAwake: Bool)
        case idle
    }

    public var keepsAwake: Bool

    private var readyAt: Double?
    private var lastWrite = -Double.infinity
    private var shownUntil = -Double.infinity
    private var pending: LEDPicture?

    public init(keepsAwake: Bool) {
        self.keepsAwake = keepsAwake
    }

    public mutating func connected(at now: Double) {
        readyAt = now + Self.settleTime
        lastWrite = now
        shownUntil = now
        pending = nil
    }

    public mutating func disconnected() {
        readyAt = nil
        pending = nil
    }

    public mutating func show(_ picture: LEDPicture) {
        guard readyAt != nil else { return }
        pending = picture
    }

    /// Call until it no longer returns `.write`, and again at the time it names.
    public mutating func next(at now: Double) -> Step {
        guard let readyAt else { return .idle }
        if let picture = pending {
            let due = max(readyAt, lastWrite + Self.minimumInterval)
            guard now >= due else { return .wait(until: due, isKeepAwake: false) }
            pending = nil
            return write(picture, at: now)
        }
        guard keepsAwake else { return .idle }
        let due = max(lastWrite + Self.keepAwakeInterval, shownUntil)
        guard now >= due else { return .wait(until: due, isKeepAwake: true) }
        return write(.blank, at: now)
    }

    private mutating func write(_ picture: LEDPicture, at now: Double) -> Step {
        lastWrite = now
        shownUntil = now + picture.seconds
        return .write(picture.bytes)
    }
}
