#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI

/// Shows a part of a code block. There is no pasteboard on watchOS, so the header only contains the language.
struct StackedCode: View {
    // MARK: - Environment Properties
    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownCodeBlockStyle) private var style
    @Environment(\.markdownSyntaxHighlighter) private var highlighter
    @Environment(\.font) private var bodyFont

    // MARK: - State Properties
    /// The last result, which can belong to an earlier version of the code.
    @State private var highlighted: HighlightedCode?

    // MARK: - Public Properties
    let chunk: MarkdownSegment.CodeChunk
    let font: Font
    /// The code of the whole block and the index of this part in it, or `nil` for code without a language.
    let block: BlockCode?
    let part: Int

    // MARK: - Private Properties
    private var key: SyntaxStore.Key? {
        guard let block, let highlighter = highlighter.value(standard: StandardSyntaxHighlighter.shared) else { return nil }
        return SyntaxStore.Key(code: block, highlighter: highlighter)
    }

    // MARK: - Subviews
    var body: some View {
        let appearance = style.codeBlockAppearance(configuration: MarkdownCodeBlockConfiguration(
            language: chunk.language,
            theme: theme,
        ))
        let header = chunk.isFirst && chunk.language != nil ? appearance.header.flatMap { $0.showsLanguage ? $0 : nil } : nil
        let isSeparate = header.map { $0.background != nil || $0.separator != nil } ?? true
        let colors = appearance.syntaxColors(in: theme)
        let key = colors == .plain ? nil : key
        VStack(alignment: .leading, spacing: 0) {
            if let header { language(header, appearance: appearance) }
            text(colors: colors, key: key)
                .font(font)
                .foregroundStyle(appearance.textColor ?? theme.text.color)
                .accessibilityTextContentType(.sourceCode)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Code is always written from left to right.
                .environment(\.layoutDirection, .leftToRight)
                .padding(EdgeInsets(
                    top: chunk.isFirst && isSeparate ? appearance.padding.top : 0,
                    leading: appearance.padding.leading,
                    bottom: chunk.isLast ? appearance.padding.bottom : 0,
                    trailing: appearance.padding.trailing,
                ))
        }
        .background { appearance.background.map { shape(radius: appearance.cornerRadius).fill($0) } }
        .overlay { appearance.border.map { border($0, radius: appearance.cornerRadius) } }
        .task(id: key) {
            guard let key, let result = await SyntaxStore.shared.highlightedCode(for: key) else { return }
            highlighted = result
        }
    }

    private func text(colors: MarkdownSyntaxColors, key: SyntaxStore.Key?) -> Text {
        guard let key, let code = SyntaxStore.shared.code(for: key) ?? highlighted?.adapted(to: key.code),
              part < code.tokens.count, !code.tokens[part].isEmpty
        else { return Text(verbatim: chunk.code) }
        return Text(AttributedString(code: chunk.code, tokens: code.tokens[part], colors: colors))
    }

    private func language(
        _ header: MarkdownCodeBlockAppearance.Header,
        appearance: MarkdownCodeBlockAppearance,
    ) -> some View {
        Text(verbatim: chunk.languageName ?? "")
            .font((bodyFont ?? .body).scaled(by: 0.8))
            .foregroundStyle(header.color)
            .lineLimit(1)
            .accessibilityLabel(chunk.spokenTitle)
            .padding(.leading, appearance.padding.leading)
            .padding(.trailing, appearance.padding.trailing)
            .padding(.vertical, max(6, appearance.padding.top) * 2 / 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { header.background.map { shape(radius: appearance.cornerRadius).fill($0) } }
            .overlay(alignment: .bottom) {
                header.separator.map { line in Rectangle().fill(line.color).frame(height: line.width) }
            }
    }

    /// Only the outer corners of the whole block are round.
    private func shape(radius: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: chunk.isFirst ? radius : 0,
            bottomLeadingRadius: chunk.isLast ? radius : 0,
            bottomTrailingRadius: chunk.isLast ? radius : 0,
            topTrailingRadius: chunk.isFirst ? radius : 0,
        )
    }

    /// The parts of a long block have no line between them, because it lies outside of the clipped area.
    private func border(_ line: MarkdownStroke, radius: CGFloat) -> some View {
        shape(radius: radius)
            .strokeBorder(line.color, lineWidth: line.width)
            .padding(.top, chunk.isFirst ? 0 : -line.width)
            .padding(.bottom, chunk.isLast ? 0 : -line.width)
            .clipped()
    }
}

extension AttributedString {
    /// Creates the text of a code block. What has no color of its own gets the color of the view.
    init(code: String, tokens: [MarkdownSyntaxToken], colors: MarkdownSyntaxColors) {
        self.init(code)
        for token in tokens {
            guard let color = colors[token.kind], let range = Range(token.range, in: self) else { continue }
            self[range].swiftUI.foregroundColor = color
        }
    }
}
#endif
