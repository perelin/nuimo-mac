import Testing
@testable import NuimoCore

@Test func aFullTurnIsTheWholeRange() {
    var dial = VolumeDial()
    #expect(dial.turn(2650, at: 0, current: { 0 }) == 1)
    #expect(dial.turn(-2650, at: 0.1, current: { 1 }) == 0)
}

@Test func staysInRange() {
    var dial = VolumeDial()
    #expect(dial.turn(9000, at: 0, current: { 0.9 }) == 1)
    #expect(dial.turn(-265, at: 0.1, current: { 1 }) == 0.9)
    #expect(dial.turn(-9000, at: 0.2, current: { 1 }) == 0)
}

@Test func smallStepsAddUpAlthoughTheDeviceRounds() {
    var dial = VolumeDial()
    var volume = 0.0
    for step in 0..<265 {
        volume = dial.turn(1, at: Double(step) * 0.01, current: { 0 })
    }
    #expect(abs(volume - 0.1) < 1e-9)
}

@Test func readsTheVolumeAgainAfterAPause() {
    var dial = VolumeDial()
    _ = dial.turn(265, at: 0, current: { 0.5 })
    #expect(abs(dial.turn(265, at: 0.5, current: { 0 }) - 0.7) < 1e-9)
    #expect(abs(dial.turn(265, at: 1.1, current: { 0.2 }) - 0.3) < 1e-9)
}

@Test func volumeKeysForOutputsWithoutVolume() {
    var dial = VolumeDial()
    #expect(dial.keyPresses(for: 2650, at: 0) == 16)
    #expect(dial.keyPresses(for: 100, at: 0.1) == 0)
    #expect(dial.keyPresses(for: 100, at: 0.2) == 1)
    #expect(dial.keyPresses(for: -331, at: 2) == -1)
}

@Test func speedScalesTheDial() {
    var dial = VolumeDial()
    dial.speed = 0.5
    #expect(dial.turn(2650, at: 0, current: { 0 }) == 0.5)
}
