#if !os(watchOS)
import Foundation
import QuartzCore
import Testing
@testable import MarkdownRenderer

/// The main thread is shared with all other tests, which need most of the time.
@Suite(.timeLimit(.minutes(5)))
@MainActor
struct FrameClockTests {
    // MARK: - Methods
    /// Waits for a frame and returns as soon as the clock knows about it.
    private func startWaiting(for clock: FrameClock, from earliest: TimeInterval) async -> Task<TimeInterval, Never> {
        let count = clock.waiterCount
        let task = Task { await clock.nextFrame(from: earliest) }
        while clock.waiterCount == count {
            await Task.yield()
        }
        return task
    }

    @Test("Only a frame that begins late enough ends the wait")
    func onlyAFrameThatBeginsLateEnoughEndsTheWait() async {
        let clock = FrameClock(usesDisplay: false, timeout: .seconds(600))
        let early = await startWaiting(for: clock, from: 1)
        let late = await startWaiting(for: clock, from: 1.012)
        clock.frameDidBegin(at: 0.999)
        #expect(clock.waiterCount == 2)
        clock.frameDidBegin(at: 1.008)
        #expect(clock.waiterCount == 1)
        #expect(await early.value == 1.008)
        clock.frameDidBegin(at: 1.016)
        #expect(clock.waiterCount == 0)
        #expect(await late.value == 1.016)
    }

    @Test("The wait ends without any frames, for example in the background")
    func theWaitEndsWithoutAnyFrames() async {
        let clock = FrameClock(usesDisplay: false, timeout: .milliseconds(20))
        let start = CACurrentMediaTime()
        let time = await clock.nextFrame(from: .infinity)
        #expect(time - start >= 0.02 && time <= CACurrentMediaTime())
        #expect(clock.waiterCount == 0)
    }

    @Test("The clock of the screen can be used again after a pause")
    func theClockOfTheScreenCanBeUsedAgainAfterAPause() async throws {
        let clock = FrameClock()
        var previous = -TimeInterval.infinity
        for _ in 0 ..< 3 {
            let time = await clock.nextFrame(from: previous + 0.012)
            #expect(time >= previous + 0.012)
            previous = time
            // Long enough for the display link to pause.
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
#endif
