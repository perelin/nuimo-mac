/// One input from the Nuimo, decoded from a notification.
public enum NuimoInput: Equatable, Sendable {
    public enum Side: UInt8, Sendable, CaseIterable { case left, right, top, bottom }

    case button(isDown: Bool)
    /// Positive is clockwise; a full turn is about `unitsPerTurn`.
    case dial(Int)
    case swipe(Side)
    case tap(Side)
    case hold(Side)

    public static let unitsPerTurn = 2650.0

    public static func button(_ bytes: [UInt8]) -> NuimoInput? {
        bytes.first.map { .button(isDown: $0 != 0) }
    }

    public static func dial(_ bytes: [UInt8]) -> NuimoInput? {
        guard bytes.count >= 2 else { return nil }
        return .dial(Int(Int16(bitPattern: UInt16(bytes[0]) | UInt16(bytes[1]) << 8)))
    }

    public static func touch(_ bytes: [UInt8]) -> NuimoInput? {
        guard let code = bytes.first, let side = Side(rawValue: code % 4) else { return nil }
        switch code / 4 {
        case 0: return .swipe(side)
        case 1: return .tap(side)
        case 2: return .hold(side)
        default: return nil
        }
    }
}
