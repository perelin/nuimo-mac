import AppKit

/// The media keys of a keyboard. Posting them needs Accessibility.
enum MediaKey: Int {
    case volumeUp = 0, volumeDown = 1, mute = 7, playPause = 16, next = 17, previous = 18

    @MainActor
    func press() {
        for isDown in [true, false] {
            let state = isDown ? 0xA : 0xB
            NSEvent.otherEvent(
                with: .systemDefined, location: .zero, modifierFlags: .init(rawValue: UInt(state) << 8),
                timestamp: 0, windowNumber: 0, context: nil,
                subtype: 8, data1: rawValue << 16 | state << 8, data2: -1
            )?.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
