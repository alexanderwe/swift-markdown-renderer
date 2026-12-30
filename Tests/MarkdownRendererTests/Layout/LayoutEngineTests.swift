#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

struct LayoutEngineTests {
    @Test("A layout that continues where another one stopped is the same as one from the beginning")
    func continuedLayoutsAreTheSame() {
        let source = TestDocuments.everything + "\n\n" + TestDocuments.long(paragraphs: 400) + "\n\n" + TestDocuments.everything
        let engine = LayoutEngine.isolated()
        var request = LayoutRequest(source)
        // A view is measured before it knows what is visible.
        request.visibleRect = .null
        let measured = engine.layout(request, budget: .nanoseconds(1))
        #expect(!measured.isComplete && measured.continuation != nil)
        request.visibleRect = CGRect(x: 0, y: measured.size.height / 2, width: 360, height: 800)
        let continued = engine.layout(request, reusing: measured, budget: .seconds(60))
        let expected = LayoutEngine.isolated().finishedLayout(request)
        #expect(continued.isComplete && continued.continuation == nil)
        #expect(continued.units.map(\.key) == expected.units.map(\.key))
        #expect(continued.units.map(\.frame) == expected.units.map(\.frame) && continued.size == expected.size)
        #expect(continued.decorations.map(\.frame) == expected.decorations.map(\.frame))
    }

    @Test("Only the visible area can change when a layout is continued")
    func changesStartFromTheBeginning() {
        let source = TestDocuments.long(paragraphs: 400)
        let engine = LayoutEngine.isolated()
        let first = engine.layout(LayoutRequest(source), budget: .nanoseconds(1))
        let requests = [
            LayoutRequest(source, width: 200),
            LayoutRequest(source, style: RenderStyle(font: .system(size: 30))),
            LayoutRequest("Other text\n\n" + source),
        ]
        for request in requests {
            let layout = engine.layout(request, reusing: first, budget: .seconds(60))
            let expected = LayoutEngine.isolated().finishedLayout(request)
            // Every cache numbers its styles on its own, so the keys can be different.
            #expect(layout.size == expected.size && layout.units.map(\.frame) == expected.units.map(\.frame))
            #expect(layout.units.map(\.segment) == expected.units.map(\.segment))
        }
    }

    @Test("Layouts from background threads are identical to those from the main thread", arguments: TestDocuments.all)
    func layoutsFromBackgroundThreadsAreIdenticalToThoseFromTheMainThread(source: String) async throws {
        let request = LayoutRequest(source)
        let main = await MainActor.run { LayoutEngine.isolated().finishedLayout(request) }
        let background = try await LayoutEngine.isolated().completeLayout(request)
        #expect(main.units.map(\.frame) == background.units.map(\.frame))
        #expect(main.units.map(\.content?.size) == background.units.map(\.content?.size))
        #expect(main.decorations == background.decorations)
        #expect(main.size == background.size)
    }

    @Test("Units never overlap and stay inside the document", arguments: TestDocuments.all + [TestDocuments.long(paragraphs: 80)])
    func unitsNeverOverlapAndStayInsideTheDocument(source: String) {
        for budget in [Duration.zero, .seconds(60)] {
            let layout = LayoutEngine.isolated().layout(LayoutRequest(source), budget: budget)
            for (upper, lower) in zip(layout.units, layout.units.dropFirst()) {
                #expect(upper.frame.maxY <= lower.frame.minY)
            }
            for unit in layout.units {
                #expect(CGRect(x: 0, y: 0, width: layout.width, height: layout.size.height).contains(unit.frame))
            }
        }
    }

