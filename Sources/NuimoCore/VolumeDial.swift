/// Turns dial movement into a volume.
public struct VolumeDial: Sendable {
    /// After this pause the volume may have been changed elsewhere, so it is read again.
    public static let pause = 0.5
    /// The volume keys move in sixteenths.
    public static let keySteps = 16.0

    /// 1 means that a full turn covers the whole range.
    public var speed = 1.0

    private var target = 0.0
    private var keyRemainder = 0.0
    private var lastTurn = -Double.infinity

    public init() {}

    /// The new volume, 0...1. Devices round what they are given, so the exact target is
    /// kept here during a turn instead of adding to the rounded value.
    public mutating func turn(_ units: Int, at now: Double, current: () -> Double) -> Double {
        if now - lastTurn > Self.pause { target = current() }
        lastTurn = now
        target = min(max(target + turns(units), 0), 1)
        return target
    }

    /// For outputs without a software volume: how many volume keys to send, negative for down.
    public mutating func keyPresses(for units: Int, at now: Double) -> Int {
        if now - lastTurn > Self.pause { keyRemainder = 0 }
        lastTurn = now
        keyRemainder += turns(units) * Self.keySteps
        let presses = keyRemainder.rounded(.towardZero)
        keyRemainder -= presses
        return Int(presses)
    }

    private func turns(_ units: Int) -> Double {
        Double(units) / NuimoInput.unitsPerTurn * speed
    }
}
