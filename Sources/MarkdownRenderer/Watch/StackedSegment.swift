#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI

/// Shows the content of a segment without its surroundings.
struct StackedSegment: View {
    // MARK: - Environment Properties
    @Environment(\.markdownTheme) private var theme
    @Environment(\.font) private var font

    // MARK: - Public Properties
    let segment: MarkdownSegment
    let isQuoted: Bool
    /// The whole code block that the segment is a part of.
    let code: BlockCode?

    // MARK: - Private Properties
    private var bodyFont: Font { font ?? .body }

    private var textColor: Color {
        isQuoted ? theme.blockQuote.color ?? theme.text.color : theme.text.color
    }

    private var codeFont: Font {
        bodyFont.monospaced().scaled(by: theme.codeBlock.scale)
    }

    // MARK: - Subviews
    var body: some View {
        content
            // The text wraps, but it is never cut off because there is too little space.
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var content: some View {
        switch segment.content {
        case let .paragraph(inlines) where inlines.containsOnlyImages:
            StackedImages(inlines: inlines, offset: segment.textRange.location)
        case let .paragraph(inlines):
            text(inlines, font: bodyFont)
                .foregroundStyle(textColor)
        case let .heading(level, inlines):
            heading(level: level, inlines)
        case let .code(chunk):
            StackedCode(chunk: chunk, font: codeFont, block: code, part: segment.id.part)
        case let .table(table):
            StackedTable(table: table)
                .foregroundStyle(textColor)
        case let .math(latex):
            Text(verbatim: latex)
                .font(codeFont)
                .foregroundStyle(textColor)
                .frame(maxWidth: .infinity)
        case let .html(html):
            Text(verbatim: html)
                .font(codeFont)
                .foregroundStyle(theme.text.secondaryColor)
                .leftToRight()
        case .thematicBreak:
            Rectangle()
                .fill(theme.thematicBreak.color)
                .frame(height: max(0, theme.thematicBreak.width))
                .accessibilityHidden(true)
        }
    }

    private func text(_ inlines: [MarkdownInline], font: Font) -> Text {
        Text(AttributedString(inlines, font: font, theme: theme)).font(font)
    }

    private func heading(level: Int, _ inlines: [MarkdownInline]) -> some View {
        let scales = theme.headings.scales
        let scale = scales.isEmpty ? 1 : scales[min(max(level, 1), scales.count) - 1]
        let text = text(inlines, font: bodyFont.scaled(by: scale).weight(theme.headings.weight))
        return (theme.headings.design.map { text.fontDesign($0) } ?? text)
            .foregroundStyle(theme.headings.color ?? textColor)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHeading(AccessibilityHeadingLevel(level))
    }
}

extension View {
    /// Shows code from left to right, whatever the language of the app is.
    fileprivate func leftToRight() -> some View {
        multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .leftToRight)
    }
}

extension AccessibilityHeadingLevel {
    fileprivate init(_ level: Int) {
        let levels: [AccessibilityHeadingLevel] = [.h1, .h2, .h3, .h4, .h5, .h6]
        self = levels[min(max(level, 1), levels.count) - 1]
    }
}

extension AttributedString {
    // MARK: - Initializers
    /// Creates the text of a paragraph, a heading or a table cell.
    ///
    /// - Parameter font: The font of the surrounding text, from which the fonts for code and footnotes are derived.
    init(_ inlines: [MarkdownInline], font: Font, theme: MarkdownTheme) {
        self.init()
        for inline in inlines {
            append(Self(inline, font: font, theme: theme))
        }
    }

    private init(_ inline: MarkdownInline, font: Font, theme: MarkdownTheme) {
        switch inline {
        case .text, .softBreak:
            self.init(inline.renderedText)
        case .lineBreak:
            self.init("\n")
        case let .html(html):
            self.init(html)
            self.swiftUI.foregroundColor = theme.text.secondaryColor
        case let .code(code), let .keyboardInput(code):
            self.init(code)
            self.swiftUI.font = font.monospaced().scaled(by: theme.inlineCode.scale)
            self.swiftUI.foregroundColor = theme.inlineCode.color
            self.swiftUI.backgroundColor = theme.inlineCode.background
        case let .emphasis(children):
            self.init(children, font: font.italic(), theme: theme)
            insert(.emphasized)
        case let .strong(children):
            self.init(children, font: font.bold(), theme: theme)
            insert(.stronglyEmphasized)
        case let .strikethrough(children):
            self.init(children, font: font, theme: theme)
            self.swiftUI.strikethroughStyle = .single
        case let .underline(children):
            self.init(children, font: font, theme: theme)
            self.swiftUI.underlineStyle = .single
        case let .subscript(children):
            self.init(script: children, font: font.scaled(by: 0.7), baselineOffset: -2, theme: theme)
        case let .superscript(children):
            self.init(script: children, font: font.scaled(by: 0.7), baselineOffset: 4, theme: theme)
        case let .link(link):
            self.init(link.content, font: font, theme: theme)
            self.link = URL(string: link.destination)
            if let color = theme.text.linkColor {
                self.swiftUI.foregroundColor = color
            }
            if theme.text.linkUnderline == .always {
                self.swiftUI.underlineStyle = .single
            }
        case let .image(image):
            // A `Text` cannot load images, so those within a line are represented by their description.
            let name = image.source.split(separator: "/").last.map(String.init)
            self.init(image.label.isEmpty ? name ?? "" : image.label)
            self.swiftUI.foregroundColor = theme.text.secondaryColor
        case let .math(latex), let .displayMath(latex):
            self.init(latex)
            self.swiftUI.font = font.monospaced().scaled(by: theme.inlineCode.scale)
        case let .footnoteReference(number, _):
            self.init(script: [.text(String(number))], font: font.scaled(by: 0.7), baselineOffset: 4, theme: theme)
        }
    }

    /// Creates a subscript or a superscript, which can contain another one.
    private init(script: [MarkdownInline], font: Font, baselineOffset: CGFloat, theme: MarkdownTheme) {
        self.init(script, font: font, theme: theme)
        for run in runs {
            self[run.range].swiftUI.font = run.swiftUI.font ?? font
            self[run.range].swiftUI.baselineOffset = (run.swiftUI.baselineOffset ?? 0) + baselineOffset
        }
    }

    // MARK: - Methods
    /// Adds emphasis to the parts that may already have another one. `Text` picks the matching face of the font.
    private mutating func insert(_ intent: InlinePresentationIntent) {
        for run in runs {
            self[run.range].inlinePresentationIntent = (run.inlinePresentationIntent ?? []).union(intent)
        }
    }
}
#endif
