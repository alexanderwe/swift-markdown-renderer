#if !os(watchOS)
import Foundation
import MarkdownRendererCore

/// The colors of the code in a view.
///
/// 1. ``update(_:visible:nearby:)`` adds the colors that are known to a layout, and requests the others.
/// 2. ``didHighlight`` is called when some have arrived, so that the layout can be updated again.
@MainActor
final class SyntaxController {
    /// A code block near the visible area.
    private struct Block {
        /// The newest code, with tokens that can still be a guess.
        var current: HighlightedCode
        var key: SyntaxStore.Key
        /// The last result, which can belong to an earlier version of the code.
        var result: SyntaxStore.Result?
        var request: SyntaxStore.Request?
        var isVisible: Bool
        /// Whether the code was compared with the one in the document since that has changed.
        var isChecked = true

        var isFinished: Bool { result?.code.code == key.code }
    }

    // MARK: - Public Properties
    var highlighter: (any MarkdownSyntaxHighlighter)? {
        didSet { removeAll() }
    }

    var didHighlight: (() -> Void)?

    // MARK: - Private Properties
    private let store: SyntaxStore
    private var blocks: [MarkdownBlock.ID: Block] = [:]
    private var isUpdateScheduled = false

    // MARK: - Initializers
    init(store: SyntaxStore = .shared) {
        self.store = store
    }

    isolated deinit {
        removeAll()
    }

    // MARK: - Methods
    private func removeAll() {
        for block in blocks.values { block.request.map(store.cancel) }
        blocks = [:]
    }

    /// Call this when the document was replaced.
    func documentDidChange() {
        for id in blocks.keys { blocks[id]?.isChecked = false }
    }

    // MARK: Layout
    /// Colors the code of a layout as far as possible, and requests what is missing. Code that is far away is forgotten.
    ///
    /// - Parameters:
    ///   - visible: The units that somebody can see.
    ///   - nearby: The units that can become visible soon.
    /// - Returns: Whether the layout has other colors now.
    @discardableResult
    func update(_ layout: inout DocumentLayout, visible: Range<Int>, nearby: Range<Int>) -> Bool {
        guard highlighter != nil else { return false }
        var hasChanged = false
        var remaining = blocks
        // What is visible comes first.
        let ranges = [visible, nearby.lowerBound ..< visible.lowerBound, visible.upperBound ..< nearby.upperBound]
        for index in ranges.joined() {
            let unit = layout.units[index]
            guard case let .code(chunk) = unit.segment.content, let language = chunk.language, !language.isEmpty,
                  let colors = unit.codeColors, !colors.palette.isEmpty
            else { continue }
            let id = unit.id.block
            if remaining.removeValue(forKey: id) != nil {
                // A block consists of several units, and the visible ones are the first.
                blocks[id]?.isVisible = visible.contains(index)
                blocks[id]?.request?.isVisible = visible.contains(index)
            }
            if blocks[id]?.isChecked != true { check(id, unit: index, in: layout, isVisible: visible.contains(index)) }
            guard let tokens = blocks[id]?.current.tokens, unit.id.part < tokens.count, colors.tokens != tokens[unit.id.part]
            else { continue }
            var newColors = colors
            newColors.tokens = tokens[unit.id.part]
            layout.setCodeColors(newColors, at: index)
            hasChanged = true
        }
        for (id, block) in remaining {
            block.request.map(store.cancel)
            blocks[id] = nil
        }
        return hasChanged
    }

