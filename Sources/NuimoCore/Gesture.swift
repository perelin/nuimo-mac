/// Everything except the dial that can have an action. The names are the keys in the config.
public enum Gesture: String, CaseIterable, Sendable {
    case press, hold
    case swipeLeft, swipeRight, swipeUp, swipeDown
    case tapLeft, tapRight, tapTop, tapBottom
    case edgeHoldLeft, edgeHoldRight, edgeHoldTop, edgeHoldBottom

    /// nil for the dial and the button, which need more than one event.
    public init?(_ input: NuimoInput) {
        switch input {
        case .button, .dial: return nil
        case .swipe(.left): self = .swipeLeft
        case .swipe(.right): self = .swipeRight
        case .swipe(.top): self = .swipeUp
        case .swipe(.bottom): self = .swipeDown
        case .tap(.left): self = .tapLeft
        case .tap(.right): self = .tapRight
        case .tap(.top): self = .tapTop
        case .tap(.bottom): self = .tapBottom
        case .hold(.left): self = .edgeHoldLeft
        case .hold(.right): self = .edgeHoldRight
        case .hold(.top): self = .edgeHoldTop
        case .hold(.bottom): self = .edgeHoldBottom
        }
    }
}

/// Tells a press from a hold. A hold counts as soon as it is long enough, a press on release.
public struct ButtonPress: Sendable {
    private var holdAt: Double?

    public init() {}

    /// Returns when to call `holdIsDue`.
    public mutating func down(at now: Double, holdSeconds: Double) -> Double {
        holdAt = now + holdSeconds
        return now + holdSeconds
    }

    public mutating func holdIsDue(at now: Double) -> Gesture? {
        guard let holdAt, now >= holdAt else { return nil }
        self.holdAt = nil
        return .hold
    }

    /// The timer can be late, so a long press still counts as a hold here.
    public mutating func up(at now: Double) -> Gesture? {
        guard let holdAt else { return nil }
        self.holdAt = nil
        return now >= holdAt ? .hold : .press
    }

    public mutating func cancel() { holdAt = nil }
}
