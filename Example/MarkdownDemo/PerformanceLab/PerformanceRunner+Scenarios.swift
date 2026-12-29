import CoreFoundation
import MarkdownRenderer
import os

extension PerformanceRunner {
    func measure(_ scenario: PerformanceScenario) async throws(Failure) -> [PerformanceReport.Metric] {
        switch scenario {
        case .control:
            let driver = ScrollDriver()
            stage = .control(driver)
            return try await measureScrolling(with: driver)
        case .firstDisplay:
            return try await measureFirstDisplay()
        case .largeDocument:
            return try await measureLargeDocument()
        case let .streaming(rate):
            let reply = StreamingReply(answer: TestDocument.longAnswer.source, initialShare: 0.5)
            return try await measureStreaming(reply, tokensPerSecond: Double(rate))
        case .streamingCode:
            var generator = DocumentGenerator(seed: 98)
            let reply = StreamingReply(answer: generator.longCode(functionCount: 160), initialShare: 0.75)
            return try await measureStreaming(reply, tokensPerSecond: 100)
        case .scrollingChat:
            let messages = await ChatMessage.generatedHistory(count: 10000)
            let driver = ScrollDriver()
            stage = .messages(messages, driver)
            return try await measureScrolling(with: driver)
        case .scrollingList:
            var generator = DocumentGenerator(seed: 99)
            let document = await MarkdownDocument.parse(generator.longList(itemCount: 5000))
            let driver = ScrollDriver()
            stage = .list(document, driver)
            return try await measureScrolling(with: driver)
        case .scrollingCode:
            var generator = DocumentGenerator(seed: 97)
            let document = await MarkdownDocument.parse(generator.codeBlocks(count: 1500))
            let driver = ScrollDriver()
            stage = .list(document, driver)
            return try await measureScrolling(with: driver)
        }
    }

    private func measureFirstDisplay() async throws(Failure) -> [PerformanceReport.Metric] {
        let (mainThreadTimes, visibleTimes) = try await measureMessages(isPrepared: false)
        let (preparedTimes, _) = try await measureMessages(isPrepared: true)
        return [
            .tracked("mainThread.median", "Main thread, median", mainThreadTimes.median, .milliseconds),
            .informative("mainThread.max", "Main thread, longest", mainThreadTimes.maximum, .milliseconds),
            .tracked("visible.median", "Until visible, median", visibleTimes.median, .milliseconds),
            .informative("visible.max", "Until visible, longest", visibleTimes.maximum, .milliseconds),
            .tracked("prepared.median", "Main thread if laid out ahead, median", preparedTimes.median, .milliseconds),
        ]
    }

    private func measureMessages(isPrepared: Bool) async throws(Failure) -> (mainThread: Samples, visible: Samples) {
        var mainThreadTimes = Samples()
        var visibleTimes = Samples()
        for index in 0 ..< 13 {
            let document = await MarkdownDocument.parse(nextDocument(bytes: 20000))
            stage = .empty
            if isPrepared { await prepare?(document) }
            await settle(for: .milliseconds(150))
            let time = try await measureDisplay { document }
            // The first text of a process also loads fonts, which has nothing to do with the message.
            guard index > 0 else { continue }
            mainThreadTimes.append(time.mainThread)
            visibleTimes.append(time.visible)
        }
        return (mainThreadTimes, visibleTimes)
    }

    private func measureLargeDocument() async throws(Failure) -> [PerformanceReport.Metric] {
        var parsingTimes = Samples()
        var mainThreadTimes = Samples()
        var visibleTimes = Samples()
        let startMemory = memoryFootprint()
        var peakMemory = startMemory
        for _ in 0 ..< 3 {
            let source = await nextDocument(bytes: 1_000_000)
            stage = .empty
            await settle(for: .milliseconds(300))
            let time = try await measureDisplay {
                let start = self.mainThread.now.time
                let document = await MarkdownDocument.parse(source)
                parsingTimes.append((self.mainThread.now.time - start) * 1000)
                return document
            }
            mainThreadTimes.append(time.mainThread)
            visibleTimes.append(time.visible)
            peakMemory = max(peakMemory, memoryFootprint())
        }
        return [
            .tracked("visible.median", "Until visible, median", visibleTimes.median, .milliseconds),
            .tracked("parsing.median", "Parsing in the background, median", parsingTimes.median, .milliseconds),
            .tracked("mainThread.median", "Main thread, median", mainThreadTimes.median, .milliseconds),
        ] + memoryMetrics(start: startMemory, peak: peakMemory)
    }

