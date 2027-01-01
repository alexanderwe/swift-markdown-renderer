#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI

/// Connects a ``MarkdownTextView`` with the environment and the bindings of SwiftUI.
@MainActor
final class TextViewCoordinator {
    // MARK: - Public Properties
    /// Whether links can open at all. Which of them may do so is only known when somebody clicks on one.
    var canOpenLinks: Bool { openURL != nil && linkPermission != nil }

    // MARK: - Private Properties
    private var openURL: OpenURLAction?
    private var linkPermission: MarkdownLinkPermission?
    private weak var contentObserver: (any MarkdownContentObserver)?
    private var editMenu: MarkdownEditMenu?
    private var locale = Locale.current

    private var selection: Binding<NSRange?>?
    /// The value of the binding that was applied to the view, which can only select the part that exists.
    private var appliedSelection: NSRange?
    private var scrollTarget: Binding<NSRange?>?
    /// The value of the binding that the view was asked to show, but does not yet.
    private var requestedRange: NSRange?
    /// The last value of the binding. The view can get to it later, for example when its text has arrived.
    private var targetRange: NSRange?
    /// Whether the app has set it within `withAnimation(_:_:)`.
    private var isTargetAnimated = false
    /// Bindings must not be changed while SwiftUI updates its views.
    private var isUpdating = false

    // MARK: - Methods
    func connect(to view: MarkdownTextView) {
        view.delegate = self
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        view.appMenuItems = { [weak self, weak view] range in
            guard let self, let view else { return [] }
            return menuItems(for: range, in: view).map { $0.menuItem(in: self.locale) }
        }
        #endif
        view.controller.didFinishLayoutChange = { [weak self, weak view] in
            guard let self, let view else { return }
            layoutDidChange(in: view)
        }
    }

    func disconnect(from view: MarkdownTextView) {
        view.delegate = nil
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        view.appMenuItems = { _ in [] }
        #endif
        view.controller.didFinishLayoutChange = nil
    }

    /// - Parameters:
    ///   - isAnimated: Whether new text appears with the animation of the view.
    ///   - transaction: Contains the animation of SwiftUI with which the app has changed something.
    func update(
        _ view: MarkdownTextView,
        document: MarkdownDocument,
        isAnimated: Bool,
        environment: EnvironmentValues,
        transaction: Transaction,
    ) {
        isUpdating = true
        defer { isUpdating = false }

        openURL = environment.isEnabled ? environment.openURL : nil
        linkPermission = environment.markdownLinkPermission
        contentObserver = environment.markdownContentObserver
        editMenu = environment.markdownEditMenu
        locale = environment.locale
        #if !os(tvOS)
        view.removedMenuCommands = environment.markdownRemovedMenuCommands
        #endif
        view.streamingAnimation = environment.markdownStreamingAnimation
        let isSelectable = environment.isEnabled && environment.markdownTextSelectability == .enabled
        if view.isSelectable != isSelectable {
            view.isSelectable = isSelectable
        }

        let style = RenderStyle(environment)
        if view.controller.style != style {
            // Without a font of its own, the view would go back to the standard one when its traits change.
            view.font = style.bodyFont.platformFont
            view.updateStyle { $0 = style }
        }

        view.imageLoader = environment.markdownImageLoader
        view.mathRenderer = environment.markdownMathRenderer.value(standard: StandardMathRenderer.shared)
        view.syntaxHighlighter = environment.markdownSyntaxHighlighter.value(standard: StandardSyntaxHighlighter.shared)

        let previousSelection = view.selectedRange
        let isNewDocument = view.document != document
        if isNewDocument {
            view.setDocument(document, animated: isAnimated)
        }
        view.highlights = environment.markdownHighlights
        updateCustomBlocks(of: view, environment: environment)
        updateSelection(of: view, from: previousSelection, binding: environment.markdownSelection, isNewDocument: isNewDocument)
        updateScrollTarget(
            of: view,
            binding: environment.markdownScrollTarget,
            isAnimated: transaction.animation != nil && !transaction.disablesAnimations,
        )
    }

    // MARK: Scrolling
    private func updateScrollTarget(of view: MarkdownTextView, binding: Binding<NSRange?>?, isAnimated: Bool) {
        scrollTarget = binding
        let range = binding?.wrappedValue
        if range != targetRange {
            targetRange = range
            isTargetAnimated = isAnimated
        }
        if let requestedRange, requestedRange != range {
            self.requestedRange = nil
            view.scrollRequest = nil
        }
        // The text can still be parsed in the background or arrive later. Then there is another update.
        guard let range, requestedRange == nil, view.document.contains(range) else { return }
        requestedRange = range
        view.scrollRequest = ScrollRequest(range: range, isAnimated: isTargetAnimated) { [weak self] in
            guard let self else { return }
            requestedRange = nil
            targetRange = nil
            if scrollTarget?.wrappedValue == range { scrollTarget?.wrappedValue = nil }
        }
        view.setNeedsScrolling()
    }

