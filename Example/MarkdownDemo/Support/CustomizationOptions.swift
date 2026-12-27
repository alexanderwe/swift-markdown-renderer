import CoreGraphics
import MarkdownRenderer
import SwiftUI

/// Themes that show how an app defines its own one.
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
            theme.codeBlock.padding = 8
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
}

/// A custom style that emphasizes the first column instead of the header.
struct HighlightedColumnTableStyle: MarkdownTableStyle {
    func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(
            border: MarkdownTableLine(color: .orange, width: 2),
            cornerRadius: 14,
            columnSeparator: MarkdownTableLine(color: .orange.opacity(0.4)),
        )
    }

    func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(
            background: configuration.column == 0 ? .orange.opacity(0.15) : nil,
            foreground: configuration.isHeader ? .orange : nil,
            fontWeight: configuration.column == 0 || configuration.isHeader ? .semibold : nil,
        )
    }
}

enum LinkHandling: String, CaseIterable {
    case system = "In the browser"
    case askFirst = "Ask first"
    case ignore = "Never"
}

enum DemoImageSource: String, CaseIterable {
    case network = "Standard"
    case generated = "Generated pictures"
    case slow = "Slow"
    case failing = "Always fails"

    /// The custom loader, or `nil` to use the one of the library.
    var loader: DemoImageLoader? {
        switch self {
        case .network: nil
        case .generated: DemoImageLoader()
        case .slow: DemoImageLoader(delay: .seconds(3))
        case .failing: DemoImageLoader(fails: true)
        }
    }
}

/// Draws a picture instead of downloading one, so the app works without a network connection.
struct DemoImageLoader: MarkdownImageLoader {
    enum Failure: LocalizedError {
        case cancelled
        case noImage

        var errorDescription: String? {
            switch self {
            case .cancelled: "The loader was cancelled."
            case .noImage: "This loader always fails."
            }
        }
    }

    var delay = Duration.zero
    var fails = false

    func image(for _: URL) async throws(Failure) -> MarkdownLoadedImage {
        do {
            try await Task.sleep(for: delay)
        } catch {
            throw .cancelled
        }
        guard !fails, let image = Self.gradient(width: 600, height: 300) else { throw .noImage }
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
