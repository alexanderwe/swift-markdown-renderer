#if !os(watchOS)
import Foundation
import QuartzCore
#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#endif

/// Waits for the beginning of a frame.
///
/// A frame is lost if the main thread is busy when the screen is updated. Even an update of two milliseconds causes that if it
/// starts one millisecond before. At the beginning of a frame, it has all the time until the next one.
@MainActor
final class FrameClock {
    private struct Waiter {
        let earliest: TimeInterval
        let continuation: CheckedContinuation<TimeInterval, Never>
    }

    // MARK: - Public Properties
    static let shared = FrameClock()

    var waiterCount: Int { waiters.count }

    // MARK: - Private Properties
    private let usesDisplay: Bool
    private let timeout: Duration
    private var displayLink: CADisplayLink?
    private var waiters: [Int: Waiter] = [:]
    private var nextID = 0

    // MARK: - Initializers
    /// - Parameters:
    ///   - usesDisplay: Whether the frames are those of the screen. Tests call ``frameDidBegin(at:)`` instead.
    ///   - timeout: The longest time to wait. There are no frames in the background or while the display is off.
    init(usesDisplay: Bool = true, timeout: Duration = .milliseconds(100)) {
        self.usesDisplay = usesDisplay
        self.timeout = timeout
    }

    // MARK: - Methods
    /// Waits until a frame begins, or until the timeout has passed.
    ///
    /// - Parameter earliest: The time from which a frame counts, on the clock of `CACurrentMediaTime()`.
    /// - Returns: The time at which the frame has begun.
    func nextFrame(from earliest: TimeInterval) async -> TimeInterval {
        startDisplayLink()
        let id = nextID
        nextID += 1
        let watchdog = Task {
            try await Task.sleep(for: timeout)
            stopWaiting(id)
        }
        defer { watchdog.cancel() }
        return await withCheckedContinuation { continuation in
            waiters[id] = Waiter(earliest: earliest, continuation: continuation)
        }
    }

    func frameDidBegin(at time: TimeInterval) {
        // One more frame passes before the display link pauses, so it does not stop and start again for every update.
        displayLink?.isPaused = waiters.isEmpty
        for (id, waiter) in waiters where waiter.earliest <= time {
            waiters[id] = nil
            waiter.continuation.resume(returning: time)
        }
    }

    private func stopWaiting(_ id: Int) {
        guard let waiter = waiters.removeValue(forKey: id) else { return }
        // The screen of the display link may not exist anymore. The next one belongs to the current screen.
        displayLink?.invalidate()
        displayLink = nil
        waiter.continuation.resume(returning: CACurrentMediaTime())
    }

    private func startDisplayLink() {
        guard usesDisplay else { return }
        if displayLink == nil {
            // The clock lives as long as the app, so the display link may retain it.
            #if canImport(AppKit) && !targetEnvironment(macCatalyst)
            displayLink = NSScreen.main?.displayLink(target: self, selector: #selector(update))
            #else
            displayLink = CADisplayLink(target: self, selector: #selector(update))
            #endif
            displayLink?.add(to: .main, forMode: .common)
        }
        displayLink?.isPaused = false
    }

    @objc
    private func update(_ displayLink: CADisplayLink) {
        frameDidBegin(at: displayLink.timestamp)
    }
}
#endif
