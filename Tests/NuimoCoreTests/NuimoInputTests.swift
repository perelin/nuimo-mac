import Testing
@testable import NuimoCore

@Test func buttonDownAndUp() {
    #expect(NuimoInput.button([1]) == .button(isDown: true))
    #expect(NuimoInput.button([0]) == .button(isDown: false))
    #expect(NuimoInput.button([]) == nil)
}

@Test(arguments: [([0x01, 0x00], 1), ([0xFF, 0xFF], -1), ([0x5A, 0x0A], 2650), ([0xA6, 0xF5], -2650)] as [([UInt8], Int)])
func dialIsSignedLittleEndian(bytes: [UInt8], expected: Int) {
    #expect(NuimoInput.dial(bytes) == .dial(expected))
}

@Test func dialNeedsTwoBytes() {
    #expect(NuimoInput.dial([]) == nil)
    #expect(NuimoInput.dial([1]) == nil)
}

@Test func everyTouchCode() {
    let expected: [NuimoInput] = [
        .swipe(.left), .swipe(.right), .swipe(.top), .swipe(.bottom),
        .tap(.left), .tap(.right), .tap(.top), .tap(.bottom),
        .hold(.left), .hold(.right), .hold(.top), .hold(.bottom),
    ]
    #expect((0..<12).map { NuimoInput.touch([UInt8($0)]) } == expected)
}

@Test(arguments: [12, 13, 255] as [UInt8])
func unknownTouchCode(code: UInt8) {
    #expect(NuimoInput.touch([code]) == nil)
    #expect(NuimoInput.touch([]) == nil)
}