    // MARK: Budget
    @Test("Lays out the visible units first and estimates the rest")
    func laysOutTheVisibleUnitsFirstAndEstimatesTheRest() async throws {
        let engine = LayoutEngine.isolated()
        var request = LayoutRequest(TestDocuments.long(paragraphs: 2000))
        let estimated = engine.layout(request, budget: .zero)
        #expect(estimated.units.allSatisfy { $0.content == nil })

        request.visibleRect = CGRect(x: 0, y: estimated.size.height / 2, width: 360, height: 800)
        var layout = estimated
        // A single call can be too short on a slow machine, but every one of them continues with the visible units.
        while layout.units[layout.unitIndices(in: request.visibleRect)].contains(where: { $0.content == nil }) {
            layout = engine.layout(request, reusing: layout, budget: .milliseconds(1))
        }
        #expect(layout.units[0].content == nil)

        let complete = try await engine.completeLayout(request, reusing: layout)
        #expect(complete.isComplete)
        #expect(engine.cache.statistics.layouts == Set(complete.units.map(\.key)).count)
    }

    @Test("Does not start with the rest of a document that cannot be completed in time")
    func doesNotStartWithTheRestOfALongDocument() {
        let request = LayoutRequest(TestDocuments.long(paragraphs: 5000))
        // Enough for hundreds of units, but not for all of them.
        let layout = LayoutEngine.isolated().layout(request, budget: .milliseconds(50))
        let visible = layout.unitIndices(in: request.visibleRect)
        #expect(layout.units[visible].allSatisfy { $0.content != nil })
        #expect(layout.units.count { $0.content != nil } < visible.count + 20)
    }

