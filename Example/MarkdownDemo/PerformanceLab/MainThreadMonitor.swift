import Foundation
import QuartzCore

/// Measures how long the main thread is busy.
///
/// The main run loop announces when it wakes up and when it goes to sleep. The time in between is the time the main
/// thread needs to handle events, update SwiftUI, lay out, draw and send the result to the render server.
///
/// This is elapsed time and not processor time. If the system runs another thread instead, that counts as well, because
/// a frame is late no matter for which reason.
@MainActor
final class MainThreadMonitor {
    /// A point in time together with the main thread time up to then. All values are in seconds.
    struct Moment {
        let time: Double
        let busyTime: Double
    }

    private struct Waiter {
        let condition: () -> Bool
        let continuation: CheckedContinuation<Moment?, Never>
    }

    // MARK: - Public Properties
    /// Called whenever the main thread has finished its work.
    var onIdle: (() -> Void)?

    var now: Moment {
        let time = CACurrentMediaTime()
        return Moment(time: time, busyTime: accumulatedTime + (wakeTime.map { time - $0 } ?? 0))
    }

    // MARK: - Private Properties
    private var observers: [CFRunLoopObserver] = []
    private var accumulatedTime = 0.0
    private var wakeTime: Double?
    private var waiter: Waiter?

    // MARK: - Methods
    func start() {
        guard observers.isEmpty else { return }
        wakeTime = CACurrentMediaTime()
        // Core Animation sends its changes to the render server before the run loop sleeps. The highest order makes sure
        // that this is included in the measured time.
        observers = [
            observer(for: .afterWaiting, order: .min) { $0.didWake() },
            observer(for: .beforeWaiting, order: .max) { $0.willSleep() },
        ]
        for observer in observers {
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        }
    }

    func stop() {
        observers.forEach(CFRunLoopObserverInvalidate)
        observers = []
        wakeTime = nil
        finishWaiting(with: nil)
    }

    /// Returns the moment at which the main thread becomes idle and the condition is met, or `nil` after the timeout.
    func idle(timeout: Duration, where condition: @escaping () -> Bool) async -> Moment? {
        let timeoutTask = Task {
            try await Task.sleep(for: timeout)
            finishWaiting(with: nil)
        }
        defer { timeoutTask.cancel() }
        return await withCheckedContinuation { continuation in
            waiter = Waiter(condition: condition, continuation: continuation)
        }
    }

    private func didWake() {
        // The run loop can wake up again without having announced that it sleeps.
        if wakeTime == nil {
            wakeTime = CACurrentMediaTime()
        }
    }

    private func willSleep() {
        let moment = now
        accumulatedTime = moment.busyTime
        wakeTime = nil
        onIdle?()
        if let waiter, waiter.condition() {
            finishWaiting(with: moment)
        }
    }

    private func finishWaiting(with moment: Moment?) {
        waiter?.continuation.resume(returning: moment)
        waiter = nil
    }

    private func observer(
        for activity: CFRunLoopActivity,
        order: CFIndex,
        action: @escaping @MainActor (MainThreadMonitor) -> Void,
    ) -> CFRunLoopObserver {
        CFRunLoopObserverCreateWithHandler(nil, activity.rawValue, true, order) { [weak self] _, _ in
            // The observer is only added to the main run loop.
            MainActor.assumeIsolated {
                if let self {
                    action(self)
                }
            }
        }
    }
}
