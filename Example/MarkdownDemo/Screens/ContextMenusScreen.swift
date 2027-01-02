import MarkdownRenderer
import SwiftUI

/// Adds context menus, previews and actions to the links and images in a text.
struct ContextMenusScreen: View {
    // MARK: - State Properties
    @State private var presentedImage: MarkdownTextItem<MarkdownImage>?
    @State private var lastAction = "Nothing yet"
    @State private var bookmarks: Set<String> = []

    // MARK: - Private Properties
    private static let text = MarkdownDocument(parsing: """
    # Links and images

    This sentence has [a link](https://example.com/article), and you can write to [the author](mailto:author@example.com).

    ![A sunset](demo://sunset)

    An image can be small ![A tiny sunset](demo://tiny) or lead somewhere:

    [![A sunset with a link](demo://linked)](https://example.com/photo)

    | Place | Page |
    |:------|:-----|
    | Lisbon | [Visit](https://example.com/lisbon) |
    """)

    private static let message = MarkdownDocument(parsing: "Did you like it? Write to [my address](mailto:me@example.com).")

    // MARK: - Subviews
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                LabeledContent("Last action", value: lastAction)
                    .accessibilityIdentifier("last-action")
                Divider()
                MarkdownView(Self.text)
                MarkdownView(Self.message)
                    .markdownTheme(Self.messageTheme)
                    .padding(12)
                    .background(.blue, in: .rect(cornerRadius: 18))
                    // The menu of the whole message, next to the ones of the links in it.
                    .contextMenu { Button("Reply", systemImage: "arrowshape.turn.up.left") { lastAction = "Reply" } }
            }
            .padding()
            .readableWidth()
            .markdownImageLoader(DemoPictureLoader())
            .markdownContextMenu(for: .link, menu: linkMenu) { LinkPreview(link: $0.content) }
            .markdownContextMenu(for: .link(scheme: "mailto")) { item in
                MarkdownMenuButton("Write Email", systemImage: "envelope") { lastAction = "Write \(item.content.destination)" }
            }
            // A menu for the small image in the sentence would be out of place, so a long press on it selects text.
            .markdownContextMenu(for: .image(type: .standalone)) { item in
                // The image can still be loading.
                if let image = item.loadedImage {
                    MarkdownMenuButton("Use as Background", systemImage: "photo") {
                        lastAction = "Background \(image.cgImage.width) × \(image.cgImage.height)"
                    }
                }
                if let link = item.link {
                    MarkdownMenuSection("Link") { MarkdownLinkCommands(for: link, excluding: [.share]) }
                }
            }
            .markdownPrimaryAction(for: .image(type: .standalone)) { presentedImage = $0 }
            .markdownPrimaryAction(for: .link) { lastAction = "Open \($0.content.destination)" }
            .markdownAllowsOpeningLinks { $0.scheme == "https" }
        }
        .sheet(item: $presentedImage) { ImageDetails(item: $0) }
        .navigationTitle("Context Menus")
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private static var messageTheme: MarkdownTheme {
        var theme = MarkdownTheme.default
        theme.text.color = .white
        theme.text.linkColor = .white
        theme.text.linkUnderline = .always
        return theme
    }

    // MARK: - Methods
    /// The commands can depend on the state of the screen.
    @MarkdownMenuBuilder
    private func linkMenu(for item: MarkdownTextItem<MarkdownLink>) -> MarkdownMenuContent {
        MarkdownMenuToggle("Bookmark", systemImage: "bookmark", isOn: isBookmarked(item.content))
        MarkdownMenuSection { MarkdownLinkCommands(for: item.content) }
    }

    private func isBookmarked(_ link: MarkdownLink) -> Binding<Bool> {
        Binding {
            bookmarks.contains(link.destination)
        } set: { isBookmarked in
            if isBookmarked { bookmarks.insert(link.destination) } else { bookmarks.remove(link.destination) }
            lastAction = "\(isBookmarked ? "Added" : "Removed") \(link.destination)"
        }
    }
}

/// Shows where a link leads. It does not load the page, because its server would learn about that.
private struct LinkPreview: View {
    // MARK: - State Properties
    /// Stands for details that an app has to look up first, for example in its database.
    @State private var details: String?

    // MARK: - Public Properties
    let link: MarkdownLink

    // MARK: - Subviews
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "safari").font(.largeTitle).foregroundStyle(.tint)
            Text(link.url?.host() ?? "Link").font(.headline)
            Text(link.destination).font(.footnote).foregroundStyle(.secondary)
            if let details {
                Divider()
                Text(details).font(.callout)
            } else {
                ProgressView()
            }
        }
        .padding(20)
        .frame(width: 280, alignment: .leading)
        .task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation {
                details = "This text arrives a moment later. The preview grows together with its content, so all of it is visible."
            }
        }
    }
}

/// Shows an image that was tapped.
private struct ImageDetails: View {
    // MARK: - Environment Properties
    @Environment(\.dismiss) private var dismiss

    // MARK: - Public Properties
    let item: MarkdownTextItem<MarkdownImage>

    // MARK: - Subviews
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let image = item.loadedImage {
                    Image(image.cgImage, scale: image.scale, label: Text(item.content.alternativeText))
                        .resizable()
                        .scaledToFit()
                }
                Text(item.content.alternativeText).font(.headline)
            }
            .frame(minWidth: 300, minHeight: 300)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Dismiss", systemImage: "xmark") {
                        dismiss()
                    }
                }
            }
        }
    }
}

/// Draws the images itself, so the screen also works without a network.
private struct DemoPictureLoader: MarkdownImageLoader {
    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard url.scheme == "demo" else { throw .unsupportedURL }
        let size = url.host() == "tiny" ? CGSize(width: 60, height: 60) : CGSize(width: 900, height: 420)
        let colors = [
            CGColor(srgbRed: 1, green: 0.55, blue: 0.3, alpha: 1),
            CGColor(srgbRed: 0.35, green: 0.2, blue: 0.6, alpha: 1),
        ]
        guard let context = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
        ), let gradient = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: nil) else { throw .invalidData }
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        context.setFillColor(CGColor(srgbRed: 1, green: 0.9, blue: 0.6, alpha: 1))
        let diameter = size.height / 3
        context.fillEllipse(in: CGRect(x: (size.width - diameter) / 2, y: diameter / 2, width: diameter, height: diameter))
        guard let image = context.makeImage() else { throw .invalidData }
        return MarkdownLoadedImage(cgImage: image, scale: 3)
    }
}

#Preview {
    NavigationStack { ContextMenusScreen() }
}
