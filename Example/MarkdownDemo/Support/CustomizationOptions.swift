import CoreGraphics
import MarkdownRenderer
import SwiftUI

/// Themes that show how an app defines its own.
enum DemoTheme: String, CaseIterable {
    case standard = "Standard"
    case editorial = "Editorial"
    case compact = "Compact"
    case colorful = "Colorful"

    var value: MarkdownTheme {
        var theme = MarkdownTheme.default
        switch self {
        case .standard:
            break
        case .editorial:
            theme.headings.scales = [2, 1.6, 1.3, 1.1, 1, 1]
            theme.headings.design = .serif
            theme.headings.weight = .bold
            theme.blockSpacing = 16
        case .compact:
            theme.headings.scales = [1.2, 1.1, 1, 1, 1, 1]
            theme.headings.spacingBefore = 2
            theme.blockSpacing = 6
            theme.codeBlock.padding = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
        case .colorful:
            theme.headings.color = .indigo
            theme.text.linkColor = .pink
            theme.inlineCode.color = .purple
            theme.inlineCode.background = .purple.opacity(0.12)
            theme.codeBlock.background = .indigo.opacity(0.1)
            theme.blockQuote.barColor = .orange
            theme.list.markerColor = .orange
        }
        return theme
    }
}

enum DemoFontDesign: String, CaseIterable {
    case standard = "Default"
    case serif = "Serif"
    case rounded = "Rounded"
    case monospaced = "Monospaced"

    var value: Font.Design {
        switch self {
        case .standard: .default
        case .serif: .serif
        case .rounded: .rounded
        case .monospaced: .monospaced
        }
    }
}

enum DemoTableStyle: String, CaseIterable {
    case automatic = "Automatic"
    case grid = "Grid"
    case striped = "Striped"
    case plain = "Plain"
    case custom = "Custom"

    var value: any MarkdownTableStyle {
        switch self {
        case .automatic: AutomaticMarkdownTableStyle()
        case .grid: GridMarkdownTableStyle()
        case .striped: StripedMarkdownTableStyle()
        case .plain: PlainMarkdownTableStyle()
        case .custom: HighlightedColumnTableStyle()
        }
    }
}

/// A custom style that emphasizes the first column instead of the header.
struct HighlightedColumnTableStyle: MarkdownTableStyle {
    func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(
            border: MarkdownStroke(color: .orange, width: 2),
            cornerRadius: 14,
            columnSeparator: MarkdownStroke(color: .orange.opacity(0.4)),
        )
    }

    func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(
            background: configuration.column == 0 ? .orange.opacity(0.15) : nil,
            textColor: configuration.isHeader ? .orange : nil,
            fontWeight: configuration.column == 0 || configuration.isHeader ? .semibold : nil,
        )
    }
}

enum DemoCodeBlockStyle: String, CaseIterable {
    case automatic = "Automatic"
    case plain = "Plain"
    case custom = "Terminal (Custom)"

    var value: any MarkdownCodeBlockStyle {
        switch self {
        case .automatic: AutomaticMarkdownCodeBlockStyle()
        case .plain: PlainMarkdownCodeBlockStyle()
        case .custom: TerminalCodeBlockStyle()
        }
    }
}

/// A custom style that looks the same in light and dark appearances.
struct TerminalCodeBlockStyle: MarkdownCodeBlockStyle {
    // MARK: - Private Properties
    /// Without these, all of the code would be green. The colors of the theme could be unreadable on black.
    private static let syntaxColors: MarkdownSyntaxColors = {
        var colors = MarkdownSyntaxColors.plain
        colors.comment = .gray
        colors.keyword = .white
        colors.string = .yellow
        return colors
    }()

    // MARK: - Methods
    func codeBlockAppearance(configuration _: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
        MarkdownCodeBlockAppearance(
            background: .black,
            border: MarkdownStroke(color: .gray),
            cornerRadius: 6,
            textColor: .green,
            syntaxColors: Self.syntaxColors,
            header: MarkdownCodeBlockAppearance.Header(background: Color(white: 0.2), color: .white),
        )
    }
}

