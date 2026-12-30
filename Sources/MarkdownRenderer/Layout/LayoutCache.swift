#if !os(watchOS)
import CoreGraphics
import Dispatch
import MarkdownRendererCore
import SwiftUI
import Synchronization

/// Everything that influences the content of a unit. Units at different positions share a content if their keys are equal.
struct UnitKey: Sendable, Hashable {
    /// The parts of the key apart from the width, because a content can fit several widths.
    struct Identity: Sendable, Hashable {
        let content: MarkdownSegment.Content
        let isQuoted: Bool
        let isRightToLeft: Bool
        /// The known sizes of the attachments in reading order, or empty if there are none.
        let attachments: [AttachmentMetrics?]
        let style: Int
        /// The columns and the evaluated style of a table.
        var table: TableFormat?
        /// The view that replaces the content.
        var customBlock: CustomBlockMetrics?
    }

    let identity: Identity
    let width: CGFloat
}

/// Keeps contents that were laid out, so scrolling back or receiving more text does not lay them out again.
///
/// The cache can be used from any thread. Contents that are still in use stay alive when the cache drops them. Although
/// several views can share a content, it is only drawn on the main actor and thus never by two threads at once.
final class LayoutCache: Sendable {
    /// Counts what happened in the cache, for tests and performance measurements.
    struct Statistics: Sendable, Hashable {
        var hits = 0
        /// The number of units that had to be laid out.
        var layouts = 0
        /// The estimated memory use in bytes.
        var cost = 0
        var count = 0
    }

    private struct Entry {
        let content: any UnitContent
        let cost: Int
        var lastUse: Int
    }

    private struct State {
        // MARK: - Public Properties
        /// Usually one entry per key. While a window is resized there can be several for different widths.
        var entries: [UnitKey.Identity: [Entry]] = [:]
        var clock = 0
        var statistics = Statistics()
        var styles: [RenderStyle: ResolvedStyle] = [:]
        var styleIDs: [RenderStyle: Int] = [:]
        var nextStyleID = 0

        // MARK: - Methods
        mutating func styleID(for style: RenderStyle) -> Int {
            if let id = styleIDs[style] { return id }
            nextStyleID += 1
            styleIDs[style] = nextStyleID
            return nextStyleID
        }

        /// Removes and returns the entries that were not used for the longest time.
        mutating func trim(to limit: Int) -> [Entry] {
            var removed: [Entry] = []
            for entry in entries.values.joined().sorted(by: { $0.lastUse < $1.lastUse }) {
                guard statistics.cost > limit else { break }
                statistics.cost -= entry.cost
                statistics.count -= 1
                removed.append(entry)
            }
            guard let newest = removed.last?.lastUse else { return [] }
            entries = entries.compactMapValues { entries in
                let kept = entries.filter { $0.lastUse > newest }
                return kept.isEmpty ? nil : kept
            }
            return removed
        }
    }

    // MARK: - Public Properties
    static let shared = LayoutCache()

    let tables = TableCache()

    var statistics: Statistics {
        state.withLock { $0.statistics }
    }

    // MARK: - Private Properties
    private let costLimit: Int
    private let state = Mutex(State())
    private let memoryPressure: any DispatchSourceMemoryPressure

