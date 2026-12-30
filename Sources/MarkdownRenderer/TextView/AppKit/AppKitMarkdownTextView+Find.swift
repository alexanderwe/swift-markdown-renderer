#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore

/// Searching the text with the find bar of the scroll view.
extension MarkdownTextView {
    // MARK: - Public Properties
    /// The commands of the Find menu, of which apps use either one.
    nonisolated static let findCommands: Set<Selector> = [
        #selector(NSResponder.performTextFinderAction(_:)),
        #selector(performFindPanelAction(_:)),
    ]

    // MARK: - Private Properties
    /// The scroll view that can show the find bar. There is none if the view is only a part of the content, because then the
    /// app has to search all messages of its chat.
    private var findBarContainer: NSScrollView? {
        guard let scrollView = enclosingScrollView, scrollView.documentView === self else { return nil }
        return scrollView
    }

    // MARK: - Methods
    /// Lets the commands go on to the app if the view does not handle them.
    override public nonisolated func responds(to selector: Selector?) -> Bool {
        guard let selector, Self.findCommands.contains(selector) else { return super.responds(to: selector) }
        // AppKit only looks for the target of a menu command on the main thread.
        return MainActor.assumeIsolated { findBarContainer != nil }
    }

    override public func performTextFinderAction(_ sender: Any?) {
        let tag = (sender as? NSMenuItem)?.tag ?? (sender as? NSControl)?.tag
        guard let finder = finder(), let action = tag.flatMap(NSTextFinder.Action.init) else { return }
        finder.performAction(action)
    }

    /// The method of `NSTextView`, which many Find menus still use.
    @objc
    func performFindPanelAction(_ sender: Any?) {
        performTextFinderAction(sender)
    }

    func canPerformFindCommand(_ item: NSMenuItem) -> Bool {
        guard let finder = finder(), let action = NSTextFinder.Action(rawValue: item.tag) else { return false }
        return finder.validateAction(action)
    }

    private func finder() -> NSTextFinder? {
        guard let container = findBarContainer else { return nil }
        let client = findClient ?? FindClient(view: self)
        findClient = client
        client.finder.findBarContainer = container
        return client.finder
    }
}

/// Gives the find bar access to the text without making it a part of the public API.
@MainActor
final class FindClient: NSObject, @MainActor NSTextFinderClient {
    // MARK: - Public Properties
    let finder = NSTextFinder()

    var string: String { view?.document.text ?? "" }
    var isSelectable: Bool { view?.isSelectable ?? false }
    var isEditable: Bool { false }
    var allowsMultipleSelection: Bool { false }

    var firstSelectedRange: NSRange { view?.selectedRange ?? NSRange(location: 0, length: 0) }

    var selectedRanges: [NSValue] {
        get { [NSValue(range: firstSelectedRange)] }
        set { view?.select(newValue.first.map { TextSelection($0.rangeValue) }, byUser: true) }
    }

    var visibleCharacterRanges: [NSValue] {
        guard let view else { return [] }
        let layout = view.controller.layout
        let ranges = layout.units[layout.unitIndices(in: view.shownArea)].map(\.segment.textRange)
        return ranges.isEmpty ? [] : [NSValue(range: ranges.reduce(ranges[0], NSUnionRange))]
    }

    // MARK: - Private Properties
    private weak var view: MarkdownTextView?

    // MARK: - Initializers
    init(view: MarkdownTextView) {
        self.view = view
        super.init()
        finder.client = self
        finder.isIncrementalSearchingEnabled = true
    }

    // MARK: - Methods
    func scrollRangeToVisible(_ range: NSRange) {
        view?.scrollRangeToVisible(range)
    }

    func contentView(at _: Int, effectiveCharacterRange range: NSRangePointer) -> NSView {
        range.pointee = NSRange(location: 0, length: view?.navigator.length ?? 0)
        return view ?? NSView()
    }

    func rects(forCharacterRange range: NSRange) -> [NSValue]? {
        view?.controller.layout.textRects(for: range).map { NSValue(rect: $0) }
    }

    /// Draws the text of the yellow find indicator.
    func drawCharacters(in range: NSRange, forContentView _: NSView) {
        guard let view, let context = NSGraphicsContext.current?.cgContext else { return }
        let rects = view.controller.layout.textRects(for: range)
        guard !rects.isEmpty else { return }
        context.saveGState()
        context.clip(to: rects)
        // The indicator is always yellow, so the text on it has to be dark.
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            view.controller.layout.draw(
                in: context,
                dirtyRect: rects.reduce(.null) { $0.union($1) },
                environment: view.drawingEnvironment,
            )
        }
        context.restoreGState()
    }
}
#endif
