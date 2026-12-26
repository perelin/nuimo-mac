/// Feeds a slow receiver: one value at a time, and of those that arrive meanwhile only the
/// newest is kept.
public struct LatestOnly<Value: Sendable>: Sendable {
    private var isBusy = false
    private var waiting: Value?

    public init() {}

    /// The value to send now, or nil if the receiver is still busy.
    public mutating func submit(_ value: Value) -> Value? {
        guard !isBusy else {
            waiting = value
            return nil
        }
        isBusy = true
        return value
    }

    /// Call when the receiver is done. Returns the next value to send, if any.
    public mutating func finished() -> Value? {
        defer { waiting = nil }
        isBusy = waiting != nil
        return waiting
    }
}
