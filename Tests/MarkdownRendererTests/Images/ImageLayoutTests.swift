#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Tests how large images are and what takes their place.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct ImageLayoutTests {
    // MARK: - Private Properties
    private static let cat = UnitAttachment.Source.image("cat.png")

    // MARK: - Methods
    private func layout(
        _ source: String,
        image: CGSize?,
        width: CGFloat = 300,
        change: (inout MarkdownTheme.Image) -> Void = { _ in },
    ) throws -> (image: UnitAttachment, content: any UnitContent) {
        var request = LayoutRequest(
            source,
            width: width,
            attachments: [Self.cat: image.map { AttachmentMetrics(size: $0) } ?? .loading],
        )
        change(&request.style.theme.image)
        let content = try #require(LayoutEngine.isolated().finishedLayout(request).units[0].content)
        return try (#require(content.attachments.first), content)
    }

    // MARK: Images of their own
    @Test("A column is as wide as the image in it, and not as wide as the file")
    func imagesInTables() throws {
        func table(_ cell: String, image: CGSize?) throws -> TableUnitContent {
            try #require(layout("| A |\n|---|\n| \(cell) |", image: image).content as? TableUnitContent)
        }
        let photo = CGSize(width: 1200, height: 1200)
        // A photo in a line of text is an icon, which must not make the table wider than the screen.
        let icon = try table("Text ![](cat.png) text", image: photo)
        #expect(try #require(icon.attachments.first).frame.width < 40 && icon.size.width < 160)
        // On its own, it uses the space the column has. The first row has the title.
        let alone = try table("![](cat.png)", image: CGSize(width: 100, height: 50))
        #expect(try #require(alone.attachments.first).frame.size == CGSize(width: 100, height: 50))
        #expect((100 ... 140).contains(alone.size.width))
        #expect(try table("![](cat.png)", image: photo).size.width <= 300)
        // The space is reserved while it is still loading.
        let loading = try table("![](cat.png)", image: nil)
        #expect(try #require(loading.attachments.first).frame.width == 240 && loading.size.width >= 240)
    }

    @Test("An image on its own is as high as its line and never wider than the text", arguments: [
        "![A cat](cat.png)", "[![A cat](cat.png)](https://example.com)", "**![A cat](cat.png)**  \n",
    ])
    func imagesAreNeverWiderThanTheText(source: String) throws {
        let (image, content) = try layout(source, image: CGSize(width: 1000, height: 500))
        #expect(image.frame == CGRect(x: 0, y: 0, width: 300, height: 150))
        #expect(content.size == CGSize(width: 300, height: 150))
        #expect(try layout(source, image: CGSize(width: 80, height: 50)).image.frame.size == CGSize(width: 80, height: 50))
    }

    @Test("The theme limits the height of an image")
    func theThemeLimitsTheHeight() throws {
        let size = CGSize(width: 500, height: 2000)
        #expect(try layout("![A cat](cat.png)", image: size).image.frame.size == CGSize(width: 100, height: 400))
        let small = try layout("![A cat](cat.png)", image: size) { $0.maximumHeight = 100 }
        #expect(small.image.frame.size == CGSize(width: 25, height: 100))
    }

    @Test("Small images have smaller corners, and the theme can turn them off")
    func smallImagesHaveSmallerCorners() throws {
        #expect(try layout("![A cat](cat.png)", image: CGSize(width: 200, height: 100)).image.cornerRadius == 10)
        #expect(try layout("![A cat](cat.png)", image: CGSize(width: 90, height: 20)).image.cornerRadius == 2.5)
        let square = try layout("![A cat](cat.png)", image: CGSize(width: 200, height: 100)) { $0.cornerRadius = 0 }
        #expect(square.image.cornerRadius == 0)
    }

    @Test("The marker of a list item is next to the top of an image")
    func markersAreNextToTheTopOfAnImage() throws {
        let attachments = [Self.cat: AttachmentMetrics(size: CGSize(width: 200, height: 100))]
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(
            "1. ![A cat](cat.png)\n2. Text",
            attachments: attachments,
        ))
        let markers = layout.decorations.map(\.frame)
        try #require(markers.count == 2)
        #expect(abs((markers[0].minY - layout.units[0].frame.minY) - (markers[1].minY - layout.units[1].frame.minY)) <= 1)
    }

    // MARK: Images in a text
    @Test("A large image within a line is scaled down to the size of an icon")
    func imagesWithinALineAreSmall() throws {
        let plain = try #require(LayoutEngine.isolated().finishedLayout(LayoutRequest("Look here")).units[0].content)
        let (image, content) = try layout("Look ![A cat](cat.png) here", image: CGSize(width: 1000, height: 500))
        let lineHeight = plain.size.height
        #expect(abs(image.frame.height - 1.5 * lineHeight) <= 1.5)
        #expect(abs(image.frame.width - 2 * image.frame.height) < 0.01)
        #expect(content.size.height <= 1.6 * lineHeight)
    }

    @Test("An icon is centered next to the capital letters and does not move the lines apart")
    func iconsAreCentered() throws {
        let plain = try #require(LayoutEngine.isolated().finishedLayout(LayoutRequest("Look here")).units[0].content)
        let (image, content) = try layout("Look ![A cat](cat.png) here", image: CGSize(width: 14, height: 14))
        #expect(content.size.height == plain.size.height)
        let style = LayoutRequest("").style
        let capHeight = ResolvedStyle(style, id: ResolvedStyle.ID(text: 0, table: 0)).bodyMetrics.capHeight
        #expect(abs(image.frame.midY - (content.firstBaseline - capHeight / 2)) <= 0.5)
    }

    // MARK: Placeholders
    @Test("An image that is loading reserves the space from the theme, whatever its description is")
    func loadingImagesReserveSpace() throws {
        for source in [
            "![A cat](cat.png)",
            "![](cat.png)",
            "![\(String(repeating: "A long description ", count: 50))](cat.png)",
        ] {
            let image = try layout(source, image: nil).image
            #expect(image.isPlaceholder)
            #expect(image.frame.size == CGSize(width: 240, height: 160))
        }
        let narrow = try layout("![A cat](cat.png)", image: nil, width: 120)
        #expect(narrow.image.frame.size == CGSize(width: 120, height: 80))
        let small = try layout("![A cat](cat.png)", image: nil) { $0.placeholderSize = CGSize(width: 90, height: 60) }
        #expect(small.image.frame.size == CGSize(width: 90, height: 60))
        #expect(try layout("Look ![A cat](cat.png)", image: nil).content.size.height < 40)
    }

    @Test("The estimate for a unit that is not laid out yet considers its image", arguments: [
        CGSize(width: 600, height: 400), CGSize(width: 50, height: 5000), nil,
    ])
    func theEstimateConsidersTheImage(size: CGSize?) {
        for source in ["![A cat](cat.png)", "Look ![A cat](cat.png)"] {
            let attachments = [Self.cat: size.map { AttachmentMetrics(size: $0) } ?? .loading]
            let request = LayoutRequest(source, attachments: attachments)
            let estimate = LayoutEngine.isolated().layout(request, budget: .zero)
            let layout = LayoutEngine.isolated().finishedLayout(request)
            #expect(estimate.units[0].content == nil)
            #expect(abs(estimate.size.height - layout.size.height) <= 6)
        }
    }

    // MARK: Loading
    private func controller(
        _ source: String,
        store: AttachmentStore,
        loader: (any MarkdownImageLoader)?,
    ) -> DocumentController {
        let controller = DocumentController(
            document: MarkdownDocument(parsing: source),
            engine: .isolated(),
            attachmentStore: store,
        )
        controller.imageLoader = loader
        controller.updateLayout(width: 300)
        return controller
    }

    private func height(of controller: DocumentController) -> CGFloat {
        controller.updateLayout(width: 300)
        return controller.layout.size.height
    }

    @Test("The description replaces the placeholder if the image cannot be loaded, and is there at once the next time")
    func theDescriptionReplacesThePlaceholder() async throws {
        let store = AttachmentStore()
        let loader = StubImageLoader(result: .failure(.loadingFailed(URLError(.timedOut))))
        let first = controller("![A cat](cat.png)", store: store, loader: loader)
        #expect(height(of: first) == 160)
        while height(of: first) == 160 { try await Task.sleep(for: .milliseconds(1)) }
        #expect(height(of: first) < 40)
        // The next view tries it again, but does not reserve space for something that will probably not come.
        let second = controller("![A cat](cat.png)", store: store, loader: loader)
        #expect(height(of: second) < 40)
        while loader.requests.count < 2 { try await Task.sleep(for: .milliseconds(1)) }
    }

    @Test("Data that is not an image is requested only once")
    func invalidDataIsRequestedOnlyOnce() async throws {
        let store = AttachmentStore()
        let loader = StubImageLoader(result: .failure(.invalidData))
        let first = controller("![A cat](cat.png)", store: store, loader: loader)
        while height(of: first) == 160 { try await Task.sleep(for: .milliseconds(1)) }
        let second = controller("![A cat](cat.png)", store: store, loader: loader)
        #expect(height(of: second) < 40)
        try await Task.sleep(for: .milliseconds(20))
        #expect(loader.requests.count == 1)
    }

    @Test("No space is reserved for addresses that the standard loader refuses", arguments: [
        "http://example.com/a.png", "file:///a.png", "images/a.png", "javascript:alert(1)",
    ])
    func noSpaceIsReservedForRefusedAddresses(address: String) {
        let loader = MarkdownRemoteImageLoader(session: StubServer.session)
        #expect(height(of: controller("![A cat](\(address))", store: AttachmentStore(), loader: loader)) < 40)
        #expect(height(of: controller("![A cat](https://unknown.test/a)", store: AttachmentStore(), loader: loader)) == 160)
    }

    @Test("Without a loader, the description is there at once. Embedded images need no server")
    func withoutALoaderTheDescriptionIsThereAtOnce() async throws {
        let file = TestFile.image(width: 40, height: 50).base64EncodedString()
        let (embedded, remote) = ("![A cat](data:image/png;base64,\(file))", "![A cat](https://unknown.test/a)")
        for source in [embedded, remote] {
            #expect(height(of: controller(source, store: AttachmentStore(), loader: nil)) < 40)
        }
        let loader = MarkdownRemoteImageLoader.embedded
        #expect(height(of: controller(remote, store: AttachmentStore(), loader: loader)) < 40)
        let controller = controller(embedded, store: AttachmentStore(), loader: loader)
        while height(of: controller) != 50 { try await Task.sleep(for: .milliseconds(1)) }
    }

    // MARK: Drawing
    @Test("Only an image on its own that arrives later fades in, and never with reduced motion")
    func onlyLateImagesFadeIn() async throws {
        let (store, loader) = (AttachmentStore(), StubImageLoader())
        func isAppearing(_ controller: DocumentController) throws -> Bool {
            let unit = controller.layout.units[0]
            return try controller.attachments.isAppearing(unit.segment, content: #require(unit.content))
        }
        let late = controller("![A cat](cat.png)", store: store, loader: loader)
        late.attachments.accessibilityPreferences.reducesMotion = false
        late.attachments.fadeDuration = .seconds(60)
        #expect(try !isAppearing(late))
        while height(of: late) == 160 { try await Task.sleep(for: .milliseconds(1)) }
        #expect(try isAppearing(late))
        late.attachments.accessibilityPreferences.reducesMotion = true
        #expect(try !isAppearing(late))
        late.attachments.accessibilityPreferences.reducesMotion = false
        late.attachments.fadeDuration = .zero
        #expect(try !isAppearing(late))

        let known = controller("![A cat](cat.png)", store: store, loader: loader)
        known.attachments.accessibilityPreferences.reducesMotion = false
        known.attachments.fadeDuration = .seconds(60)
        #expect(height(of: known) == 20)
        #expect(try !isAppearing(known))

        // The text around it would fade as well.
        let inline = controller("Look ![A cat](other.png)", store: store, loader: loader)
        inline.attachments.accessibilityPreferences.reducesMotion = false
        inline.attachments.fadeDuration = .seconds(60)
        while inline.layout.units[0].content?.attachments[0].isPlaceholder != false {
            try await Task.sleep(for: .milliseconds(1))
            inline.updateLayout(width: 300)
        }
        #expect(try !isAppearing(inline))
    }

    @Test("An image is cut off at its corners")
    func imagesAreCutOffAtTheirCorners() async throws {
        let loader = StubImageLoader(size: CGSize(width: 100, height: 80))
        let controller = controller("![A cat](cat.png)", store: AttachmentStore(), loader: loader)
        while height(of: controller) == 160 { try await Task.sleep(for: .milliseconds(1)) }
        var environment = DrawingEnvironment(tint: PlatformColor(Color.red), displayScale: 2)
        environment.drawAttachment = controller.attachments.draw
        let image = TestImage(size: CGSize(width: 100, height: 80)) {
            controller.layout.draw(in: $0, dirtyRect: CGRect(x: 0, y: 0, width: 100, height: 80), environment: environment)
        }
        func opacity(x: CGFloat, y: CGFloat) -> UInt8 { image.pixels[Int(2 * y) * image.width * 4 + Int(2 * x) * 4 + 3] }
        for (x, y) in [(1.0, 1.0), (98, 1), (1, 78), (98, 78)] {
            #expect(opacity(x: x, y: y) == 0)
        }
        for (x, y) in [(5.0, 5.0), (50, 0), (0, 40), (99, 40), (50, 79)] {
            #expect(opacity(x: x, y: y) == 255)
        }
    }
}
#endif
