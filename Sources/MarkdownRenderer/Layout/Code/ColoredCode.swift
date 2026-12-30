#if !os(watchOS)
import CoreText
import Foundation

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Draws lines of code in several colors with Core Text.
///
/// TextKit still does the layout, the selection and everything else. This only draws the lines at the positions they already
/// have. TextKit could do that with rendering attributes, but it takes two to four times as long on the main thread. These are
/// the times for 64 lines of Swift on an M5 Pro, with macOS and with the iOS simulator:
///
/// | | TextKit | Core Text |
/// |---|---|---|
/// | Usual code | 1.5 and 1.7 ms | 0.7 ms |
/// | Every word has a color | 4.5 and 5.2 ms | 1.4 ms |
///
/// Colors in the text itself would be another way, but every change of the tokens would need a new layout.
///
/// The result looks the same. Only emoji can be shifted by a fraction of a pixel, except on macOS.
@MainActor
struct ColoredCode {
    /// Everything that determines the colors, for the appearance in which they were resolved.
    struct Colors: Equatable {
        // MARK: - Private Properties
        private let base: CGColor
        private let palette: [MarkdownSyntaxToken.Kind: CGColor]
        private let tokens: [MarkdownSyntaxToken]
        private let highlights: [TextColorSpan]

        // MARK: - Initializers
        /// - Parameter base: The color of the code without a color of its own.
        init(_ colors: CodeColors, base: PlatformColor, highlights: [TextColorSpan]) {
            self.base = base.cgColor
            self.palette = colors.palette.colors.mapValues(\.cgColor)
            self.tokens = colors.tokens
            self.highlights = highlights
        }

        // MARK: - Methods
        fileprivate func apply(to string: NSMutableAttributedString) {
            let key = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
            let whole = NSRange(location: 0, length: string.length)
            string.removeAttribute(.foregroundColor, range: whole)
            string.addAttribute(key, value: base, range: whole)
            for token in tokens {
                guard let color = palette[token.kind] else { continue }
                string.addAttribute(key, value: color, range: NSIntersectionRange(token.range, whole))
            }
            for highlight in highlights {
                string.addAttribute(key, value: highlight.color.cgColor, range: NSIntersectionRange(highlight.range, whole))
            }
        }
    }

    // MARK: - Public Properties
    let colors: Colors

    // MARK: - Private Properties
    /// Longer lines have one color, because creating them for the main thread would take too long.
    private static let maximumLineLength = 5000

    private let string: NSAttributedString
    private var lines: [Int: CTLine] = [:]

    // MARK: - Initializers
    init(_ string: NSAttributedString, colors: Colors) {
        let colored = NSMutableAttributedString(attributedString: string)
        colors.apply(to: colored)
        self.string = colored
        self.colors = colors
    }

    // MARK: - Methods
    /// - Returns: `false` if the line has to be drawn in a different way.
    mutating func draw(_ line: TextLine, in context: CGContext) -> Bool {
        guard line.range.length <= Self.maximumLineLength else { return false }
        let typesetLine = lines[line.range.location]
            ?? CTLineCreateWithAttributedString(string.attributedSubstring(from: line.range))
        lines[line.range.location] = typesetLine
        context.saveGState()
        // The context is flipped, and text would be upside down.
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(x: line.frame.minX, y: line.baseline)
        CTLineDraw(typesetLine, context)
        context.restoreGState()
        return true
    }
}
#endif
