// Debug builds of all platforms contain these views, so that they can be tested on a Mac.
#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI

/// Shows a document with the views of SwiftUI, because there is no TextKit on watchOS.
struct StackedDocument: View {
    // MARK: - Environment Properties
    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownBlockViews) private var blockViews
    @Environment(\.markdownItemActions) private var itemActions
    @Environment(\.font) private var font
    @Environment(\.fontResolutionContext) private var fontContext
    @Environment(\.lineSpacing) private var lineSpacing
    @Environment(\.multilineTextAlignment) private var alignment
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityPreferences) private var accessibilityPreferences

    // MARK: - Public Properties
    /// Creating all rows at once takes too long from about this number on. A lazy stack only creates the visible ones, but it
    /// always fills the available width.
    static let lazyRowCount = 50

    let document: MarkdownDocument

    // MARK: - Subviews
    var body: some View {
        let bodyFont = RenderStyle(font: font, fontContext: fontContext).bodyFont
        var theme = theme
        theme.text.linkUnderline = theme.text.linkUnderline
            .isVisible(automatic: accessibilityPreferences.underlinesLinks) ? .always : .never
        let customBlocks = document.customBlocks(of: blockViews.kinds)
        let rows = StackedRow.rows(
            for: document.segments.joiningParts(of: customBlocks),
            theme: theme,
            fontSize: bodyFont.pointSize,
            lineSpacing: lineSpacing,
            isRightToLeft: layoutDirection == .rightToLeft,
        )
        let isRightToLeft = rows.first?.isRightToLeft ?? false
        // Rows can only be aligned to different edges, or to the center, if they all fill the width.
        let fillsWidth = alignment != .leading || rows.contains { $0.isRightToLeft != isRightToLeft }
        let rowViews = rowViews(rows, customBlocks: customBlocks, fillsWidth: fillsWidth)
        return Group {
            if rows.count < Self.lazyRowCount {
                VStack(alignment: .leading, spacing: 0) { rowViews }
            } else {
                LazyVStack(alignment: .leading, spacing: 0) { rowViews }
            }
        }
        .environment(\.layoutDirection, isRightToLeft ? .rightToLeft : .leftToRight)
        .environment(\.markdownTheme, theme)
        // A design that was set with `fontDesign(_:)` would also replace the design of code. The resolved font contains it.
        .font(Font(bodyFont.ctFont))
        .fontDesign(nil)
    }

    private func rowViews(_ rows: [StackedRow], customBlocks: [CustomBlock], fillsWidth: Bool) -> some View {
        let customBlocks = Dictionary(uniqueKeysWithValues: customBlocks.map { ($0.id, $0) })
        let items = itemActions.isEmpty ? nil : StackedItems(document: document, actions: itemActions)
        return ForEach(rows) { row in
            StackedRowView(
                row: row,
                items: items,
                customView: customBlocks[row.id].flatMap { blockViews.view(for: $0, in: document)?.body },
            )
            .frame(
                maxWidth: fillsWidth ? .infinity : nil,
                alignment: Alignment(horizontal: alignment.horizontal, vertical: .top),
            )
            .environment(\.layoutDirection, row.isRightToLeft ? .rightToLeft : .leftToRight)
        }
    }
}

extension OpenURLAction {
    /// Returns an action that only opens links if the app allows it, like the views of the other platforms do.
    ///
    /// - Parameter items: Knows the links that do something else.
    func asking(_ permission: MarkdownLinkPermission?, items: StackedItems? = nil) -> OpenURLAction {
        OpenURLAction { tappedURL in
            guard let url = items.map({ $0.performAction(for: tappedURL) }) ?? tappedURL else { return .handled }
            guard let permission else {
                Hint.links.show()
                return .discarded
            }
            guard permission.allows(url) else { return .discarded }
            self(url)
            return .handled
        }
    }
}

