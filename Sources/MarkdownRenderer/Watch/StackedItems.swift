#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI

/// Leads from a tap on a link or an image to the action of the app.
///
/// A `Text` only tells which address was tapped, and the same one can appear several times in a document. Links with an action
/// therefore get an address that contains their position.
struct StackedItems: Equatable {
    // MARK: - Public Properties
    let document: MarkdownDocument
    let actions: ItemHandlers<MarkdownItemAction>

    // MARK: - Private Properties
    private static let scheme = "markdown-renderer-item"

    // MARK: - Methods
    /// The address of a link as it is written in the source.
    static func destination(of url: URL) -> URL {
        guard url.scheme == scheme, let query = url.query(percentEncoded: false) else { return url }
        return URL(string: query) ?? url
    }

    /// Replaces the addresses of the links that have an action.
    func marking(_ segment: MarkdownSegment) -> MarkdownSegment {
        var position = segment.textRange.location
        let content: MarkdownSegment.Content
        switch segment.content {
        case let .paragraph(inlines):
            content = .paragraph(marking(inlines, from: &position))
        case let .heading(level, inlines):
            content = .heading(level: level, marking(inlines, from: &position))
        case let .table(chunk):
            let rows = chunk.rows.map { row in
                row.map { cell in
                    // There is a character between two cells.
                    defer { position += 1 }
                    return marking(cell, from: &position)
                }
            }
            content = .table(MarkdownSegment.TableChunk(
                alignments: chunk.alignments, rows: rows, firstRow: chunk.firstRow, isLast: chunk.isLast,
            ))
        case .code, .math, .html, .thematicBreak:
            return segment
        }
        return MarkdownSegment(
            id: segment.id,
            content: content,
            containers: segment.containers,
            textRange: segment.textRange,
            mayContainAttachments: segment.mayContainAttachments,
        )
    }

    private func marking(_ inlines: [MarkdownInline], from position: inout Int) -> [MarkdownInline] {
        inlines.map { inline in
            switch inline {
            case let .emphasis(children): return .emphasis(marking(children, from: &position))
            case let .strong(children): return .strong(marking(children, from: &position))
            case let .strikethrough(children): return .strikethrough(marking(children, from: &position))
            case let .underline(children): return .underline(marking(children, from: &position))
            case let .subscript(children): return .subscript(marking(children, from: &position))
            case let .superscript(children): return .superscript(marking(children, from: &position))
            case let .link(link):
                defer { position += inline.renderedText.utf16.count }
                guard actions.handler(for: link.itemKinds) != nil else { return inline }
                return .link(MarkdownLink(destination: address(of: link, at: position), title: link.title, content: link.content))
            case .text, .code, .keyboardInput, .html, .image, .math, .displayMath, .footnoteReference, .softBreak, .lineBreak:
                position += inline.renderedText.utf16.count
                return inline
            }
        }
    }

    private func address(of link: MarkdownLink, at position: Int) -> String {
        let destination = link.destination.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return "\(Self.scheme):\(position)?\(destination)"
    }

    /// Performs the action for a link that was tapped.
    ///
    /// - Returns: The address to open, or `nil` if the action has done everything.
    @MainActor
    func performAction(for url: URL) -> URL? {
        // A text can contain such an address as well. It then only stands for a link that is really there and has an action.
        guard url.scheme == Self.scheme, let offset = Int(url.path(percentEncoded: false)),
              let item = document.link(at: offset).map({ AnyMarkdownTextItem($0, in: document) }),
              let action = actions.handler(for: item.kinds)
        else { return url }
        return action.perform(item) == .handled ? nil : item.link?.url
    }

    /// Returns what a tap on the image at a position does, or `nil` for nothing.
    @MainActor
    func action(forImageAt offset: Int, loader: (any MarkdownImageLoader)?) -> (() -> Void)? {
        guard let element = document.image(at: offset), case let .image(image) = element.content else { return nil }
        let item = AnyMarkdownTextItem(element, in: document)
        guard let action = actions.handler(for: item.kinds) else { return nil }
        return {
            var item = item
            let key = loader.map { StackedImageCache.Key(loader: $0, source: image.source) }
            item.loadedImage = key.flatMap(StackedImageCache.shared.image)
            // An image does nothing by default, whatever the action returns.
            _ = action.perform(item)
        }
    }
}

extension EnvironmentValues {
    /// Without any actions, this is `nil`.
    @Entry var stackedItems: StackedItems?
}
#endif