    private func measureStreaming(
        _ reply: StreamingReply,
        tokensPerSecond: Double,
    ) async throws(Failure) -> [PerformanceReport.Metric] {
        stage = .streaming(reply)
        await settle(for: .milliseconds(700))

        let signposter = Signpost.signposter
        var interval: OSSignpostIntervalState?
        mainThread.onIdle = {
            if let state = interval.take() {
                signposter.endInterval("Update", state)
            }
        }
        defer { mainThread.onIdle = nil }

        var updateTimes = Samples(capacity: 1000)
        var updateStart: Double?
        var due = 0.0
        let startMemory = memoryFootprint()
        let recorder = FrameRecorder(mainThread: mainThread)
        try await record(with: recorder, seconds: 4) { [mainThread] elapsed in
            due += elapsed * tokensPerSecond
            guard due >= 1 else { return }
            // Everything the main thread does until the next update belongs to this one, including work that the
            // renderer finishes some frames later.
            let busyTime = mainThread.now.busyTime
            if let updateStart {
                updateTimes.append((busyTime - updateStart) * 1000)
            }
            updateStart = busyTime
            interval = signposter.beginInterval("Update")
            reply.receive(tokenCount: Int(due))
            due -= due.rounded(.down)
        }
        return [
            .tracked("update.median", "Main thread per update, median", updateTimes.median, .milliseconds),
            .tracked("update.p95", "Main thread per update, 95 %", updateTimes.percentile(95), .milliseconds),
            .informative("update.max", "Main thread per update, longest", updateTimes.maximum, .milliseconds),
            .informative("update.count", "Updates", Double(updateTimes.count), .count),
        ] + frameMetrics(recorder.recording, startMemory: startMemory)
    }

    /// Measures the time from the moment `document` is requested until its first screen has been sent to the display.
    private func measureDisplay(
        of document: () async -> MarkdownDocument,
    ) async throws(Failure) -> (mainThread: Double, visible: Double) {
        let signposter = Signpost.signposter
        let interval = signposter.beginInterval("Display")
        probe.reset()
        let start = mainThread.now
        stage = await .document(document())
        let end = await mainThread.idle(timeout: .seconds(30)) { [probe] in probe.hasContent }
        signposter.endInterval("Display", interval)
        guard let end else { throw .timeout }

        await settle(for: .milliseconds(100))
        try checkedScreenContent()
        return ((end.busyTime - start.busyTime) * 1000, (end.time - start.time) * 1000)
    }

    /// Scrolls down from the start, down from the middle and up from the end.
    private func measureScrolling(with driver: ScrollDriver) async throws(Failure) -> [PerformanceReport.Metric] {
        await settle(for: .seconds(1))
        guard driver.isReady else { throw .notScrollable }

        let startMemory = memoryFootprint()
        let recorder = FrameRecorder(mainThread: mainThread)
        var jumpTimes = Samples()
        var gaps = Samples()
        for (start, direction) in [(0.0, 1.0), (0.5, 1.0), (1.0, -1.0)] {
            if start > 0 {
                let interval = Signpost.signposter.beginInterval("Jump")
                let busyTime = mainThread.now.busyTime
                driver.jump(to: start)
                await settle(for: .milliseconds(500))
                jumpTimes.append((mainThread.now.busyTime - busyTime) * 1000)
                Signpost.signposter.endInterval("Jump", interval)
            }
            let gap = try await record(with: recorder, seconds: 2.5) { elapsed in
                // A late frame moves further, like a real scroll view. Pausing would make the next frames easier.
                driver.scroll(by: direction * elapsed * 4000)
            }
            gaps.append(gap * 100)
        }
        return frameMetrics(recorder.recording, startMemory: startMemory) + [
            .tracked("jump.max", "Main thread per jump, longest", jumpTimes.maximum, .milliseconds),
            .tracked("content.gap", "Largest empty area while scrolling", gaps.maximum, .percent),
        ]
    }
}