/// A segment, or a whole table, and its position. The space around it is part of the row, so that quote bars have no gaps.
struct StackedRow: Identifiable {
    struct QuoteBar: Hashable {
        let leading: CGFloat
        /// Whether the row above belongs to the same quote, so the bar also fills the space between them.
        let isContinued: Bool
    }

    struct Marker: Hashable {
        let marker: MarkdownSegment.Marker
        /// The distance from the leading edge to the text the marker belongs to.
        let trailing: CGFloat
    }

    // MARK: - Public Properties
    let segment: MarkdownSegment
    let isRightToLeft: Bool
    let spacing: CGFloat
    let indentation: CGFloat
    let quoteBars: [QuoteBar]
    let markers: [Marker]
    /// The whole code block that the segment is a part of, or `nil` for code without a language.
    var code: BlockCode?

    var id: MarkdownSegment.ID { segment.id }
    var isQuoted: Bool { !quoteBars.isEmpty }

    // MARK: - Methods
    static func rows(
        for segments: [MarkdownSegment],
        theme: MarkdownTheme,
        fontSize: CGFloat,
        lineSpacing: CGFloat = 0,
        isRightToLeft: Bool = false,
    ) -> [StackedRow] {
        let segments = segments.joiningTables
        let directions = segments.areRightToLeft(default: isRightToLeft)
        let codes = Dictionary(grouping: segments.filter { $0.codeChunk != nil }, by: \.id.block)
            .compactMapValues { BlockCode($0.compactMap(\.codeChunk)) }
        var previous: MarkdownSegment?
        // The other rows of a list item have to be indented like the first one, which contains the marker.
        var indentations: [MarkdownBlock.ID: CGFloat] = [:]
        return zip(segments, directions).map { segment, isRightToLeft in
            var leading: CGFloat = 0
            var quoteBars: [QuoteBar] = []
            var markers: [Marker] = []
            for (depth, container) in segment.containers.enumerated() {
                switch container {
                case let .blockQuote(id):
                    let isContinued = previous.map { depth < $0.containers.count && $0.containers[depth].id == id } ?? false
                    quoteBars.append(QuoteBar(leading: leading, isContinued: isContinued))
                    leading += theme.blockQuote.indentation
                case let .listItem(id, marker, _), let .footnote(id, marker):
                    let indentation = indentations[id] ?? max(theme.list.indentation, marker?.width(fontSize: fontSize) ?? 0)
                    indentations[id] = indentation
                    leading += indentation
                    if let marker {
                        markers.append(Marker(marker: marker, trailing: leading))
                    }
                }
            }
            defer { previous = segment }
            return StackedRow(
                segment: segment,
                isRightToLeft: isRightToLeft,
                spacing: previous.map { theme.spacing(between: $0, and: segment, lineSpacing: lineSpacing) } ?? 0,
                indentation: leading,
                quoteBars: quoteBars,
                markers: markers,
                code: codes[segment.id.block],
            )
        }
    }
}

extension [MarkdownSegment] {
    // MARK: - Private Properties
    /// Joins the parts of long tables, because only a single grid can align the columns of all rows.
    fileprivate var joiningTables: [MarkdownSegment] {
        reduce(into: []) { result, segment in
            guard case let .table(chunk) = segment.content, !chunk.isFirst,
                  let previous = result.last, case let .table(start) = previous.content
            else { return result.append(segment) }
            result[result.count - 1] = MarkdownSegment(
                id: previous.id,
                content: .table(MarkdownSegment.TableChunk(
                    alignments: start.alignments,
                    rows: start.rows + chunk.rows,
                    firstRow: 0,
                    isLast: chunk.isLast,
                )),
                containers: previous.containers,
                textRange: NSUnionRange(previous.textRange, segment.textRange),
            )
        }
    }

    // MARK: - Methods
    /// Removes all but the first part of every custom block.
    fileprivate func joiningParts(of blocks: [CustomBlock]) -> [MarkdownSegment] {
        let continuations = Set(blocks.flatMap { $0.segments.dropFirst() })
        return continuations.isEmpty ? self : indices.filter { !continuations.contains($0) }.map { self[$0] }
    }
}