    @Test("A cancelled layout stops early and keeps what is finished")
    func aCancelledLayoutStopsEarlyAndKeepsWhatIsFinished() async {
        let engine = LayoutEngine.isolated()
        let request = LayoutRequest(TestDocuments.long(paragraphs: 3000))
        let task = Task { try await engine.completeLayout(request) }
        // The layout can keep all threads for tasks busy, so another one has to cancel it.
        Thread.detachNewThread {
            while engine.cache.statistics.layouts < 20 { usleep(100) }
            task.cancel()
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(engine.cache.statistics.layouts < request.document.segments.count)
    }

    // MARK: Streaming
    @Test("Appending text lays out only the changed units")
    func appendingTextLaysOutOnlyTheChangedUnits() {
        let engine = LayoutEngine.isolated()
        let source = TestDocuments.long(paragraphs: 40)
        var layout = engine.finishedLayout(LayoutRequest(source))
        let first = layout.units.map(\.content)

        for text in ["\n\nA new", " paragraph", " that grows"].indices
            .map({ ["\n\nA new", " paragraph", " that grows"][...$0].joined() })
        {
            let before = engine.cache.statistics.layouts
            layout = engine.finishedLayout(LayoutRequest(source + text), reusing: layout)
            #expect(engine.cache.statistics.layouts == before + 1)
        }
        #expect(zip(first, layout.units).allSatisfy { $0 === $1.content })
    }

    @Test(
        "Streaming a whole document gives the same result as a single layout",
        arguments: [TestDocuments.everything, TestDocuments.rightToLeft],
    )
    func streamingAWholeDocumentGivesTheSameResultAsASingleLayout(source: String) {
        let engine = LayoutEngine.isolated()
        var layout = DocumentLayout.empty
        var end = source.startIndex
        while end < source.endIndex {
            end = source.index(end, offsetBy: 7, limitedBy: source.endIndex) ?? source.endIndex
            layout = engine.finishedLayout(LayoutRequest(String(source[..<end])), reusing: layout)
        }
        let expected = LayoutEngine.isolated().finishedLayout(LayoutRequest(source))
        #expect(layout.units.map(\.frame) == expected.units.map(\.frame))
        #expect(layout.decorations == expected.decorations)
        // Versions that were replaced do not fill the cache.
        #expect(engine.cache.statistics.count < 3 * expected.units.count)
    }

    @Test("A growing code block keeps its finished chunks")
    func aGrowingCodeBlockKeepsItsFinishedChunks() {
        let engine = LayoutEngine.isolated()
        let lines = (0 ..< 200).map { "let value\($0) = \($0)" }
        var layout = DocumentLayout.empty
        for count in [64, 65, 128, 130] {
            let before = engine.cache.statistics.layouts
            layout = engine.finishedLayout(
                LayoutRequest("```\n" + lines[..<count].joined(separator: "\n") + "\n```"),
                reusing: layout,
            )
            #expect(engine.cache.statistics.layouts == before + 1)
        }
        #expect(layout.units.count == 3)
        #expect(zip(layout.units, layout.units.dropFirst()).allSatisfy { $0.frame.maxY == $1.frame.minY })
        #expect(layout.decorations.filter(\.kind.isCodeBackground).count == 1)
        #expect(layout.decorations.first?.frame == CGRect(x: 0, y: 0, width: 360, height: layout.size.height))
    }

    // MARK: Cache
    @Test("Equal paragraphs share one content")
    func equalParagraphsShareOneContent() {
        let engine = LayoutEngine.isolated()
        let layout = engine.finishedLayout(LayoutRequest("Same\n\nOther\n\nSame\n\n> Same"))
        // Quoted text has a different color.
        #expect(engine.cache.statistics.layouts == 3)
        #expect(layout.units[0].content === layout.units[2].content)
        let again = engine.finishedLayout(LayoutRequest("Same\n\nNew\n\nOther"))
        #expect(engine.cache.statistics.layouts == 4)
        #expect(again.units[0].content === layout.units[0].content)
    }

    @Test("Text that still fits is reused for other widths")
    func textThatStillFitsIsReusedForOtherWidths() {
        let engine = LayoutEngine.isolated()
        let source = "Short\n\n- Item\n\n```\ncode\n```\n\nThis is a longer paragraph that needs several lines in a narrow view."
        let wide = engine.finishedLayout(LayoutRequest(source, width: 300))
        #expect(engine.cache.statistics.layouts == 4)

        // A chat bubble shrinks to the size its text needs.
        let fitting = engine.finishedLayout(LayoutRequest(source, width: wide.size.width))
        #expect(engine.cache.statistics.layouts == 4)
        #expect(fitting.size == wide.size)

        // Only the paragraph with several lines depends on the width.
        _ = engine.finishedLayout(LayoutRequest(source, width: 250))
        #expect(engine.cache.statistics.layouts == 5)
        _ = engine.finishedLayout(LayoutRequest(source, width: 500))
        #expect(engine.cache.statistics.layouts == 6)
    }

    @Test("Settings for tables and the arrangement keep the text")
    func settingsForTablesAndTheArrangementKeepTheText() {
        let engine = LayoutEngine.isolated()
        let source = "One\n\nTwo\n\n| a |\n|---|\n| b |"
        var style = RenderStyle()
        let first = engine.finishedLayout(LayoutRequest(source, style: style))
        style.theme.blockSpacing = 40
        style.tableStyle = .grid
        let second = engine.finishedLayout(LayoutRequest(source, style: style), reusing: first)
        // The cells keep their text as well, but have to be arranged again.
        #expect(engine.cache.statistics.layouts == 5 + 1)
        #expect(second.size.height > first.size.height)

        style.bodyFont = RenderStyle(font: .title).bodyFont
        _ = engine.finishedLayout(LayoutRequest(source, style: style), reusing: second)
        #expect(engine.cache.statistics.layouts == 6 + 5)
    }

    @Test("The cache stays below its limit and forgets the oldest entries first")
    func theCacheStaysBelowItsLimitAndForgetsTheOldestEntriesFirst() {
        let limit = 200_000
        let engine = LayoutEngine(cache: LayoutCache(costLimit: limit))
        for index in 0 ..< 100 {
            _ = engine.finishedLayout(LayoutRequest("Paragraph \(index)"))
            #expect(engine.cache.statistics.cost <= limit)
        }
        #expect(engine.cache.statistics.count > 10)
        _ = engine.finishedLayout(LayoutRequest("Paragraph 99"))
        #expect(engine.cache.statistics.layouts == 100)
        _ = engine.finishedLayout(LayoutRequest("Paragraph 0"))
        #expect(engine.cache.statistics.layouts == 101)

        engine.cache.removeAll()
        #expect(engine.cache.statistics == LayoutCache.Statistics(hits: 1, layouts: 101))
    }

    @Test("Emptying the cache does not lay out visible text again")
    func emptyingTheCacheDoesNotLayOutVisibleTextAgain() {
        let engine = LayoutEngine.isolated()
        let layout = engine.finishedLayout(LayoutRequest("One\n\nTwo"))
        engine.cache.removeAll()
        _ = engine.finishedLayout(LayoutRequest("One\n\nTwo\n\nThree"), reusing: layout)
        #expect(engine.cache.statistics.layouts == 3)
    }

    @Test("Many threads can use one cache")
    func manyThreadsCanUseOneCache() async throws {
        let engine = LayoutEngine(cache: LayoutCache(costLimit: 300_000))
        let request = LayoutRequest(TestDocuments.long(paragraphs: 100))
        let expected = engine.finishedLayout(request).units.map(\.frame)
        try await withThrowingTaskGroup(of: [CGRect].self) { group in
            for _ in 0 ..< 8 {
                group.addTask { try await engine.completeLayout(request).units.map(\.frame) }
            }
            for try await frames in group {
                #expect(frames == expected)
            }
        }
    }

    // MARK: Arrangement
    @Test("Decorations follow the structure of the document")
    func decorationsFollowTheStructureOfTheDocument() throws {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("""
        > One
        >
        > > Two
        >
        > Three

        - Item

          ```
          code
          ```
        """))
        let bars = layout.decorations.filter { $0.kind == .quoteBar }
        #expect(bars.count == 2)
        #expect(bars[0].frame.minY == layout.units[0].frame.minY)
        #expect(bars[0].frame.maxY == layout.units[2].frame.maxY)
        #expect(bars[1].frame.minY == layout.units[1].frame.minY)
        #expect(bars[1].frame.maxY == layout.units[1].frame.maxY)
        #expect(bars[1].frame.minX > bars[0].frame.maxX)

        let marker = try #require(layout.decorations.first { $0.kind == .marker(.bullet(level: 0)) })
        #expect(marker.frame.maxX < layout.units[3].frame.minX)
        #expect(marker.frame.midY > layout.units[3].frame.minY)
        #expect(marker.frame.maxY < layout.units[3].frame.minY + (layout.units[3].content?.firstBaseline ?? 0))
        let background = try #require(layout.decorations.first { $0.kind.isCodeBackground })
        #expect(background.frame.contains(layout.units[4].frame))
        #expect(background.frame.minX == layout.units[3].frame.minX)
        #expect(layout.decorations.map(\.frame.minY) == layout.decorations.map(\.frame.minY).sorted())
    }

