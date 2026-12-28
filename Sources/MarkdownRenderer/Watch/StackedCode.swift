#if os(watchOS) || DEBUG
import MarkdownCore
import SwiftUI

/// Shows a part of a code block. There is no pasteboard on watchOS, so the header only contains the language.
struct StackedCode: View {
    let chunk: MarkdownSegment.CodeChunk
    let font: Font

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownCodeBlockStyle) private var style
    @Environment(\.font) private var bodyFont

    var body: some View {
        let appearance = style.codeBlockAppearance(configuration: MarkdownCodeBlockConfiguration(
            language: chunk.language,
            theme: theme,
        ))
        let header = chunk.isFirst && chunk.language != nil ? appearance.header.flatMap { $0.showsLanguage ? $0 : nil } : nil
        let isSeparate = header.map { $0.background != nil || $0.separator != nil } ?? true
        VStack(alignment: .leading, spacing: 0) {
            if let header { language(header, appearance: appearance) }
            Text(verbatim: chunk.code)
                .font(font)
                .foregroundStyle(appearance.color ?? theme.text.color)
                .accessibilityTextContentType(.sourceCode)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Code is always written from left to right.
                .environment(\.layoutDirection, .leftToRight)
                .padding(.horizontal, appearance.padding)
                .padding(.top, chunk.isFirst && isSeparate ? appearance.padding : 0)
                .padding(.bottom, chunk.isLast ? appearance.padding : 0)
        }
        .background { appearance.background.map { shape(radius: appearance.cornerRadius).fill($0) } }
        .overlay { appearance.border.map { border($0, radius: appearance.cornerRadius) } }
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
            .padding(.horizontal, appearance.padding)
            .padding(.vertical, max(6, appearance.padding) * 2 / 3)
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
#endif
