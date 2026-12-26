import AudioToolbox
import CoreAudio
import NuimoCore
import os

/// The volume of whatever output device is currently the default.
///
/// CoreAudio calls block until the device answers, which takes a USB dock well over 100 ms.
/// They all run on a queue of their own; the main thread only sees the last known value.
@MainActor
final class SystemVolume {
    /// nil when the device has no software volume, as with many HDMI outputs.
    private(set) var current: Double?

    private struct Request: Sendable {
        let volume: Double
        let requested: ContinuousClock.Instant
    }

    private let device = OutputDevice()
    private var requests = LatestOnly<Request>()

    func start() {
        device.start { [weak self] volume in
            DispatchQueue.main.async { self?.current = volume }
        }
    }

    func set(_ volume: Double, requested: ContinuousClock.Instant) {
        current = volume
        if let request = requests.submit(Request(volume: volume, requested: requested)) { send(request) }
    }

    /// Calls back with the new state, or nil if the device cannot be muted.
    func toggleMute(done: @escaping @MainActor (Bool?) -> Void) {
        device.toggleMute { isMuted in
            DispatchQueue.main.async { done(isMuted) }
        }
    }

    private func send(_ request: Request) {
        device.set(request.volume, requested: request.requested) { [weak self] in
            DispatchQueue.main.async {
                guard let self, let next = self.requests.finished() else { return }
                self.send(next)
            }
        }
    }
}

/// All state is confined to `queue`.
private final class OutputDevice: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.p2lab.nuimo-mac.volume", qos: .userInteractive)
    private let log = Logger(subsystem: "com.p2lab.nuimo-mac", category: "volume")
    private var device: AudioDeviceID?
    private var report: @Sendable (Double?) -> Void = { _ in }
    private var volumeListener: AudioObjectPropertyListenerBlock?
    private var willReport = false

    private var defaultDevice = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    private var mainVolume = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)

    private var mute = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)

    func start(report: @escaping @Sendable (Double?) -> Void) {
        queue.async { [self] in
            self.report = report
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &defaultDevice, queue) {
                [weak self] _, _ in self?.useDefaultDevice()
            }
            useDefaultDevice()
        }
    }

    func set(_ volume: Double, requested: ContinuousClock.Instant, done: @escaping @Sendable () -> Void) {
        queue.async { [self] in
            let start = ContinuousClock.now
            if let device {
                var value = Float32(volume)
                AudioObjectSetPropertyData(device, &mainVolume, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
            }
            log.debug("volume \(volume, format: .fixed(precision: 3), privacy: .public) called after \((start - requested) / .milliseconds(1), format: .fixed(precision: 2), privacy: .public) ms, device took \((ContinuousClock.now - start) / .milliseconds(1), format: .fixed(precision: 1), privacy: .public) ms")
            done()
        }
    }

    func toggleMute(done: @escaping @Sendable (Bool?) -> Void) {
        queue.async { [self] in
            var isMuted = UInt32(0)
            var size = UInt32(MemoryLayout<UInt32>.size)
            guard let device, AudioObjectGetPropertyData(device, &mute, 0, nil, &size, &isMuted) == noErr else {
                return done(nil)
            }
            isMuted = isMuted == 0 ? 1 : 0
            let status = AudioObjectSetPropertyData(device, &mute, 0, nil, size, &isMuted)
            done(status == noErr ? isMuted == 1 : nil)
        }
    }

    private func useDefaultDevice() {
        if let device, let volumeListener {
            AudioObjectRemovePropertyListenerBlock(device, &mainVolume, queue, volumeListener)
        }
        volumeListener = nil
        device = nil

        var found = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &defaultDevice, 0, nil, &size, &found) == noErr,
              found != kAudioObjectUnknown, AudioObjectHasProperty(found, &mainVolume)
        else {
            log.notice("output device without software volume")
            report(nil)
            return
        }
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.volumeChanged() }
        AudioObjectAddPropertyListenerBlock(found, &mainVolume, queue, listener)
        device = found
        volumeListener = listener
        reportVolume()
    }

    /// Devices announce one change several times, and every reading holds up the queue.
    private func volumeChanged() {
        guard !willReport else { return }
        willReport = true
        queue.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.willReport = false
            self?.reportVolume()
        }
    }

    private func reportVolume() {
        guard let device else { return }
        var volume = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &mainVolume, 0, nil, &size, &volume) == noErr else { return }
        log.debug("device reports \(volume, format: .fixed(precision: 3), privacy: .public)")
        report(Double(volume))
    }
}