extension MarkdownSegment.Marker {
    /// The approximate width of the marker and the gap behind it.
    fileprivate func width(fontSize: CGFloat) -> CGFloat {
        switch self {
        case .bullet: fontSize
        case .checkbox: 1.6 * fontSize
        // Room for two digits from the start, so the text does not move when a list reaches its tenth item.
        case let .number(number): (CGFloat(max(2, String(number).count)) * 0.65 + 0.7) * fontSize
        }
    }
}

struct StackedRowView: View {
    // MARK: - Environment Properties
    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownLinkPermission) private var linkPermission
    @Environment(\.openURL) private var openURL

    // MARK: - Public Properties
    let row: StackedRow
    /// The actions of the app for links and images.
    var items: StackedItems?
    /// The view of the app that replaces the segment.
    var customView: AnyView?

    // MARK: - Subviews
    @ViewBuilder private var content: some View {
        if let customView {
            // Several views become a single one.
            VStack(alignment: .leading) { customView }
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.markdownBlockViews, CustomBlockViews())
        } else {
            StackedSegment(segment: items?.marking(row.segment) ?? row.segment, isQuoted: row.isQuoted, code: row.code)
                // The permission is about the text. The app knows itself which links its own views contain.
                .environment(\.openURL, openURL.asking(linkPermission, items: items))
                .environment(\.stackedItems, items)
        }
    }

    var body: some View {
        content
            .padding(.leading, row.indentation)
            .overlay(alignment: .leadingFirstTextBaseline) {
                ForEach(row.markers, id: \.trailing) { marker in
                    StackedMarker(marker: marker.marker)
                        // Although it lies above the text, VoiceOver has to read it first.
                        .accessibilitySortPriority(1)
                        .padding(.trailing, 5)
                        .frame(width: marker.trailing, alignment: .trailing)
                }
            }
            .padding(.top, row.spacing)
            .background(alignment: .leading) {
                ZStack(alignment: .leading) {
                    ForEach(row.quoteBars, id: \.leading) { bar in
                        Rectangle()
                            .fill(theme.blockQuote.barColor)
                            .frame(width: theme.blockQuote.barWidth)
                            .padding(.leading, bar.leading)
                            .padding(.top, bar.isContinued ? 0 : row.spacing)
                    }
                }
            }
            .accessibilityElement(children: row.markers.isEmpty || customView != nil ? .contain : .combine)
    }
}

private struct StackedMarker: View {
    // MARK: - Environment Properties
    @Environment(\.markdownTheme) private var theme
    @Environment(\.layoutDirection) private var layoutDirection

    // MARK: - Public Properties
    let marker: MarkdownSegment.Marker

    // MARK: - Subviews
    var body: some View {
        Group {
            switch marker {
            case let .bullet(level):
                Text(verbatim: level == 0 ? "•" : level == 1 ? "◦" : "▪︎")
                    .accessibilityHidden(true)
            case let .number(number):
                // Digits and dots have no direction of their own. The invisible mark puts the dot on the side of the text.
                Text(verbatim: layoutDirection == .rightToLeft ? "\(number).\u{200F}" : "\(number).").monospacedDigit()
            case let .checkbox(checkbox):
                Image(systemName: checkbox == .checked ? "checkmark.square.fill" : "square")
                    .imageScale(.small)
                    .accessibilityLabel(checkbox == .checked ? Text("Checked", bundle: .module) : Text(
                        "Not checked",
                        bundle: .module,
                    ))
            }
        }
        .foregroundStyle(theme.list.markerColor ?? theme.text.color)
        .lineLimit(1)
        .fixedSize()
    }
}

extension TextAlignment {
    fileprivate var horizontal: HorizontalAlignment {
        switch self {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }
}
#endif
