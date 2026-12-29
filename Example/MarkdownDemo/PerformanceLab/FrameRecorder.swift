import os
import QuartzCore

/// The frames of one or several parts of a scenario. All durations are in milliseconds.
struct FrameRecording {
    var frameTimes = Samples(capacity: 4000)

    /// The main thread time between two frames.
    var mainThreadTimes = Samples(capacity: 4000)
    var missedFrames = 0

    /// How much later than expected frames appeared in total.
    var hitchTime = 0.0
    var peakMemory = 0.0

    /// The shortest time between two frames the screen allowed.
    var shortestDeadline = Double.infinity

    var duration: Double { frameTimes.total }

    /// The hitch time per second, the measure Apple uses for scrolling. Below 5 ms/s people do not notice anything.
    var hitchRatio: Double { duration == 0 ? 0 : hitchTime / duration * 1000 }
}

/// Records frames without influencing them noticeably.
///
/// Everything that happens for a frame is reading a few clocks and appending numbers to arrays that already have enough
/// capacity. Percentiles are calculated after the measurement.
@MainActor
final class FrameRecorder {
    // MARK: - Public Properties
    private(set) var recording = FrameRecording()

    // MARK: - Private Properties
    private let mainThread: MainThreadMonitor
    private let displayLink = DisplayLink()
    private var previousTimestamp: Double?
    private var previousDeadline = 0.0
    private var previousBusyTime = 0.0

    // MARK: - Initializers
    init(mainThread: MainThreadMonitor) {
        self.mainThread = mainThread
    }

    // MARK: - Methods
    /// Starts or continues recording. The pause since the last call of ``pause()`` is not part of the result.
    ///
    /// - Parameter onFrame: Called for every frame with the seconds since the previous one.
    /// - Returns: `false` if the app has no visible window.
    func resume(onFrame: @escaping (Double) -> Void) -> Bool {
        previousTimestamp = nil
        return displayLink.start { [weak self] link in
            self?.record(link, onFrame: onFrame)
        }
    }

    func pause() {
        displayLink.stop()
        recording.peakMemory = max(recording.peakMemory, memoryFootprint())
    }

    private func record(_ link: CADisplayLink, onFrame: (Double) -> Void) {
        let busyTime = mainThread.now.busyTime
        let deadline = link.targetTimestamp - link.timestamp
        defer {
            previousTimestamp = link.timestamp
            previousDeadline = deadline
            previousBusyTime = busyTime
        }
        guard let previousTimestamp else { return }

        let frameTime = link.timestamp - previousTimestamp
        recording.frameTimes.append(frameTime * 1000)
        recording.mainThreadTimes.append((busyTime - previousBusyTime) * 1000)
        recording.shortestDeadline = min(recording.shortestDeadline, deadline)

        // Timestamps vary slightly. Anything above half an interval means that at least one frame was missed.
        let delay = frameTime - previousDeadline
        if delay > previousDeadline / 2 {
            recording.missedFrames += Int((delay / previousDeadline).rounded())
            recording.hitchTime += delay * 1000
            Signpost.signposter.emitEvent("Hitch", "\(delay * 1000, format: .fixed(precision: 1)) ms late")
        }
        // Asking for the memory takes a few microseconds, so not every frame does it.
        if recording.frameTimes.count.isMultiple(of: 30) {
            recording.peakMemory = max(recording.peakMemory, memoryFootprint())
        }
        onFrame(frameTime)
    }
}