/// The colors for the keywords, strings and so on in code.
enum DemoSyntaxColors: String, CaseIterable {
    case standard = "Standard"
    case custom = "Custom"
    case off = "Off"
}

enum DemoStreamingAnimation: String, CaseIterable {
    case none = "At Once"
    case fade = "Fade"
    case rise = "Rise"
    case custom = "Pop (Custom)"

    var value: any MarkdownStreamingAnimation {
        switch self {
        case .none: IdentityMarkdownStreamingAnimation()
        case .fade: FadeMarkdownStreamingAnimation()
        case .rise: RiseMarkdownStreamingAnimation()
        case .custom: PopStreamingAnimation()
        }
    }
}

/// A custom animation. New text starts smaller, becomes a little too large and then settles.
struct PopStreamingAnimation: MarkdownStreamingAnimation {
    // MARK: - Public Properties
    let duration = 0.4

    // MARK: - Methods
    func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
        let progress = configuration.progress
        let overshoot = 0.15 * sin(progress * .pi)
        return MarkdownStreamingAppearance(opacity: min(progress * 2, 1), scale: 0.6 + 0.4 * progress + overshoot)
    }
}

enum LinkHandling: String, CaseIterable {
    case system = "In the browser"
    case askFirst = "Ask first"
    case ignore = "Never"
}

/// The commands that this app adds to the menu for selected text.
enum DemoSelectionMenu: String, CaseIterable {
    case system = "None"
    case quote = "Quote"
    case submenu = "With a submenu"
}

/// The commands of the system that stay in the menu for selected text.
enum DemoSystemCommands: String, CaseIterable {
    case all = "All"
    case copy = "Only Copy"
    case none = "None"

    var removed: MarkdownSystemCommands {
        switch self {
        case .all: []
        case .copy: [.selectAll, .lookUp, .share, .writingTools]
        case .none: [.copy, .selectAll, .lookUp, .share, .writingTools]
        }
    }
}

extension MarkdownTextSelection {
    /// The source of the selected text, with its formatting.
    var markdown: String {
        let source = document.source.utf8
        let range = document.sourceRange(forTextRange: range)
        let start = source.index(source.startIndex, offsetBy: range.lowerBound)
        let end = source.index(source.startIndex, offsetBy: range.upperBound)
        return String(document.source[start ..< end])
    }
}

enum DemoImageSource: String, CaseIterable {
    case off = "Never load"
    case embedded = "Embedded only"
    case remote = "Remote"
    case generated = "Generated pictures"
    case slow = "Slow"
    case failing = "Always fails"

    /// The loader for the renderer, which shows no images without one.
    var loader: (any MarkdownImageLoader)? {
        switch self {
        case .off: nil
        case .embedded: MarkdownRemoteImageLoader.embedded
        case .remote: MarkdownRemoteImageLoader.remote
        default: customLoader
        }
    }

    /// The loader of this app, if it is used.
    var customLoader: DemoImageLoader? {
        switch self {
        case .off, .embedded, .remote: nil
        case .generated: DemoImageLoader()
        case .slow: DemoImageLoader(delay: .seconds(3))
        case .failing: DemoImageLoader(fails: true)
        }
    }
}

/// Draws a picture instead of downloading one, so the app works without a network connection.
struct DemoImageLoader: MarkdownImageLoader {
    // MARK: - Public Properties
    var delay = Duration.zero
    var fails = false

    // MARK: - Methods
    func image(for _: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        do {
            try await Task.sleep(for: delay)
        } catch {
            throw .cancelled
        }
        guard !fails, let image = Self.gradient(width: 600, height: 300) else { throw .invalidData }
        return MarkdownLoadedImage(cgImage: image, scale: 2)
    }

    private static func gradient(width: Int, height: Int) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
              ),
              let gradient = CGGradient(
                  colorSpace: space,
                  colorComponents: [0.35, 0.3, 0.85, 1, 0.95, 0.55, 0.45, 1],
                  locations: [0, 1],
                  count: 2,
              )
        else { return nil }
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: width, y: height), options: [])
        return context.makeImage()
    }
}
