#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI

/// Shows the images of a paragraph that contains no text.
struct StackedImages: View {
    // MARK: - Environment Properties
    @Environment(\.markdownTheme) private var theme
    @Environment(\.stackedItems) private var items
    @Environment(\.markdownImageLoader) private var loader

    // MARK: - State Properties
    @ScaledMetric private var firstBaseline: CGFloat = 13

    // MARK: - Public Properties
    let inlines: [MarkdownInline]
    /// The position of the first image in the text of the document.
    var offset = 0

    // MARK: - Subviews
    var body: some View {
        VStack(alignment: .leading, spacing: theme.blockSpacing / 2) {
            ForEach(inlines.linkedImages(from: offset), id: \.offset) { image in
                if let link = image.link {
                    let destination = StackedItems.destination(of: link)
                    Link(destination: link) { StackedImage(image: image.image) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            image.image.label.isEmpty ? destination.host() ?? destination.absoluteString : image.image.label,
                        )
                } else if let action = items?.action(forImageAt: image.offset, loader: loader) {
                    Button(action: action) { StackedImage(image: image.image) }
                        .buttonStyle(.plain)
                } else {
                    StackedImage(image: image.image)
                        .accessibilityHidden(image.image.label.isEmpty)
                }
            }
        }
        // The marker of a list item belongs next to the top of an image.
        .alignmentGuide(.firstTextBaseline) { [firstBaseline] _ in firstBaseline }
    }
}

extension [MarkdownInline] {
    /// The images with their positions in the text of the document.
    ///
    /// - Parameter start: The position of the first element.
    fileprivate func linkedImages(from start: Int, link: URL? = nil) -> [(image: MarkdownImage, link: URL?, offset: Int)] {
        var position = start
        return flatMap { inline -> [(image: MarkdownImage, link: URL?, offset: Int)] in
            defer { position += inline.renderedText.utf16.count }
            return switch inline {
            case let .image(image): [(image, link, position)]
            case let .link(link): link.content.linkedImages(from: position, link: URL(string: link.destination))
            case let .emphasis(children), let .strong(children): children.linkedImages(from: position, link: link)
            default: []
            }
        }
    }
}

/// Loads and shows a single image.
struct StackedImage: View {
    fileprivate enum Phase {
        case loading
        case loaded(MarkdownLoadedImage)
        case failed
    }

    // MARK: - Environment Properties
    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownImageLoader) private var loader
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    // MARK: - State Properties
    @State private var phase = Phase.loading

    // MARK: - Public Properties
    let image: MarkdownImage

    // MARK: - Private Properties
    private var key: StackedImageCache.Key? {
        loader.map { StackedImageCache.Key(loader: $0, source: image.source) }
    }

    // MARK: - Subviews
    var body: some View {
        content
            .task(id: key) { await load() }
    }

    @ViewBuilder private var content: some View {
        let theme = theme.image
        // An image that scrolls back into view must not start with the placeholder.
        if let loaded = key.flatMap(StackedImageCache.shared.image) ?? phase.image {
            StackedImageFrame(size: loaded.size, theme: theme) {
                MovingImage(image: loaded, label: image.label)
                    .id(key)
                    .clipShape(StackedImageShape(theme: theme))
            }
            .transition(.opacity)
        } else if case .loading = phase, key != nil {
            StackedImageFrame(size: theme.placeholderSize, theme: theme) {
                StackedImageShape(theme: theme)
                    .fill(.secondary.opacity(0.15))
            }
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: image.label))
            .accessibilityAddTraits(.isImage)
        } else {
            Text(verbatim: image.label)
                .foregroundStyle(self.theme.text.secondaryColor)
        }
    }

    // MARK: - Methods
    private func load() async {
        if loader == nil { Hint.images.show() }
        guard let key, StackedImageCache.shared.image(for: key) == nil else { return }
        phase = .loading
        let result = await key.load()
        guard !Task.isCancelled else { return }
        if let result {
            StackedImageCache.shared.insert(result, for: key)
        }
        withAnimation(reducesMotion ? nil : .easeOut(duration: 0.25)) {
            phase = result.map(Phase.loaded) ?? .failed
        }
    }
}

extension StackedImage.Phase {
    fileprivate var image: MarkdownLoadedImage? {
        if case let .loaded(image) = self { image } else { nil }
    }
}

/// Shows an image, and plays it if it has several frames.
private struct MovingImage: View {
    // MARK: - Environment Properties
    @Environment(\.accessibilityPreferences) private var accessibilityPreferences
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    // MARK: - State Properties
    /// The current frame, or `nil` for the first one.
    @State private var frame: CGImage?

    // MARK: - Public Properties
    let image: MarkdownLoadedImage
    let label: String

    // MARK: - Subviews
    var body: some View {
        let isPlaying = accessibilityPreferences.playsAnimatedImages && !isLuminanceReduced
        Image(frame ?? image.cgImage, scale: image.scale, label: Text(verbatim: label))
            .resizable()
            .task(id: isPlaying) {
                if isPlaying { await play() }
            }
    }

    // MARK: - Methods
    /// Ends with the last frame, or when the view disappears.
    private func play() async {
        guard let animation = image.animation else { return }
        let clock = ContinuousClock()
        var (step, time) = (0, clock.now)
        while let next = animation.step(after: step) {
            time = max(time + .seconds(animation.duration(at: step)), clock.now)
            guard let image = await ImageDecoder.shared.frame(at: next, of: animation) else { return }
            try? await clock.sleep(until: time)
            guard !Task.isCancelled else { return }
            (frame, step) = (image, next)
        }
    }
}

/// Gives an image the same size as on the other platforms.
private struct StackedImageFrame: Layout {
    // MARK: - Public Properties
    let size: CGSize
    let theme: MarkdownTheme.Image

    // MARK: - Methods
    func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        theme.size(for: size, width: proposal.width ?? .infinity, lineHeight: nil)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

private struct StackedImageShape: Shape {
    // MARK: - Public Properties
    let theme: MarkdownTheme.Image

    // MARK: - Methods
    nonisolated func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: theme.cornerRadius(for: rect.size))
    }
}

/// Keeps the images that were used last.
@MainActor
final class StackedImageCache {
    struct Key: Hashable {
        // MARK: - Public Properties
        let loader: any MarkdownImageLoader
        let source: String

        // MARK: - Methods
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.source == rhs.source && AnyHashable(lhs.loader) == AnyHashable(rhs.loader)
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(source)
            hasher.combine(AnyHashable(loader))
        }

        @concurrent
        fileprivate func load() async -> MarkdownLoadedImage? {
            guard let url = URL(string: source) else { return nil }
            return try? await loader.image(for: url)
        }
    }

    // MARK: - Public Properties
    static let shared = StackedImageCache()

    // MARK: - Private Properties
    /// About the memory for ten images that fill the screen of a watch.
    private static let costLimit = 10_000_000

    private var images: [(key: Key, image: MarkdownLoadedImage)] = []

    // MARK: - Methods
    func image(for key: Key) -> MarkdownLoadedImage? {
        images.first { $0.key == key }?.image
    }

    func insert(_ image: MarkdownLoadedImage, for key: Key) {
        images.removeAll { $0.key == key }
        images.append((key, image))
        while images.count > 1, images.map({ $0.image.cost + $0.key.source.utf8.count }).reduce(0, +) > Self.costLimit {
            images.removeFirst()
        }
    }
}

extension MarkdownLoadedImage {
    fileprivate var cost: Int { cgImage.bytesPerRow * cgImage.height + (animation?.byteCount ?? 0) }
}
#endif
