import Testing
@testable import NuimoCore

@Test func pressOnReleaseBeforeTheHoldTime() {
    var button = ButtonPress()
    #expect(button.down(at: 10, holdSeconds: 0.5) == 10.5)
    #expect(button.holdIsDue(at: 10.49) == nil)
    #expect(button.up(at: 10.49) == .press)
    #expect(button.holdIsDue(at: 10.5) == nil)
}

@Test func holdFiresOnceAndSuppressesThePress() {
    var button = ButtonPress()
    _ = button.down(at: 10, holdSeconds: 0.5)
    #expect(button.holdIsDue(at: 10.5) == .hold)
    #expect(button.holdIsDue(at: 10.6) == nil)
    #expect(button.up(at: 11) == nil)
}

@Test func aLateTimerDoesNotTurnAHoldIntoAPress() {
    var button = ButtonPress()
    _ = button.down(at: 10, holdSeconds: 0.5)
    #expect(button.up(at: 10.7) == .hold)
    #expect(button.holdIsDue(at: 10.8) == nil)
}

@Test func releaseWithoutPressDoesNothing() {
    var button = ButtonPress()
    #expect(button.up(at: 1) == nil)
    _ = button.down(at: 1, holdSeconds: 0.5)
    button.cancel()
    #expect(button.up(at: 1.1) == nil)
}

@Test func everyTouchHasItsOwnGesture() {
    let gestures = (0..<12).compactMap { NuimoInput.touch([$0]).flatMap(Gesture.init) }
    #expect(gestures == Array(Gesture.allCases.dropFirst(2)))
    #expect(Gesture(.dial(3)) == nil)
    #expect(Gesture(.button(isDown: true)) == nil)
}
