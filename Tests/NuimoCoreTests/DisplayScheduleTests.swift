import Testing
@testable import NuimoCore

private let blank = LEDPicture.blank.bytes

private func ready(keepsAwake: Bool = true) -> DisplaySchedule {
    var schedule = DisplaySchedule(keepsAwake: keepsAwake)
    schedule.connected(at: 0)
    return schedule
}

@Test func waitsForTheConnectAnimation() {
    var s = ready()
    s.show(.level(1))
    #expect(s.next(at: 0.5) == .wait(until: 2, isKeepAwake: false))
    #expect(s.next(at: 2) == .write(LEDPicture.level(1).bytes))
}

@Test func limitsTheRateAndTheNewestWins() {
    var s = ready()
    s.show(.level(0.1))
    #expect(s.next(at: 5) == .write(LEDPicture.level(0.1).bytes))
    s.show(.level(0.5))
    s.show(.level(1))
    #expect(s.next(at: 5.01) == .wait(until: 5 + 0.06, isKeepAwake: false))
    #expect(s.next(at: 5.07) == .write(LEDPicture.level(1).bytes))
    #expect(s.next(at: 5.08) == .wait(until: 5.07 + 20, isKeepAwake: true))
}

@Test func keepsAwakeTwentySecondsAfterTheLastWrite() {
    var s = ready()
    #expect(s.next(at: 0) == .wait(until: 20, isKeepAwake: true))
    #expect(s.next(at: 20) == .write(blank))
    #expect(s.next(at: 20) == .wait(until: 40, isKeepAwake: true))
}

@Test func keepAwakeDoesNotCutOffALongPicture() {
    var s = ready()
    s.show(LEDPicture(pixels: Array(repeating: true, count: 81), seconds: 25))
    _ = s.next(at: 10)
    #expect(s.next(at: 30) == .wait(until: 35, isKeepAwake: true))
    #expect(s.next(at: 35) == .write(blank))
}

@Test func keepAwakeCanBeOff() {
    var s = ready(keepsAwake: false)
    #expect(s.next(at: 100) == .idle)
    s.show(.level(1))
    #expect(s.next(at: 100) == .write(LEDPicture.level(1).bytes))
    #expect(s.next(at: 200) == .idle)
    s.keepsAwake = true
    #expect(s.next(at: 200) == .write(blank))
}

@Test func nothingHappensWhileDisconnected() {
    var s = DisplaySchedule(keepsAwake: true)
    s.show(.level(1))
    #expect(s.next(at: 100) == .idle)
    s.connected(at: 100)
    #expect(s.next(at: 103) == .wait(until: 120, isKeepAwake: true))
    s.show(.level(1))
    s.disconnected()
    #expect(s.next(at: 200) == .idle)
}

@Test func aLongBreakEndsWithAnImmediateFrame() {
    var s = ready()
    _ = s.next(at: 20)
    s.keepsAwake = false
    #expect(s.next(at: 40) == .idle)
    s.keepsAwake = true
    #expect(s.next(at: 3600) == .write(blank))
    #expect(s.next(at: 3600) == .wait(until: 3620, isKeepAwake: true))
}

@Test func aShortBreakNeedsNoExtraFrame() {
    var s = ready()
    _ = s.next(at: 20)
    s.keepsAwake = false
    s.keepsAwake = true
    #expect(s.next(at: 25) == .wait(until: 40, isKeepAwake: true))
}