    // MARK: - Initializers
    /// - Parameter costLimit: The approximate number of bytes to keep.
    init(costLimit: Int = 32 << 20) {
        self.costLimit = costLimit
        self.memoryPressure = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .global())
        memoryPressure.setEventHandler { [weak self] in self?.removeAll() }
        memoryPressure.activate()
    }

    deinit {
        memoryPressure.cancel()
    }

    // MARK: - Methods
    /// The approximate memory use of a content, measured with TextKit on macOS.
    private static func cost(of content: MarkdownSegment.Content, textLength: Int) -> Int {
        var paragraphCount = 1
        if case let .code(chunk) = content {
            // TextKit treats every line as a paragraph with objects of its own.
            paragraphCount += chunk.code.utf8.count { $0 == UInt8(ascii: "\n") }
        } else if case let .table(chunk) = content {
            // The cells have entries of their own.
            return 500 * chunk.rows.count * (chunk.rows.first?.count ?? 0)
        }
        return 6000 + 2000 * paragraphCount + 50 * textLength
    }

    // MARK: Contents
    /// Looks up several contents at once, which is much faster than one by one.
    func contents(for keys: [UnitKey]) -> [(any UnitContent)?] {
        state.withLock { state in
            keys.map { key in
                guard var entries = state.entries[key.identity],
                      let index = entries.firstIndex(where: { $0.content.reusableWidths.contains(key.width) })
                else { return nil }
                state.statistics.hits += 1
                state.clock += 1
                entries[index].lastUse = state.clock
                state.entries[key.identity] = entries
                return entries[index].content
            }
        }
    }

    /// - Parameter textLength: The number of UTF-16 code units in the content.
    func insert(_ content: any UnitContent, for key: UnitKey, textLength: Int) {
        let evicted: [Entry] = state.withLock { state in
            state.statistics.layouts += 1
            var entries = state.entries[key.identity] ?? []
            // Another thread can have finished the same unit in the meantime.
            guard !entries.contains(where: { $0.content.reusableWidths.contains(key.width) }) else { return [] }
            state.clock += 1
            let cost = Self.cost(of: key.identity.content, textLength: textLength)
                + content.attachments.reduce(0) { $0 + 16000 + $1.source.byteCount }
            entries.append(Entry(content: content, cost: cost, lastUse: state.clock))
            state.entries[key.identity] = entries
            state.statistics.cost += cost
            state.statistics.count += 1
            // Making more room than necessary avoids sorting again for every new entry.
            return state.statistics.cost > costLimit ? state.trim(to: costLimit / 4 * 3) : []
        }
        Self.release(evicted)
    }

    /// Removes a content that will not be needed again, such as the previous version of a paragraph that is still growing.
    func remove(_ key: UnitKey) {
        state.withLock { state in
            guard let entries = state.entries.removeValue(forKey: key.identity) else { return }
            state.statistics.cost -= entries.reduce(0) { $0 + $1.cost }
            state.statistics.count -= entries.count
        }
    }

    /// Removes all contents, but keeps the few styles. With new identifiers, everything on screen would be laid out again.
    func removeAll() {
        Self.release(state.withLock { $0.trim(to: 0) })
    }

    /// Destroys contents in the background, because thousands of TextKit objects would block the main thread noticeably.
    private static func release(_ entries: [Entry]) {
        guard !entries.isEmpty else { return }
        DispatchQueue.global(qos: .utility).async {
            withExtendedLifetime(entries) {}
        }
    }

    // MARK: Styles
    func resolvedStyle(for style: RenderStyle) -> ResolvedStyle {
        state.withLock { state in
            if let resolved = state.styles[style] { return resolved }
            if state.styles.count >= 32 {
                // Happens when a style changes continuously, for example during an animation. The identifiers are not
                // used again, so the contents of forgotten styles are evicted over time.
                state.styles = [:]
                state.styleIDs = [:]
            }
            let id = ResolvedStyle.ID(text: state.styleID(for: style.withoutArrangement), table: state.styleID(for: style))
            let resolved = ResolvedStyle(style, id: id)
            state.styles[style] = resolved
            return resolved
        }
    }
}

extension RenderStyle {
    /// The style without the properties that only matter for tables or for the arrangement of the units.
    ///
    /// Changing one of them does not lay out the text again.
    fileprivate var withoutArrangement: RenderStyle {
        var style = self
        let defaults = MarkdownTheme.default
        style.tableLayout = .scrolls
        style.tableStyle = AutomaticMarkdownTableStyle()
        style.layoutDirection = .leftToRight
        style.theme.blockSpacing = defaults.blockSpacing
        style.theme.thematicBreak.color = defaults.thematicBreak.color
        style.theme.list = defaults.list
        style.theme.headings.spacingBefore = defaults.headings.spacingBefore
        style.theme.blockQuote.barColor = defaults.blockQuote.barColor
        style.theme.blockQuote.barWidth = defaults.blockQuote.barWidth
        style.theme.blockQuote.indentation = defaults.blockQuote.indentation
        // Only the size of the font influences the text. Its color is applied when it is drawn.
        style.codeBlockStyle = AutomaticMarkdownCodeBlockStyle()
        style.theme.codeBlock = defaults.codeBlock
        style.theme.codeBlock.scale = theme.codeBlock.scale
        return style
    }
}
#endif
