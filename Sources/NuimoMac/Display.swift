import Foundation
import NuimoCore

/// Runs a `DisplaySchedule` with one timer that is only set while something is due.
@MainActor
final class Display {
    private var schedule: DisplaySchedule
    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private let write: ([UInt8]) -> Void

    init(keepsAwake: Bool, write: @escaping ([UInt8]) -> Void) {
        self.keepsAwake = keepsAwake
        schedule = DisplaySchedule(keepsAwake: keepsAwake)
        self.write = write
    }

    /// The setting. It takes effect only while the screen is on, to spare the battery.
    var keepsAwake: Bool { didSet { updateKeepAwake() } }
    var isScreenOn = true { didSet { updateKeepAwake() } }

    /// After a longer break the next blank frame is overdue and goes out at once, which also
    /// wakes a Nuimo whose dial has stopped responding.
    private func updateKeepAwake() {
        schedule.keepsAwake = keepsAwake && isScreenOn
        run()
    }

    func connected() { schedule.connected(at: now); run() }
    func disconnected() { schedule.disconnected(); run() }
    func show(_ picture: LEDPicture) { schedule.show(picture); run() }

    /// Keeps counting while the Mac sleeps, so that the frame after a night is overdue.
    private let start = ContinuousClock.now
    private var now: Double { (ContinuousClock.now - start) / .seconds(1) }

    private func run() {
        timer?.invalidate()
        timer = nil
        while true {
            switch schedule.next(at: now) {
            case .write(let bytes):
                write(bytes)
            case .wait(let until, let isKeepAwake):
                holdActivity(schedule.keepsAwake)
                let timer = Timer(timeInterval: max(until - now, 0.001), repeats: false) { [weak self] _ in
                    MainActor.assumeIsolated { self?.run() }
                }
                timer.tolerance = isKeepAwake ? 2 : 0
                RunLoop.main.add(timer, forMode: .common)
                self.timer = timer
                return
            case .idle:
                holdActivity(false)
                return
            }
        }
    }

    /// Without this, App Nap may stretch the keep-awake timer. The Mac can still sleep.
    private func holdActivity(_ isNeeded: Bool) {
        if isNeeded, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Keeping the Nuimo awake")
        } else if !isNeeded, let current = activity {
            ProcessInfo.processInfo.endActivity(current)
            activity = nil
        }
    }
}