    /// Compares the code of a block with the one in the document.
    private func check(_ id: MarkdownBlock.ID, unit index: Int, in layout: DocumentLayout, isVisible: Bool) {
        guard let highlighter, let code = layout.code(ofUnitAt: index) else { return }
        if let known = highlighter as? any IncrementalSyntaxHighlighter, !known.knows(code.language) {
            blocks[id]?.request.map(store.cancel)
            blocks[id] = nil
            return
        }
        let key = SyntaxStore.Key(code: code, highlighter: highlighter)
        guard var block = blocks[id] else {
            let known = store.code(for: key)
            blocks[id] = Block(
                current: known ?? .plain(code),
                key: key,
                result: known.map { SyntaxStore.Result(code: $0) },
                isVisible: isVisible,
            )
            return requestIfNeeded(id)
        }
        block.isChecked = true
        if block.key.code == code {
            // No more code has arrived, so the structure is probably not needed anymore.
            if block.isFinished { block.result?.state = nil }
            blocks[id] = block
            return
        }
        block.key = key
        if let known = store.code(for: key) {
            block.current = known
            block.result = SyntaxStore.Result(code: known)
        } else {
            block.current = block.current.adapted(to: code)
        }
        blocks[id] = block
        requestIfNeeded(id)
    }

    // MARK: Highlighting
    /// Requests the newest version of the code. While an earlier one is highlighted, it has to wait.
    private func requestIfNeeded(_ id: MarkdownBlock.ID) {
        guard let block = blocks[id] else { return }
        if block.isFinished {
            block.request.map(store.cancel)
            blocks[id]?.request = nil
        } else if let request = block.request {
            request.update(block.key, previous: block.result)
        } else {
            blocks[id]?.request = store.highlight(
                block.key,
                previous: block.result,
                isVisible: block.isVisible,
            ) { [weak self] result in
                self?.receive(result, for: id)
            }
        }
    }

    private func receive(_ result: SyntaxStore.Result, for id: MarkdownBlock.ID) {
        guard var block = blocks[id], let request = block.request else { return }
        // Only the newest version of a message that is being received can be shown again.
        if let previous = block.result?.code.code, result.code.code.continues(previous) {
            store.remove(SyntaxStore.Key(code: previous, highlighter: request.key.highlighter))
        }
        block.request = nil
        let isFirst = block.result == nil
        block.result = result
        if block.isFinished {
            // Most code never changes. It is not worth keeping its structure.
            if isFirst { block.result?.state = nil }
            block.current = result.code
        } else {
            block.current = result.code.adapted(to: block.key.code)
        }
        blocks[id] = block
        requestIfNeeded(id)
        scheduleUpdate()
    }

    /// Waits for other blocks that are ready at the same time.
    private func scheduleUpdate() {
        guard !isUpdateScheduled else { return }
        isUpdateScheduled = true
        Task { [weak self] in
            self?.isUpdateScheduled = false
            self?.didHighlight?()
        }
    }

    // MARK: Preparation
    /// Highlights all code of a document for other views.
    func prepare(_ document: MarkdownDocument) async {
        guard let highlighter else { return }
        var segments = document.segments[...]
        while let first = segments.first, !Task.isCancelled {
            guard case .code = first.content else {
                segments = segments.dropFirst()
                continue
            }
            let parts = segments.prefix { $0.id.block == first.id.block }
            segments = segments.dropFirst(parts.count)
            guard let code = BlockCode(parts.compactMap(\.codeChunk)),
                  (highlighter as? any IncrementalSyntaxHighlighter)?.knows(code.language) != false
            else { continue }
            await store.prepare(SyntaxStore.Key(code: code, highlighter: highlighter))
        }
    }
}

extension HighlightedCode {
    /// Code whose tokens are not known yet.
    fileprivate static func plain(_ code: BlockCode) -> HighlightedCode {
        HighlightedCode(code: code, tokens: code.parts.map { _ in [] })
    }
}

extension DocumentLayout {
    /// The code of the whole block that a unit belongs to.
    fileprivate func code(ofUnitAt index: Int) -> BlockCode? {
        let id = units[index].id.block
        let start = units[..<index].lastIndex { $0.id.block != id }.map { $0 + 1 } ?? 0
        return BlockCode(units[start...].prefix { $0.id.block == id }.compactMap(\.segment.codeChunk))
    }
}
#endif

extension MarkdownSegment {
    var codeChunk: CodeChunk? {
        if case let .code(chunk) = content { chunk } else { nil }
    }
}