    // MARK: Custom blocks
    private func updateCustomBlocks(of view: MarkdownTextView, environment: EnvironmentValues) {
        let views = environment.markdownBlockViews
        guard !views.isEmpty || !view.controller.customBlocks.views.isEmpty else { return }
        view.useBlockViews(views, environment: environment)
    }

    // MARK: Selection
    private func updateSelection(
        of view: MarkdownTextView,
        from previous: NSRange?,
        binding: Binding<NSRange?>?,
        isNewDocument: Bool,
    ) {
        selection = binding
        guard let binding else { return }
        let range = binding.wrappedValue
        if isNewDocument, range == previous, view.selectedRange != previous {
            // The selected text does not exist anymore, so the app has to know that less or nothing is selected.
            Task { [weak self, weak view] in
                guard let self, let view, selection?.wrappedValue == range else { return }
                markdownTextViewDidChangeSelection(view)
            }
        } else if range != appliedSelection || isNewDocument {
            // A range can also point to text that has not been received or parsed yet.
            appliedSelection = range
            if view.selectedRange != range {
                view.selectedRange = range
            }
        }
    }

    // MARK: Layout
    private func layoutDidChange(in view: MarkdownTextView) {
        let layout = view.controller.layout
        guard let contentObserver, !layout.units.isEmpty,
              layout.units[layout.unitIndices(in: view.controller.visibleArea)].allSatisfy({ $0.content != nil })
        else { return }
        contentObserver.markdownViewDidShowContent()
    }
}

extension TextViewCoordinator: MarkdownTextViewDelegate {
    func markdownTextView(_: MarkdownTextView, shouldOpen url: URL) -> Bool {
        if let linkPermission {
            // The action opens the link itself if the app has not replaced it, and there is no way to find out whether it has.
            if linkPermission.allows(url) { openURL?(url) }
        } else {
            Hint.links.show()
        }
        return false
    }

    func markdownTextViewDidChangeSelection(_ view: MarkdownTextView) {
        guard !isUpdating, let selection, selection.wrappedValue != view.selectedRange else { return }
        appliedSelection = view.selectedRange
        selection.wrappedValue = view.selectedRange
    }

    // MARK: Menu
    #if canImport(UIKit) && !os(tvOS)
    func markdownTextView(
        _ view: MarkdownTextView,
        editMenuForTextIn range: NSRange,
        suggestedActions: [UIMenuElement],
    ) -> UIMenu? {
        let items = menuItems(for: range, in: view)
        guard !items.isEmpty else { return nil }
        // The commands belong next to Copy. Those that look something up or share it come later.
        let edit = suggestedActions.firstIndex { ($0 as? UIMenu)?.identifier == .standardEdit }
        var actions = suggestedActions
        actions.insert(
            UIMenu(options: .displayInline, children: items.map { $0.element(in: locale) }),
            at: edit.map { $0 + 1 } ?? actions.endIndex,
        )
        return UIMenu(children: actions)
    }
    #endif

    #if !os(tvOS)
    private func menuItems(for range: NSRange, in view: MarkdownTextView) -> [MarkdownMenuContent.Item] {
        editMenu?.content(MarkdownTextSelection(document: view.document, range: range)).items ?? []
    }
    #endif
}

extension MarkdownTextView {
    // MARK: - Private Properties
    /// The length from which a document is considered long. It takes a few milliseconds to lay out such a document.
    private static let longTextLength = 10000

    // MARK: - Methods
    /// Returns the size for a proposal of SwiftUI, in the same way as a `Text`.
    ///
    /// Stacks and windows also ask for the smallest and the largest size to find out how flexible a view is. Long documents
    /// answer that without a layout, and they always fill the available width, so that they are laid out only once.
    func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        guard !document.blocks.isEmpty else { return .zero }
        let isLong = document.textLength > Self.longTextLength
        let bodyFont = controller.style.bodyFont
        // About 75 characters per line. Unlike a single line, this is a useful ideal width for a long document.
        let readableWidth = (bodyFont.pointSize * 40).rounded()
        switch proposal.width {
        case let width? where width <= 0:
            return CGSize(width: 0, height: bodyFont.lineHeight.rounded(.up))
        case .infinity? where isLong:
            return CGSize(width: .infinity, height: bodyFont.lineHeight.rounded(.up))
        case let width?:
            let size = controller.size(fitting: width)
            return CGSize(width: isLong ? width : size.width, height: size.height)
        case nil:
            let size = controller.size(fitting: isLong ? readableWidth : .infinity)
            return CGSize(width: isLong ? readableWidth : size.width, height: size.height)
        }
    }
}
#endif
