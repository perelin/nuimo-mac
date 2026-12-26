import Testing
@testable import NuimoCore

@Test func bytesOfSinglePixels() {
    func bytes(_ index: Int) -> [UInt8] {
        var pixels = Array(repeating: false, count: 81)
        pixels[index] = true
        return Array(LEDPicture(pixels: pixels).bytes.prefix(11))
    }
    #expect(bytes(0) == [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    #expect(bytes(9) == [0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    #expect(bytes(80) == [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1])
}

@Test func fadeBrightnessAndTime() {
    let off = Array(repeating: false, count: 81)
    #expect(LEDPicture(pixels: off, brightness: 1, seconds: 25.5, fades: true).bytes.suffix(3) == [0x10, 255, 255])
    #expect(LEDPicture(pixels: off, brightness: 0, seconds: 1).bytes.suffix(3) == [0, 0, 10])
    #expect(LEDPicture(pixels: off, brightness: 7, seconds: 99).bytes.suffix(2) == [255, 255])
    #expect(LEDPicture(pixels: off, brightness: -1, seconds: -1).bytes.suffix(2) == [0, 0])
}

@Test func levelBar() {
    func litRows(_ value: Double) -> Int {
        let pixels = LEDPicture.level(value).pixels
        return (0..<9).filter { pixels[$0 * 9 + 3] }.count
    }
    #expect(litRows(0) == 0)
    #expect(LEDPicture.level(0).pixels.filter { $0 }.count == 3)
    #expect(litRows(0.5) == 5)
    #expect(litRows(1) == 9)
    #expect(litRows(2) == 9)
    #expect(LEDPicture.level(0.12).pixels[8 * 9 + 3])
    #expect(!LEDPicture.level(0.12).pixels[0 * 9 + 3])
    #expect(LEDPicture.level(0.5).fades)
}

@Test func picturesFromRows() {
    let rows = ["#........"] + Array(repeating: ".........", count: 7) + ["........#"]
    let picture = LEDPicture(rows: rows)
    #expect(picture.pixels.enumerated().filter(\.element).map(\.offset) == [0, 80])
}

@Test func iconsAreComplete() {
    for icon in [LEDPicture.playPause, .next, .previous, .mute, .dot, .error] {
        #expect(icon.pixels.count == 81)
        #expect(icon.pixels.contains(true))
    }
}

@Test func commandsShowTheDirectionOfTheSwipe() {
    func litRow(_ row: Int, _ picture: LEDPicture) -> Int { picture.pixels[(row * 9)..<(row * 9 + 9)].filter { $0 }.count }
    let up = LEDPicture.command(for: .swipeUp), down = LEDPicture.command(for: .swipeDown)
    #expect(litRow(3, up) == 7 && litRow(5, up) == 1)
    #expect(litRow(5, down) == 7 && litRow(3, down) == 1)
    #expect(LEDPicture.command(for: .press) == .dot)
}
