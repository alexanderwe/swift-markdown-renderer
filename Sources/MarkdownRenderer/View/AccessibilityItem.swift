#if !os(watchOS)
import Foundation
import MarkdownRendererCore

/// What assistive technologies need to know about a unit.
struct AccessibilityItem: Hashable {
    enum Role: Hashable {
        case text
        case heading(level: Int)
        case code(language: String?)
        /// Nothing but images, without a link.
        case image
        case table
        case math
        case separator
    }

    let role: Role
    /// The text to read. Images are represented by their alternative text and formulas by their LaTeX source. Empty for tables,
    /// see ``AccessibleTable``.
    let label: String
    /// The marker of the list item that starts with this unit.
    let marker: MarkdownSegment.Marker?
    let isQuoted: Bool
}

extension MarkdownSegment {
    var accessibilityItem: AccessibilityItem {
        let (role, label): (AccessibilityItem.Role, String) =
            switch content {
            case let .paragraph(inlines): (inlines.isImage ? .image : .text, inlines.spokenText)
            case let .heading(level, inlines): (.heading(level: level), inlines.spokenText)
            case let .code(chunk): (.code(language: chunk.language), chunk.code)
            case .table: (.table, "")
            case let .math(latex): (.math, latex)
            case let .html(html): (.text, html)
            case .thematicBreak: (.separator, "")
            }
        let marker = containers.lazy.compactMap { container -> Marker? in
            switch container {
            case let .listItem(_, marker, _), let .footnote(_, marker): marker
            case .blockQuote: nil
            }
        }.last
        let isQuoted = containers.contains { if case .blockQuote = $0 { true } else { false } }
        return AccessibilityItem(role: role, label: label, marker: marker, isQuoted: isQuoted)
    }
}

extension [MarkdownInline] {
    // MARK: - Public Properties
    var spokenText: String {
        reduce(into: "") { result, inline in
            switch inline {
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children): result += children.spokenText
            case let .link(link):
                let text = link.content.spokenText
                // A link must not become unreachable, even if its image has no description.
                result += text.isEmpty && link.content.containsOnlyImages ? link.spokenDestination : text
            case let .image(image): result += image.label
            case let .math(latex), let .displayMath(latex): result += latex
            case .lineBreak: result += "\n"
            case .text, .code, .keyboardInput, .html, .footnoteReference, .softBreak: result += inline.renderedText
            }
        }
    }

    // MARK: - Private Properties
    /// Whether there are only images that do not belong to a link.
    fileprivate var isImage: Bool {
        containsOnlyImages && !contains { if case .link = $0 { true } else { false } }
    }
}
#endif