    @Test("Mirrors everything for right-to-left text")
    func mirrorsEverythingForRightToLeftText() {
        let english = LayoutEngine.isolated().finishedLayout(LayoutRequest("- One\n  - Two\n\n> Three"))
        let arabic = LayoutEngine.isolated().finishedLayout(LayoutRequest("- واحد\n  - اثنان\n\n> ثلاثة"))
        for (leftToRight, rightToLeft) in zip(english.units, arabic.units) {
            #expect(rightToLeft.frame.minX == 0)
            #expect(abs(leftToRight.frame.minX - (360 - rightToLeft.frame.maxX)) < 0.01)
        }
        for (leftToRight, rightToLeft) in zip(english.decorations, arabic.decorations) {
            #expect(abs(leftToRight.frame.minX - (360 - rightToLeft.frame.maxX)) < 0.01)
            #expect(rightToLeft.isRightToLeft)
        }
    }

    @Test("Tight lists are denser than loose ones, and all items of a list are indented equally")
    func tightListsAreDenserThanLooseOnes() {
        func gap(_ source: String) -> CGFloat {
            let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source))
            return layout.units[1].frame.minY - layout.units[0].frame.maxY
        }
        #expect(gap("- a\n- b") == MarkdownTheme.default.list.itemSpacing)
        #expect(gap("- a\n  - b") == MarkdownTheme.default.list.itemSpacing)
        #expect(gap("- a\n\n- b") == MarkdownTheme.default.blockSpacing)
        #expect(gap("- a\n  ```\n  b\n  ```") > MarkdownTheme.default.blockSpacing)

        let long = (1 ... 120).map { "\($0). Item" }.joined(separator: "\n")
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(long))
        #expect(Set(layout.units.map(\.frame.minX)).count == 1)
        #expect(layout.decorations.allSatisfy { $0.frame.minX >= 0 })
    }

    @Test("Survives extreme widths", arguments: [0, -10, 5, CGFloat.infinity, .greatestFiniteMagnitude])
    func survivesExtremeWidths(width: CGFloat) {
        for source in TestDocuments.all {
            let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: width))
            #expect(layout.isComplete)
            #expect(layout.size.width.isFinite && layout.size.height.isFinite)
            #expect(layout.units.allSatisfy { !$0.frame.isInfinite && !$0.frame.isNull })
        }
        let text = LayoutEngine.isolated().finishedLayout(LayoutRequest("One line of text", width: .infinity))
        #expect(text.size.width > 50 && text.size.width < 200)
    }

    @Test("Deeply nested text keeps enough room")
    func deeplyNestedTextKeepsEnoughRoom() {
        let source = (0 ..< 30).map { String(repeating: "  ", count: $0) + "- Level \($0)" }.joined(separator: "\n")
        let layout = LayoutEngine.isolated()
            .finishedLayout(LayoutRequest(source + "\n\n" + String(repeating: "> ", count: 30) + "Quote"))
        #expect(layout.units.allSatisfy { $0.frame.width >= 0.4 * 360 && $0.frame.maxX <= 360 })
        #expect(layout.decorations.allSatisfy { $0.frame.minX >= 0 && $0.frame.maxX <= 360 })
    }

    @Test("Finds units by position and by text offset")
    func findsUnitsByPositionAndByTextOffset() {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("One\n\nTwo\n\nThree"))
        for (index, unit) in layout.units.enumerated() {
            #expect(layout.unitIndices(in: unit.frame.insetBy(dx: 0, dy: 1)) == index ..< index + 1)
            #expect(layout.unitIndex(closestTo: unit.frame.midY) == index)
            #expect(layout.unitIndex(forTextOffset: unit.segment.textRange.location) == index)
            #expect(layout.unitIndex(forTextOffset: NSMaxRange(unit.segment.textRange)) == index)
        }
        #expect(layout.unitIndex(closestTo: -100) == 0)
        #expect(layout.unitIndex(closestTo: 10000) == 2)
        #expect(DocumentLayout.empty.unitIndex(closestTo: 0) == nil)
    }

    @Test("Estimated heights are close to the real ones", arguments: [320.0, 390.0, 700.0], [13.0, 17.0, 29.0])
    func estimatedHeightsAreCloseToTheRealOnes(width: CGFloat, fontSize: CGFloat) {
        // Errors cancel each other out in long documents, which are the only ones with estimates on screen. In a short one,
        // every line that is wrong makes a difference, especially in several languages.
        let limits = [TestDocuments.long(paragraphs: 200): 0.05, TestDocuments.everything: 0.1, TestDocuments.scripts: 0.35]
        for (source, limit) in limits {
            let request = LayoutRequest(source, width: width, style: RenderStyle(font: .system(size: fontSize)))
            let estimated = LayoutEngine.isolated().layout(request, budget: .zero)
            let real = LayoutEngine.isolated().finishedLayout(request)
            #expect(abs(estimated.size.height / real.size.height - 1) < limit)
        }
    }
}
#endif
