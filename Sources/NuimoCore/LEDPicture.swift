/// A 9×9 picture for the LED matrix and how to show it.
public struct LEDPicture: Equatable, Sendable {
    public static let side = 9
    public static let maximumSeconds = 25.5

    /// Row by row from the top left.
    public var pixels: [Bool]
    public var brightness: Double
    public var seconds: Double
    public var fades: Bool

    public init(pixels: [Bool], brightness: Double = 1, seconds: Double = 1, fades: Bool = false) {
        precondition(pixels.count == Self.side * Self.side)
        self.pixels = pixels
        self.brightness = min(max(brightness, 0), 1)
        self.seconds = min(max(seconds, 0), Self.maximumSeconds)
        self.fades = fades
    }

    /// Nine rows of nine characters; "." is off, anything else is lit.
    public init(rows: [String], seconds: Double = 1, fades: Bool = false) {
        self.init(pixels: rows.joined().map { $0 != "." }, seconds: seconds, fades: fades)
    }

    public static let blank = LEDPicture(pixels: Array(repeating: false, count: 81), seconds: 0.1)

    /// A bar filling from the bottom. It fades because the matrix visibly blinks on every
    /// frame otherwise, even when the picture stays the same.
    public static func level(_ value: Double) -> LEDPicture {
        let lit = Int((min(max(value, 0), 1) * Double(side)).rounded())
        var pixels = Array(repeating: false, count: side * side)
        for row in (side - lit)..<side {
            for column in 2...6 { pixels[row * side + column] = true }
        }
        if lit == 0 {
            for column in [2, 4, 6] { pixels[(side - 1) * side + column] = true }
        }
        return LEDPicture(pixels: pixels, fades: true)
    }

    /// 81 pixels (lowest bit first), fade flag in byte 10, brightness, display time in 0.1 s.
    public var bytes: [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 13)
        for (index, isLit) in pixels.enumerated() where isLit {
            bytes[index / 8] |= 1 << UInt8(index % 8)
        }
        if fades { bytes[10] |= 1 << 4 }
        bytes[11] = UInt8((brightness * 255).rounded())
        bytes[12] = UInt8((seconds * 10).rounded())
        return bytes
    }
}
