#if os(macOS)
import AppKit
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Writes pictures of documents with images. See ``LayoutSnapshots``.
@MainActor
struct ImageSnapshots {
    // MARK: - Private Properties
    private static let source = """
    ![A lake](photo.png)

    An icon ![Star](icon.png) within a line, a large photo ![A lake](photo.png?small) that is made smaller, and one that is \
    still loading ![A lake](slow.png?small) so that the text wraps.

    ![Build](badge.png) ![Tests](badge.png?2)
    ![Coverage](badge.png?3)

    ![This one is still loading](slow.png)

    ![The description of an image that could not be loaded](missing.png)

    ![](missing.png?decoration)

    1. ![A lake](photo.png?list)
    2. Text and an image

       ![A lake](photo.png?list2)

    > ![A lake](photo.png?quote)

    # Heading ![Star](icon.png?heading)
    """

    // MARK: - Methods
    @Test("Writes snapshots of documents with images", .enabled(if: LayoutSnapshots.directory != nil), .timeLimit(.minutes(1)))
    func writesSnapshotsOfDocumentsWithImages() async throws {
        try await write(Self.source, name: "images-light")
        try await write(Self.source, appearance: .dark, name: "images-dark")
        try await write(Self.source, style: RenderStyle(font: .system(size: 40)), name: "images-large-text")
        let rightToLeft = "שלום ![Star](icon.png) עולם\n\n![A lake](photo.png)\n\n1. ![A lake](photo.png?2)\n\nשלום"
        try await write(rightToLeft, name: "images-rtl")

        let watch = WatchPicture(source: Self.source)
        for (name, scheme) in [("images-watch", ColorScheme.light), ("images-watch-dark", .dark)] {
            let host = HostedView(watch.environment(\.colorScheme, scheme), size: CGSize(width: 220, height: 1200))
            try await Task.sleep(for: .milliseconds(200))
            host.layOut()
            try await Task.sleep(for: .milliseconds(400))
            try host.writeSnapshot(to: url(name))
        }
    }

    private func url(_ name: String) -> URL {
        URL(filePath: LayoutSnapshots.directory ?? "/tmp").appending(path: "\(name).png")
    }

    private func write(
        _ source: String,
        style: RenderStyle = RenderStyle(font: .system(size: 17)),
        appearance: TestAppearance = .light,
        name: String,
    ) async throws {
        let controller = DocumentController(
            document: MarkdownDocument(parsing: source),
            style: style,
            engine: .isolated(),
            attachmentStore: AttachmentStore(),
        )
        controller.imageLoader = PictureLoader()
        controller.showArea(CGRect(x: 0, y: 0, width: 360, height: 5000))
        for _ in 0 ..< 20 {
            controller.updateLayout(width: 360)
            try await Task.sleep(for: .milliseconds(10))
        }
        let layout = controller.layout
        let size = CGSize(width: 392, height: layout.size.height + 32)
        TestImage(
            size: size,
            appearance: appearance,
            background: CGColor(gray: appearance == .dark ? 0.1 : 1, alpha: 1),
        ) { context in
            context.translateBy(x: 16, y: 16)
            var environment = DrawingEnvironment(tint: .controlAccentColor, displayScale: 2)
            environment.drawAttachment = controller.attachments.draw
            layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: size), environment: environment)
        }.write(to: url(name))
    }
}

private struct WatchPicture: View {
    // MARK: - Environment Properties
    @Environment(\.colorScheme) private var colorScheme

    // MARK: - Public Properties
    let source: String

    // MARK: - Subviews
    var body: some View {
        StackedDocument(document: MarkdownDocument(parsing: source))
            .markdownImageLoader(PictureLoader())
            .font(.system(size: 16))
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(colorScheme == .dark ? .black : .white)
    }
}

/// Draws the images itself. The name decides what they show and whether they arrive.
struct PictureLoader: MarkdownImageLoader {
    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        switch url.lastPathComponent {
        case "photo.png": picture(width: 1200, height: 600, draw: drawLake)
        case "icon.png":
            picture(width: 48, height: 48, scale: 3) { context in
                context.setFillColor(CGColor(srgbRed: 1, green: 0.7, blue: 0, alpha: 1))
                context.fillEllipse(in: CGRect(x: 0, y: 0, width: 48, height: 48))
            }
        case "badge.png":
            picture(width: 180, height: 40, scale: 2) { context in
                context.setFillColor(CGColor(gray: 0.3, alpha: 1))
                context.fill(CGRect(x: 0, y: 0, width: 90, height: 40))
                context.setFillColor(CGColor(srgbRed: 0.2, green: 0.7, blue: 0.2, alpha: 1))
                context.fill(CGRect(x: 90, y: 0, width: 90, height: 40))
            }
        case "slow.png":
            try await sleepForever()
        default:
            throw .loadingFailed(URLError(.fileDoesNotExist))
        }
    }

    private func sleepForever() async throws(MarkdownImageError) -> MarkdownLoadedImage {
        try? await Task.sleep(for: .seconds(600))
        throw .cancelled
    }

    private func drawLake(_ context: CGContext) {
        let colors = [
            CGColor(srgbRed: 0.35, green: 0.6, blue: 0.9, alpha: 1),
            CGColor(srgbRed: 1, green: 0.85, blue: 0.7, alpha: 1),
        ]
        if let gradient = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 1]) {
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 600), end: CGPoint(x: 0, y: 200), options: [])
        }
        context.setFillColor(CGColor(srgbRed: 0.25, green: 0.35, blue: 0.4, alpha: 1))
        context.addLines(between: [
            CGPoint(x: 0, y: 200), CGPoint(x: 350, y: 480), CGPoint(x: 600, y: 260), CGPoint(x: 850, y: 420), CGPoint(
                x: 1200,
                y: 200,
            ),
        ])
        context.fillPath()
        context.setFillColor(CGColor(srgbRed: 0.1, green: 0.4, blue: 0.55, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1200, height: 200))
    }

    private func picture(width: Int, height: Int, scale: CGFloat = 1, draw: (CGContext) -> Void) -> MarkdownLoadedImage {
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
        ) else { fatalError("The size is valid.") }
        draw(context)
        guard let image = context.makeImage() else { fatalError("There is enough memory.") }
        return MarkdownLoadedImage(cgImage: image, scale: scale)
    }
}
#endif
