#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI
import Synchronization
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct AttachmentControllerTests {
    // MARK: - Private Properties
    /// Too long to render all formulas before the first drawing. Every formula is different.
    private static let longSource = (100 ..< 500)
        .map { "Paragraph with $x_{\($0)}$ and some more words, so that it needs a second line somewhere." }
        .joined(separator: "\n\n")

    // MARK: - Methods
    private func controller(
        _ source: String,
        store: AttachmentStore = AttachmentStore(),
        images: (any MarkdownImageLoader)? = nil,
        formulas: (any MarkdownMathRenderer)? = nil,
        budget: Duration = DocumentController.budget,
    ) -> DocumentController {
        let document = MarkdownDocument(parsing: source)
        let controller = DocumentController(
            document: document,
            engine: .isolated(),
            attachmentStore: store,
            accessibilityPreferences: AccessibilityPreferences(),
        )
        controller.imageLoader = images
        controller.mathRenderer = formulas
        controller.updateLayout(width: 300, budget: budget)
        return controller
    }

    /// Lays out again after something has arrived, like a view does.
    private func waitForAttachments(_ controller: DocumentController, count: Int = 1) async {
        var remaining = count
        await withCheckedContinuation { continuation in
            controller.didLoadAttachments = { _ in
                controller.updateLayout(width: 300)
                remaining -= 1
                if remaining == 0 { continuation.resume() }
            }
        }
        controller.didLoadAttachments = nil
    }

    private func attachments(in controller: DocumentController) -> [UnitAttachment] {
        controller.layout.units.flatMap { $0.content?.attachments ?? [] }
    }

    // MARK: Images
    @Test("An image replaces its description when it was loaded")
    func anImageReplacesItsDescriptionWhenItWasLoaded() async {
        let controller = controller("Look ![A cat](https://example.com/cat.png)", images: StubImageLoader())
        #expect(attachments(in: controller).map(\.isPlaceholder) == [true])
        await waitForAttachments(controller)
        #expect(attachments(in: controller).map(\.isPlaceholder) == [false])
        #expect(attachments(in: controller).map(\.frame.size) == [CGSize(width: 40, height: 20)])
    }

    @Test("Views share an image, and later ones know its size from the beginning")
    func viewsShareAnImage() async {
        let (store, loader) = (AttachmentStore(), StubImageLoader())
        let source = "![A cat](https://example.com/cat.png)"
        let first = controller(source, store: store, images: loader)
        let second = controller(source, store: store, images: loader)
        async let firstArrival: Void = waitForAttachments(first)
        async let secondArrival: Void = waitForAttachments(second)
        _ = await (firstArrival, secondArrival)
        #expect(loader.requests == ["https://example.com/cat.png"])

        let third = controller(source, store: store, images: loader)
        #expect(attachments(in: third).map(\.isPlaceholder) == [false])
        // Another loader can return something else for the same address.
        let fourth = controller(source, store: store, images: StubImageLoader())
        #expect(attachments(in: fourth).map(\.isPlaceholder) == [true])
        #expect(loader.requests.count == 1)
    }

    @Test("Only loads images that are visible soon")
    func onlyLoadsImagesThatAreVisibleSoon() async throws {
        let text = TestDocuments.long(paragraphs: 200)
        let loader = StubImageLoader()
        let controller = controller("![Top](top.png)\n\n\(text)\n\n![End](end.png)", images: loader)
        controller.showArea(CGRect(x: 0, y: 0, width: 300, height: 400))
        await waitForAttachments(controller)
        #expect(loader.requests == ["top.png"])
        while !controller.layout.isComplete {
            await Task.yield()
        }
        try await Task.sleep(for: .milliseconds(20))
        #expect(loader.requests == ["top.png"])
        let height = controller.layout.size.height
        controller.showArea(CGRect(x: 0, y: height - 400, width: 300, height: 400))
        await waitForAttachments(controller)
        #expect(loader.requests == ["top.png", "end.png"])
    }

    @Test("A view asks only once for an image that fails, but a new view tries again")
    func aViewAsksOnlyOnceForAnImageThatFails() async {
        let (store, loader) = (AttachmentStore(), StubImageLoader(result: .failure(.loadingFailed(URLError(.timedOut)))))
        let first = controller("![A cat](cat.png)", store: store, images: loader)
        await waitForAttachments(first)
        for y in 0 ..< 5 {
            first.showArea(CGRect(x: 0, y: CGFloat(y), width: 300, height: 100))
        }
        await Task.yield()
        #expect(loader.requests.count == 1)
        #expect(attachments(in: first).map(\.isPlaceholder) == [true])
        let second = controller("![A cat](cat.png)", store: store, images: loader)
        await waitForAttachments(second)
        #expect(loader.requests.count == 2)
    }

    @Test("Images that are part of their address are forgotten if there are too many of them")
    func longAddressesAreForgotten() async {
        let store = AttachmentStore(addressCostLimit: 100_000)
        let loader = StubImageLoader()
        func key(_ index: Int) -> AttachmentStore.Key {
            // They have the same length and the same end, so only the comparison tells them apart.
            let address = "data:image/png;base64,\(100 + index)" + String(repeating: "A", count: 5000)
            return AttachmentStore.Key(source: .image(address), provider: .images(loader))
        }
        for index in 0 ..< 60 {
            await withCheckedContinuation { continuation in
                store.load(key(index), for: store) { _ in continuation.resume() }
            }
        }
        #expect(store.addressCost <= 100_000 && store.count < 60)
        #expect(store.metrics(for: key(0)) == nil && store.metrics(for: key(59)) != nil)
        // The latest ones can be on screen. They only lose their pixels.
        store.releasePixels()
        #expect(store.count == 16 && store.cost == 0 && store.metrics(for: key(59)) != nil)
    }

    @Test("Stops loading when no view needs the image anymore")
    func stopsLoadingWhenNoViewNeedsTheImageAnymore() async throws {
        let (store, loader) = (AttachmentStore(), StubImageLoader(delay: .seconds(60)))
        let first = controller("![A cat](cat.png)", store: store, images: loader)
        var second: DocumentController? = controller("![A cat](cat.png)", store: store, images: loader)
        while loader.requests.isEmpty {
            await Task.yield()
        }
        // More text does not start again.
        first.show(MarkdownDocument(parsing: "![A cat](cat.png) and more"), isAnimated: false)
        first.updateLayout(width: 300)
        first.show(MarkdownDocument(parsing: "Something else"), isAnimated: false)
        first.updateLayout(width: 300)
        try await Task.sleep(for: .milliseconds(20))
        #expect(loader.cancellations == 0)
        #expect(second != nil)
        second = nil
        while loader.cancellations == 0 {
            try await Task.sleep(for: .milliseconds(1))
        }
        #expect(loader.requests.count == 1)
    }

    // MARK: Formulas
    @Test("A fast renderer shows the formulas in the first layout, wherever they are")
    func aFastRendererShowsTheFormulasInTheFirstLayout() {
        let source = "# Title $a$\n\nText $b$ and **$c$**\n\n$$\nd\n$$\n\n| $e$ |\n|---|\n| $f$ |\n\n> - [$g$](page)"
        let controller = controller(source, formulas: StubMathRenderer(), budget: .seconds(10))
        #expect(attachments(in: controller).count >= 5)
        #expect(attachments(in: controller).allSatisfy { !$0.isPlaceholder })
    }

    @Test("All formulas of all kinds of blocks arrive, and nothing is laid out endlessly")
    func allFormulasOfAllKindsOfBlocksArrive() async throws {
        let source = "# Title $a$\n\nText $b$ and **$c$**\n\n$$\nd\n$$\n\n| $e$ |\n|---|\n| $f$ |\n\n> - [$g$](page)"
        let controller = controller(source, formulas: SlowMathRenderer())
        #expect(attachments(in: controller).allSatisfy { $0.isPlaceholder })
        var arrivals = 0
        controller.didLoadAttachments = { _ in
            arrivals += 1
            controller.updateLayout(width: 300)
        }
        while attachments(in: controller).contains(where: \.isPlaceholder) {
            try await Task.sleep(for: .milliseconds(1))
        }
        let count = arrivals
        try await Task.sleep(for: .milliseconds(30))
        #expect(arrivals == count && count <= 7)
    }

    @Test("A formula that is still being received keeps its last valid appearance")
    func aFormulaThatIsStillBeingReceivedKeepsItsLastValidAppearance() async throws {
        let controller = controller("Sum $x$", formulas: StubMathRenderer())
        controller.attachments.substitutionTime = .milliseconds(50)
        let valid = try #require(attachments(in: controller).first)
        #expect(!valid.isPlaceholder)
        controller.show(MarkdownDocument(parsing: "Sum $x+!$"), isAnimated: true)
        controller.updateLayout(width: 300)
        #expect(attachments(in: controller).first?.isPlaceholder == false)
        #expect(attachments(in: controller).first?.frame == valid.frame)
        // Nothing follows, so it is a mistake that has to be visible.
        await waitForAttachments(controller)
        #expect(attachments(in: controller).first?.isPlaceholder == true)
    }

    @Test("A formula of another document never takes the place of an invalid one")
    func aFormulaOfAnotherDocumentNeverTakesThePlaceOfAnInvalidOne() {
        let controller = controller("Sum $x$", formulas: StubMathRenderer())
        controller.show(MarkdownDocument(parsing: "Sum $y+!$"), isAnimated: false)
        controller.updateLayout(width: 300)
        #expect(attachments(in: controller).first?.isPlaceholder == true)
    }

    private func waitUntilComplete(_ controller: DocumentController) async throws {
        controller.didLoadAttachments = { [weak controller] _ in controller?.updateLayout(width: 300) }
        repeat {
            try await Task.sleep(for: .milliseconds(1))
        } while !controller.layout.isComplete || controller.attachments.canMeasureFormulas
    }

    private func showEnd(of controller: DocumentController) {
        // A single call can be too short on a slow machine, but every one of them continues with the visible units.
        for _ in 0 ..< 100 {
            controller.showArea(CGRect(x: 0, y: controller.layout.size.height - 400, width: 300, height: 400))
            if controller.layout.units.last?.content != nil { return }
        }
    }

    @Test("A long document shows the formulas at its beginning and at its end immediately")
    func longDocumentsShowVisibleFormulasImmediately() throws {
        let controller = controller(Self.longSource, formulas: StubMathRenderer())
        controller.showArea(CGRect(x: 0, y: 0, width: 300, height: 400))
        let first = try #require(controller.layout.units.first?.content?.attachments.first)
        #expect(!first.isPlaceholder)
        // More text arrives, and the view shows the end of it.
        controller.show(MarkdownDocument(parsing: Self.longSource + "\n\nThe sum is $s+t$"), isAnimated: true)
        showEnd(of: controller)
        controller.updateLayout(width: 300)
        showEnd(of: controller)
        let last = try #require(controller.layout.units.last?.content?.attachments.first)
        #expect(!last.isPlaceholder)
    }

    @Test("Scrolling to the formulas of a long document needs no other layout")
    func scrollingToFormulasNeedsNoOtherLayout() async throws {
        let controller = controller(Self.longSource, formulas: StubMathRenderer())
        #expect(!controller.layout.isComplete && controller.attachments.canMeasureFormulas)
        try await waitUntilComplete(controller)
        #expect(attachments(in: controller).count == 400)
        #expect(attachments(in: controller).allSatisfy { !$0.isPlaceholder })
        var changes = 0
        controller.didChangeLayout = { _ in changes += 1 }
        for y in stride(from: 0, to: controller.layout.size.height, by: 500) {
            controller.showArea(CGRect(x: 0, y: y, width: 300, height: 600))
            try await Task.sleep(for: .milliseconds(2))
        }
        #expect(changes == 0)
    }

    @Test("A renderer of the app is only asked for formulas that are visible soon")
    func otherRenderersAreOnlyAskedForVisibleFormulas() async throws {
        let store = AttachmentStore()
        let controller = controller(Self.longSource, store: store, formulas: SlowMathRenderer())
        controller.showArea(CGRect(x: 0, y: 0, width: 300, height: 400))
        try await waitUntilComplete(controller)
        try await Task.sleep(for: .milliseconds(50))
        let known = attachments(in: controller).count { !$0.isPlaceholder }
        #expect(known > 5 && known < 60)
    }

    @Test("Formulas whose pixels were not kept get them before they are visible")
    func formulasGetTheirPixelsBeforeTheyAreVisible() async throws {
        // Enough for the formulas of three screens, but not for all of them.
        let store = AttachmentStore(costLimit: 1_500_000)
        let controller = controller(Self.longSource, store: store, formulas: StubMathRenderer())
        try await waitUntilComplete(controller)
        #expect(store.cost < 1_500_000)
        // The first and the last formulas were visible at some point, but not this one.
        let unit = controller.layout.units[250]
        let formula = try #require(unit.content?.attachments.first)
        let provider = AttachmentStore.Provider.formulas(StubMathRenderer(), displayScale: controller.displayScale)
        let key = AttachmentStore.Key(source: formula.source, provider: provider)
        #expect(store.metrics(for: key) != nil && !store.hasPixels(for: key))
        // It is still below the visible area.
        controller.showArea(CGRect(x: 0, y: unit.frame.minY - 500, width: 300, height: 400))
        while !store.hasPixels(for: key) { try await Task.sleep(for: .milliseconds(1)) }
        #expect(!controller.needsLayout)
    }

    // MARK: Drawing
    @Test("Draws images upright and formulas in the color of the text")
    func drawsImagesUprightAndFormulasInTheColorOfTheText() async {
        let controller = controller(
            "![A cat](cat.png)\n\n$$\nx\n$$",
            images: StubImageLoader(),
            formulas: StubMathRenderer(),
        )
        await waitForAttachments(controller)
        var environment = DrawingEnvironment(tint: .red, displayScale: 2)
        environment.drawAttachment = controller.attachments.draw
        let size = CGSize(width: 300, height: controller.layout.size.height)
        let image = TestImage(size: size) {
            controller.layout.draw(in: $0, dirtyRect: CGRect(origin: .zero, size: size), environment: environment)
        }
        let frames = zip(controller.layout.units, attachments(in: controller))
            .map { $1.frame.offsetBy(dx: $0.frame.minX, dy: $0.frame.minY) }
        // The upper half of the test image is red, the lower one is blue.
        let red = image.bounds { red, _, blue, alpha in alpha > 200 && red > 200 && blue < 50 }
        let blue = image.bounds { red, _, blue, alpha in alpha > 200 && blue > 200 && red < 50 }
        let expected = CGRect(x: 0, y: frames[0].minY, width: 40, height: 10)
        // The position can lie between two pixels.
        #expect(red.insetBy(dx: -0.5, dy: -0.5).contains(expected) && red.height <= 10.5)
        #expect(blue.insetBy(dx: -0.5, dy: -0.5).contains(expected.offsetBy(dx: 0, dy: 10)) && blue.height <= 10.5)
        // The mask itself is green, but only its opacity counts.
        let green = image.bounds { red, green, _, alpha in alpha > 200 && green > 200 && red < 50 }
        #expect(green.isNull)
        let formula = image.bounds { _, _, _, alpha in alpha > 100 }
        #expect(abs(formula.maxY - frames[1].maxY) <= 1)
    }

    // MARK: Animations
    /// Draws the whole document, as a layer does when it is visible.
    @discardableResult
    private func draw(_ controller: DocumentController) -> TestImage {
        var environment = DrawingEnvironment(tint: .red, displayScale: 2)
        environment.drawAttachment = controller.attachments.draw
        let layout = controller.layout
        return TestImage(size: layout.size) {
            layout.draw(in: $0, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: environment)
        }
    }

    private func isGreen(_ image: TestImage) -> Bool {
        !image.bounds { red, green, _, alpha in alpha > 200 && green > 200 && red < 50 }.isNull
    }

    /// Returns a document with an image that moves, and that was loaded but not drawn yet.
    private func movingImage(store: AttachmentStore = AttachmentStore(), loopCount: Int = 0) async -> DocumentController {
        let file = TestFile.animation(loopCount: loopCount).base64EncodedString()
        let controller = controller(
            "Look ![A cat](data:image/gif;base64,\(file))",
            store: store,
            images: MarkdownRemoteImageLoader(),
        )
        if attachments(in: controller).contains(where: \.isPlaceholder) { await waitForAttachments(controller) }
        return controller
    }

    @Test("An image moves as long as somebody draws it")
    func anImageMovesAsLongAsSomebodyDrawsIt() async throws {
        let controller = await movingImage()
        var frames = 0
        controller.attachments.didShowNextFrame = { _ in
            frames += 1
            if frames < 5 { draw(controller) }
        }
        #expect(!isGreen(draw(controller)))
        while frames < 5 { try await Task.sleep(for: .milliseconds(5)) }
        // Nobody has drawn the last frame, so the next one does not come.
        try await Task.sleep(for: .milliseconds(200))
        #expect(frames == 5 && !controller.needsLayout)
        // Five frames after the first one of three, it is the last one again.
        #expect(isGreen(draw(controller)))
    }

    @Test("An image stops after the last repetition")
    func anImageStopsAfterTheLastRepetition() async throws {
        let controller = await movingImage(loopCount: 2)
        var frames = 0
        controller.attachments.didShowNextFrame = { _ in
            frames += 1
            draw(controller)
        }
        draw(controller)
        while frames < 5 { try await Task.sleep(for: .milliseconds(5)) }
        try await Task.sleep(for: .milliseconds(200))
        #expect(frames == 5 && isGreen(draw(controller)))
    }

    @Test("An image does not move if the user has turned that off")
    func anImageDoesNotMoveIfTheUserHasTurnedThatOff() async throws {
        let controller = await movingImage()
        controller.attachments.accessibilityPreferences.animatesImages = false
        var frames = 0
        controller.attachments.didShowNextFrame = { _ in frames += 1 }
        #expect(!isGreen(draw(controller)))
        try await Task.sleep(for: .milliseconds(200))
        #expect(frames == 0)
    }

    @Test("An image pauses while the window is hidden")
    func anImagePausesWhileTheWindowIsHidden() async throws {
        let controller = await movingImage()
        var (frames, questions, isVisible) = (0, 0, false)
        controller.attachments.isWindowVisible = {
            questions += 1
            return isVisible
        }
        controller.attachments.didShowNextFrame = { _ in
            frames += 1
            draw(controller)
        }
        draw(controller)
        while questions == 0 { try await Task.sleep(for: .milliseconds(5)) }
        controller.attachments.resumeAnimations()
        #expect(frames == 0)
        isVisible = true
        controller.attachments.resumeAnimations()
        #expect(frames == 1)
        while frames < 4 { try await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("Views with the same image show the same frame")
    func viewsWithTheSameImageShowTheSameFrame() async throws {
        let store = AttachmentStore()
        let (first, second) = await (movingImage(store: store), movingImage(store: store))
        var frames = [0, 0]
        first.attachments.didShowNextFrame = { _ in frames[0] += 1 }
        second.attachments.didShowNextFrame = { _ in frames[1] += 1 }
        draw(first)
        draw(second)
        while frames != [1, 1] { try await Task.sleep(for: .milliseconds(5)) }
        #expect(isGreen(draw(first)) && isGreen(draw(second)))
    }

    @Test("An image that is shown in two sizes has enough pixels for the larger one", arguments: [0, 1])
    func anImageInTwoSizesHasEnoughPixels(loopCount: Int) async throws {
        let store = AttachmentStore()
        let file = TestFile.animation(width: 200, height: 100, delays: [0.02, 0.02], loopCount: loopCount)
        let source = "data:image/gif;base64,\(file.base64EncodedString())"
        // An image within a line is not much higher than the text, which is largest on tvOS.
        let controller = controller(
            "Small ![A cat](\(source))\n\n![A cat](\(source))",
            store: store,
            images: MarkdownRemoteImageLoader(),
        )
        controller.attachments.accessibilityPreferences = AccessibilityPreferences()
        await waitForAttachments(controller)
        let widths = attachments(in: controller).map(\.frame.width)
        #expect(widths.count == 2 && widths[0] < 120 && widths[1] == 200, "\(widths)")
        await withCheckedContinuation { continuation in
            controller.attachments.didShowNextFrame = { _ in continuation.resume() }
            draw(controller)
        }
        controller.attachments.didShowNextFrame = nil
        let key = AttachmentStore.Key(source: .image(source), provider: .images(MarkdownRemoteImageLoader()))
        guard case let .image(image, _) = store.pixels(for: key) else { throw CancellationError() }
        // The last frame of an animation with an end has its original size.
        #expect(image.width == (loopCount == 0 ? 400 : 200))
    }

    // MARK: Stopping animations
    /// The place of the first image in a document.
    private func place(in controller: DocumentController) throws -> AttachmentStore.Place {
        let unit = try #require(controller.layout.units.first { $0.content?.attachments.isEmpty == false })
        return try AttachmentStore.Place(segment: unit.id, source: #require(unit.content?.attachments.first?.source))
    }

    /// Draws every frame like a layer on screen would, and counts them.
    private func playAll(_ controller: DocumentController, count: @escaping (Int) -> Void) {
        var frames = 0
        controller.attachments.didShowNextFrame = { _ in
            frames += 1
            count(frames)
            draw(controller)
        }
        draw(controller)
    }

    @Test("The user can pause an image and let it continue")
    func theUserCanStopAnImage() async throws {
        let controller = await movingImage()
        let place = try place(in: controller)
        var (frames, changes) = (0, 0)
        controller.attachments.didChangePlayback = { changes += 1 }
        playAll(controller) { frames = $0 }
        #expect(controller.attachments.playbackState(at: place) == .playing)
        while frames < 2 { try await Task.sleep(for: .milliseconds(5)) }
        controller.attachments.setPlaybackState(.stopped, at: place)
        #expect(controller.attachments.playbackState(at: place) == .stopped && changes == 1)
        let stopped = frames
        try await Task.sleep(for: .milliseconds(200))
        #expect(frames == stopped)
        controller.attachments.setPlaybackState(.playing, at: place)
        #expect(controller.attachments.playbackState(at: place) == .playing && changes == 2)
        while frames < stopped + 5 { try await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("A paused image keeps its frame while another view still plays it")
    func aStoppedImageKeepsItsFrame() async throws {
        let store = AttachmentStore()
        let (stopped, moving) = await (movingImage(store: store), movingImage(store: store))
        #expect(!isGreen(draw(stopped)))
        try stopped.attachments.setPlaybackState(.stopped, at: place(in: stopped))
        var frames = 0
        playAll(moving) { frames = $0 }
        while frames < 1 { try await Task.sleep(for: .milliseconds(5)) }
        moving.attachments.didShowNextFrame = nil
        #expect(isGreen(draw(moving)))
        // The frame has to be decoded again.
        var isReady = false
        stopped.attachments.didShowNextFrame = { _ in isReady = true }
        draw(stopped)
        while !isReady { try await Task.sleep(for: .milliseconds(5)) }
        #expect(!isGreen(draw(stopped)) && isGreen(draw(moving)))
    }

    @Test("An image that has reached its end can be played again")
    func anImageCanBePlayedAgain() async throws {
        let controller = await movingImage(loopCount: 1)
        let place = try place(in: controller)
        var (frames, changes) = (0, 0)
        controller.attachments.didChangePlayback = { changes += 1 }
        playAll(controller) { frames = $0 }
        while frames < 2 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(controller.attachments.playbackState(at: place) == .stopped && changes == 1)
        #expect(isGreen(draw(controller)))
        controller.attachments.setPlaybackState(.playing, at: place)
        #expect(controller.attachments.playbackState(at: place) == .playing)
        while frames < 4 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(!isGreen(draw(controller)))
        while controller.attachments.playbackState(at: place) == .playing { try await Task.sleep(for: .milliseconds(5)) }
        #expect(isGreen(draw(controller)))
    }

    @Test("The user can play a single image while the settings stop all others, until the settings change")
    func theChoiceOfTheUserComesFirst() async throws {
        let controller = await movingImage()
        let place = try place(in: controller)
        controller.attachments.accessibilityPreferences.reducesMotion = true
        var frames = 0
        playAll(controller) { frames = $0 }
        #expect(controller.attachments.playbackState(at: place) == .stopped)
        controller.attachments.setPlaybackState(.playing, at: place)
        while frames < 4 { try await Task.sleep(for: .milliseconds(5)) }
        // Images already stand still, so this makes no difference for them.
        controller.attachments.accessibilityPreferences.animatesImages = false
        controller.attachments.accessibilityPreferences.showsBorders = true
        #expect(controller.attachments.playbackState(at: place) == .playing)

        controller.attachments.accessibilityPreferences = AccessibilityPreferences()
        controller.attachments.accessibilityPreferences.reducesMotion = true
        #expect(controller.attachments.playbackState(at: place) == .stopped)
        let stopped = frames
        try await Task.sleep(for: .milliseconds(200))
        #expect(frames <= stopped + 1)
        controller.attachments.accessibilityPreferences.reducesMotion = false
        #expect(controller.attachments.playbackState(at: place) == .playing)
        while frames < stopped + 5 { try await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("An image stays paused when a list creates its view again, but not in other documents")
    func theChoiceBelongsToTheDocument() async throws {
        let store = AttachmentStore()
        let first = await movingImage(store: store)
        let place = try place(in: first)
        first.attachments.setPlaybackState(.stopped, at: place)
        first.attachments.keepChoices(for: first.document)
        let second = await movingImage(store: store)
        #expect(second.attachments.playbackState(at: place) == .stopped)

        // While more text arrives, it is still the same document.
        second.show(MarkdownDocument(parsing: second.document.source + " and more"), isAnimated: true)
        second.updateLayout(width: 300)
        #expect(second.attachments.playbackState(at: place) == .stopped)
        let text = second.document
        second.show(MarkdownDocument(parsing: "Other " + first.document.source), isAnimated: false)
        second.updateLayout(width: 300)
        #expect(second.attachments.playbackState(at: place) == .playing)
        second.show(text, isAnimated: false)
        second.updateLayout(width: 300)
        #expect(second.attachments.playbackState(at: place) == .stopped)
    }

    @Test("A view that nobody has touched keeps the images paused in another one")
    func anUntouchedViewKeepsTheChoiceOfAnotherOne() async throws {
        let store = AttachmentStore()
        let (first, untouched) = await (movingImage(store: store), movingImage(store: store))
        let place = try place(in: first)
        first.attachments.setPlaybackState(.stopped, at: place)
        first.attachments.keepChoices(for: first.document)
        untouched.attachments.keepChoices(for: untouched.document)
        #expect(await movingImage(store: store).attachments.playbackState(at: place) == .stopped)
    }

    @Test("Counts the memory of the current frame only")
    func countsTheMemoryOfTheCurrentFrame() async throws {
        let store = AttachmentStore()
        let controller = await movingImage(store: store)
        let cost = store.cost
        var frames = 0
        controller.attachments.didShowNextFrame = { _ in
            frames += 1
            draw(controller)
        }
        draw(controller)
        while frames < 4 { try await Task.sleep(for: .milliseconds(5)) }
        // On screen, the image has twice as many pixels per side.
        #expect(store.cost > cost && store.cost < 6 * cost)
        store.releasePixels()
        #expect(store.cost == 0)
    }

    // MARK: Memory
    /// With almost no time, only the background completes the layout, as on a device that is busy.
    @Test("All images that were released are loaded again, and not only the first one that arrives", arguments: [
        Duration.nanoseconds(1), .seconds(10),
    ])
    func allReleasedImagesAreLoadedAgain(budget: Duration) async throws {
        let (store, loader) = (AttachmentStore(), StaggeredImageLoader())
        let source = (0 ..< 4).map { "![](\($0).png)" }.joined(separator: "\n\n")
        let first = controller(source, store: store, images: loader, budget: budget)
        while attachments(in: first).filter({ !$0.isPlaceholder }).count < 4 { try await waitUntilComplete(first) }
        store.releasePixels()

        let second = controller(source, store: store, images: loader, budget: budget)
        try await waitUntilComplete(second)
        var environment = DrawingEnvironment(tint: .red, displayScale: 2)
        environment.drawAttachment = second.attachments.draw
        let layout = second.layout
        _ = TestImage(size: layout.size) {
            layout.draw(in: $0, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: environment)
        }
        let keys = attachments(in: second).map { AttachmentStore.Key(source: $0.source, provider: .images(loader)) }
        #expect(keys.count == 4)
        while !keys.allSatisfy(store.hasPixels) { try await Task.sleep(for: .milliseconds(1)) }
    }

    @Test("Releases the pixels that were not used for the longest time, but keeps the sizes")
    func releasesPixelsButKeepsTheSizes() async {
        let store = AttachmentStore(costLimit: 3 * 80 * 40 * 4)
        let loader = StubImageLoader()
        let source = (0 ..< 6).map { "![](\($0).png)" }.joined(separator: "\n\n")
        let first = controller(source, store: store, images: loader)
        while attachments(in: first).contains(where: \.isPlaceholder) {
            await waitForAttachments(first)
        }
        #expect(store.cost <= 3 * 80 * 40 * 4)
        #expect(loader.requests.count == 6)

        // The sizes are known, so drawing is the first thing that notices the missing pixels.
        let second = controller(source, store: store, images: loader)
        #expect(attachments(in: second).allSatisfy { !$0.isPlaceholder })
        #expect(loader.requests.count == 6)
        let layout = second.layout
        var environment = DrawingEnvironment(tint: .red, displayScale: 2)
        environment.drawAttachment = second.attachments.draw
        _ = TestImage(size: layout.size) {
            layout.draw(in: $0, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: environment)
        }
        #expect(!second.needsLayout)
        await waitForAttachments(second)
        #expect(!second.needsLayout)
        #expect(loader.requests.count > 6)
    }
}

/// Returns an image whose upper half is red and whose lower half is blue.
final class StubImageLoader: MarkdownImageLoader {
    private struct State {
        var requests: [String] = []
        var cancellations = 0
    }

    // MARK: - Public Properties
    var requests: [String] { state.withLock(\.requests) }
    var cancellations: Int { state.withLock(\.cancellations) }

    // MARK: - Private Properties
    private let state = Mutex(State())
    private let result: Result<Void, MarkdownImageError>
    private let delay: Duration
    private let size: CGSize

    // MARK: - Initializers
    init(
        result: Result<Void, MarkdownImageError> = .success(()),
        delay: Duration = .milliseconds(1),
        size: CGSize = CGSize(width: 40, height: 20),
    ) {
        self.size = size
        self.result = result
        self.delay = delay
    }

    // MARK: - Methods
    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        state.withLock { $0.requests.append(url.absoluteString) }
        do {
            try await Task.sleep(for: delay)
        } catch {
            state.withLock { $0.cancellations += 1 }
            throw .cancelled
        }
        _ = try result.get()
        let (width, height) = (2 * size.width, 2 * size.height)
        let image = CGContext.pixels(width: Int(width), height: Int(height)) { context in
            // The origin is at the bottom.
            context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
            context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
            context.fill(CGRect(x: 0, y: height / 2, width: width, height: height / 2))
        }
        return MarkdownLoadedImage(cgImage: image, scale: 2)
    }
}

/// Returns one image after the other, in the order of the numbers they are named after.
private struct StaggeredImageLoader: MarkdownImageLoader {
    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        let number = Int(url.deletingPathExtension().lastPathComponent) ?? 0
        return try await StubImageLoader(delay: .milliseconds(20 * (number + 1))).image(for: url)
    }
}

/// Renders every formula as a box that is wider the longer the formula is. Exclamation marks are not valid.
struct StubMathRenderer: ImmediateMathRenderer {
    func renderImmediately(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage {
        guard !latex.contains("!") else { throw .invalidFormula(reason: "Unexpected !") }
        let size = CGSize(width: 10 * latex.count, height: 16)
        let scale = configuration.displayScale
        let mask = CGContext.pixels(width: Int(size.width * scale), height: Int(size.height * scale)) { context in
            context.setFillColor(red: 0, green: 1, blue: 0, alpha: 1)
            context.fill(CGRect(origin: .zero, size: CGSize(width: size.width * scale, height: size.height * scale)))
        }
        return MarkdownMathImage(mask: mask, size: size, descent: 4)
    }

    func render(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) async throws(MarkdownMathError) -> MarkdownMathImage {
        try renderImmediately(latex, configuration: configuration)
    }
}

/// Is not allowed to work on the main thread.
struct SlowMathRenderer: MarkdownMathRenderer {
    func render(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) async throws(MarkdownMathError) -> MarkdownMathImage {
        dispatchPrecondition(condition: .notOnQueue(.main))
        return try StubMathRenderer().renderImmediately(latex, configuration: configuration)
    }
}

extension CGContext {
    fileprivate static func pixels(width: Int, height: Int, _ draw: (CGContext) -> Void) -> CGImage {
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
        )
        if let context { draw(context) }
        guard let image = context?.makeImage() else { preconditionFailure("Cannot create an image of this size") }
        return image
    }
}
#endif
