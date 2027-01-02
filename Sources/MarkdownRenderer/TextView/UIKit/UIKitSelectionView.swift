#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import MarkdownRendererCore
import UIKit
import UniformTypeIdentifiers

/// Lets the system select text with its handles, its loupe and its menu.
///
/// This is a view of its own because `UITextInput` would add dozens of members to the public API of the text view.
final class UIKitSelectionView: UIView, UITextInput {
    // MARK: - Public Properties
    weak var inputDelegate: (any UITextInputDelegate)?
    private(set) lazy var tokenizer: any UITextInputTokenizer = UITextInputStringTokenizer(textInput: self)
    var markedTextStyle: [NSAttributedString.Key: Any]?

    override var canBecomeFirstResponder: Bool { true }

    /// The text cannot be changed, so there is no keyboard.
    override var inputView: UIView? { noKeyboard }

    /// Turns the Writing Tools off together with their command, which has no public action on visionOS.
    var writingToolsBehavior: UIWritingToolsBehavior {
        get { textView?.removedMenuCommands.contains(.writingTools) == true ? .none : .default }
        set {}
    }

    /// The arrow keys that change the selection by a character or a line. The system handles those with more modifiers.
    override var keyCommands: [UIKeyCommand]? {
        [UIKeyCommand.inputLeftArrow, UIKeyCommand.inputRightArrow, UIKeyCommand.inputUpArrow, UIKeyCommand.inputDownArrow].map {
            let command = UIKeyCommand(input: $0, modifierFlags: .shift, action: #selector(extendSelection))
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    var hasText: Bool { length > 0 }

    var selectedTextRange: UITextRange? {
        get {
            let caret = insertionPoint.map { NSRange(location: min($0, length), length: 0) }
            return (controller.selectedRange ?? caret).map(UIKitTextRange.init)
        }
        set {
            let previous = controller.selectedRange
            let range = newValue.map(nsRange)
            insertionPoint = range?.length == 0 ? range?.location : nil
            controller.selectedRange = range
            if range != previous { showMovedEnd(since: previous) }
            textView?.selectionDidChange()
        }
    }

    var markedTextRange: UITextRange? { nil }

    var beginningOfDocument: UITextPosition { UIKitTextPosition(0) }
    var endOfDocument: UITextPosition { UIKitTextPosition(length) }

    // MARK: - Private Properties
    private weak var textView: MarkdownTextView?
    private let controller: DocumentController
    /// Shows the text, which belongs between the highlight and the handles of the system.
    private let contents: CALayer
    /// Where a pointer was pressed. Dragging it selects the text from there on, although nothing is selected yet.
    private var insertionPoint: Int?
    /// The end of the selection that stays in place when the other one is moved with the arrow keys.
    private var anchor: Int?
    private let displayLink = UIKitDisplayLink()
    private lazy var outsideRecognizer = UIKitPassiveTapRecognizer(target: self, action: #selector(handleTapInWindow))
    private let noKeyboard = UIView()

    private var displayInteraction: UITextSelectionDisplayInteraction? {
        interactions.lazy.compactMap { $0 as? UITextSelectionDisplayInteraction }.first
    }

    /// The visible part of the selection.
    private var selectedArea: CGRect {
        let range = controller.selectedRange ?? NSRange(location: 0, length: 0)
        let area = controller.layout.selectionRects(for: range, near: controller.visibleArea).reduce(CGRect.null) { $0.union($1) }
        let visible = area.intersection(textView?.scrollObserver.visibleArea(of: self) ?? bounds)
        return visible.isNull ? bounds : visible
    }

    /// The gesture that moves a handle or the loupe at the moment.
    private var dragGesture: UIGestureRecognizer? {
        gestureRecognizers?.first { $0.state == .began || $0.state == .changed }
    }

    private var length: Int { controller.document.segments.last.map { NSMaxRange($0.textRange) } ?? 0 }
    private var fullRange: NSRange { NSRange(location: 0, length: length) }

    // MARK: - Initializers
    init(textView: MarkdownTextView) {
        self.textView = textView
        self.controller = textView.controller
        self.contents = textView.renderer.contents
        super.init(frame: textView.bounds)
        layer.addSublayer(contents)
        isOpaque = false
        // The elements of the text view describe the text.
        accessibilityElementsHidden = true
        let interaction = UITextInteraction(for: .nonEditable)
        interaction.textInput = self
        addInteraction(interaction)
        displayLink.onFrame = { [weak self] in self?.scrollAtEdge() }
        // The interaction for text that cannot be edited only knows two taps.
        let recognizer = UIKitPassiveTapRecognizer(target: self, action: #selector(selectParagraph))
        recognizer.numberOfTapsRequired = 3
        addGestureRecognizer(recognizer)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods
    /// Includes tables that are wider than the view.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) || controller.layout.isOverflowing(at: point)
    }

    // MARK: Showing the selection
    /// Shows a selection that was not made by the user. Needs a running event loop to have an effect.
    func present() {
        guard isFirstResponder || becomeFirstResponder() else { return }
        inputDelegate?.selectionWillChange(self)
        inputDelegate?.selectionDidChange(self)
        // Without this, the system only shows the selection after a touch.
        displayInteraction?.isActivated = true
        update()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // The system adds the highlight in front of the text when it is needed for the first time.
        guard let highlight = displayInteraction?.highlightView, highlight.superview === self else { return }
        let sublayers = layer.sublayers ?? []
        if let text = sublayers.firstIndex(of: contents), let below = sublayers.firstIndex(of: highlight.layer), text < below {
            layer.insertSublayer(contents, above: highlight.layer)
        }
    }

    /// Whether a finger at this point moves a handle. The area is as large as that of other small controls.
    func isOnHandle(_ point: CGPoint) -> Bool {
        guard isFirstResponder, controller.selectedRange != nil, let displayInteraction else { return false }
        return displayInteraction.handleViews.contains { handle in
            let frame = handle.convert(handle.bounds, to: self)
            let (width, height) = (max(0, 44 - frame.width), max(0, 44 - frame.height))
            return !handle.isHidden && frame.insetBy(dx: -width / 2, dy: -height / 2).contains(point)
        }
    }

    /// Moves the highlight and the handles to the current position of the text.
    func update() {
        displayInteraction?.setNeedsSelectionUpdate()
    }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        window?.addGestureRecognizer(outsideRecognizer)
        textView?.updateHighlights()
        return true
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        outsideRecognizer.view?.removeGestureRecognizer(outsideRecognizer)
        displayInteraction?.isActivated = false
        textView?.didEndSelecting()
        return true
    }

    /// Hides the handles and the menu after the selection was removed.
    func deselect() {
        insertionPoint = nil
        if isFirstResponder { _ = resignFirstResponder() }
        // Without knowing that nothing is selected, the interaction would not start another selection.
        inputDelegate?.selectionWillChange(self)
        inputDelegate?.selectionDidChange(self)
    }

    /// Removes the selection after a tap somewhere else.
    @objc
    private func handleTapInWindow(_ recognizer: UITapGestureRecognizer) {
        guard !point(inside: recognizer.location(in: self), with: nil), let range = controller.selectedRange else { return }
        // A button that was tapped can use the selection or change it, so its action comes first.
        DispatchQueue.main.async { [self] in
            if controller.selectedRange == range { textView?.selectedRange = nil }
        }
    }

    // MARK: Actions
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        switch action {
        case #selector(copy(_:)): controller.selectedRange != nil
        case #selector(selectAll(_:)): hasText && controller.selectedRange != fullRange
        case #selector(cut(_:)), #selector(paste(_:)), #selector(delete(_:)): false
        default: super.canPerformAction(action, withSender: sender)
        }
    }

    override func copy(_: Any?) {
        guard let range = controller.selectedRange else { return }
        // Other apps choose the type they can handle.
        textView?.pasteboard.setItems([[
            UTType.utf8PlainText.identifier: controller.document.plainText(in: range),
            UTType.html.identifier: Data(controller.document.html(in: range).utf8),
        ]])
    }

    override func selectAll(_: Any?) {
        select(fullRange)
        showMenu()
    }

    @objc
    private func selectParagraph(_ recognizer: UITapGestureRecognizer) {
        let text = controller.document.text as NSString
        let offset = controller.layout.textOffset(closestTo: recognizer.location(in: self))
        // Without the line break at the end.
        var (start, end) = (0, 0)
        text.getParagraphStart(&start, end: nil, contentsEnd: &end, for: NSRange(location: offset, length: 0))
        let range = controller.layout.tableCell(at: offset)?.range ?? NSRange(location: start, length: end - start)
        guard range.length > 0, isFirstResponder || becomeFirstResponder() else { return }
        select(range)
        showMenu()
    }

    private func select(_ range: NSRange) {
        inputDelegate?.selectionWillChange(self)
        selectedTextRange = UIKitTextRange(range)
        inputDelegate?.selectionDidChange(self)
        displayInteraction?.isActivated = true
    }

    /// Shows the actions for the selection above or below it, like the system does after a double tap.
    private func showMenu() {
        // The previous menu is still being dismissed.
        DispatchQueue.main.async { [self] in
            let area = selectedArea
            let point = CGPoint(x: area.midX, y: area.minY)
            // It only exists as long as its menu. It would also react to a secondary click with a pointer, and often before the
            // interaction for text, which selects the word that was clicked.
            let menu = UIEditMenuInteraction(delegate: self)
            addInteraction(menu)
            menu.presentEditMenu(with: UIEditMenuConfiguration(identifier: nil, sourcePoint: point))
        }
    }

    /// The menu for all ways to open it: touches, a pointer and the third tap, which selects a paragraph.
    func editMenu(for textRange: UITextRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
        let range = nsRange(textRange)
        // Without a selection, there is nothing that an app could offer commands for.
        guard let textView, range.length > 0 else { return nil }
        let linkActions = textView.controller.layout.link(containing: range).map { textView.linkActions(for: $0) } ?? []
        let removedCommands = textView.removedMenuCommands
        let actions = linkActions + suggestedActions.removing(removedCommands)
        let menu = textView.delegate?.markdownTextView(textView, editMenuForTextIn: range, suggestedActions: actions)
        return menu ?? (linkActions.isEmpty && removedCommands.isEmpty ? nil : UIMenu(children: actions))
    }

    // MARK: Keyboard
    @objc
    private func extendSelection(_ command: UIKeyCommand) {
        guard let range = controller.selectedRange else { return }
        let direction: UITextLayoutDirection =
            switch command.input {
            case UIKeyCommand.inputLeftArrow: .left
            case UIKeyCommand.inputRightArrow: .right
            case UIKeyCommand.inputUpArrow: .up
            default: .down
            }
        let isEndFixed = anchor == NSMaxRange(range)
        let fixed = UIKitTextPosition(isEndFixed ? NSMaxRange(range) : range.location)
        let moving = UIKitTextPosition(isEndFixed ? range.location : NSMaxRange(range))
        guard let moved = position(from: moving, in: direction, offset: 1),
              let result = textRange(from: fixed, to: moved), !result.isEmpty
        else { return }
        anchor = fixed.offset
        select(nsRange(result))
    }

    // MARK: Scrolling
    /// Scrolls while the finger is at the edge of the visible area, which the system only does in its own text views.
    private func scrollAtEdge() {
        guard let dragGesture, let range = controller.selectedRange else { return displayLink.stop() }
        let previous = textOffset(closestTo: dragGesture.location(in: self))
        let isMoved = scrollVertically(for: dragGesture)
        guard scrollHorizontally(for: dragGesture) || isMoved else { return }

        // The system only looks for the new position of the handle when the finger moves.
        let isStartMoving = abs(previous - range.location) < abs(previous - NSMaxRange(range))
        let fixed = isStartMoving ? NSMaxRange(range) : range.location
        let position = textOffset(closestTo: dragGesture.location(in: self))
        if position != fixed {
            select(NSRange(location: min(position, fixed), length: abs(position - fixed)))
        }
    }

    /// Scrolls wide content if the finger is close to one of its edges.
    private func scrollHorizontally(for dragGesture: UIGestureRecognizer) -> Bool {
        let point = dragGesture.location(in: self)
        guard let index = controller.layout.unitIndex(closestTo: point.y),
              let content = controller.layout.wideContent(ofUnitAt: index) else { return false }
        let offset = content.offset(selectingAt: point.x, margin: 30)
        controller.scroll(content.id, to: offset)
        return offset != content.offset
    }

    private func scrollVertically(for dragGesture: UIGestureRecognizer) -> Bool {
        guard let scrollView = textView?.scrollObserver.verticalScrollView else { return false }
        let visible = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
        let finger = dragGesture.location(in: scrollView).y
        let margin: CGFloat = 50
        let distance = max(0, finger - visible.maxY + margin) - max(0, visible.minY + margin - finger)
        let maximum = max(visible.minY, scrollView.contentSize.height - visible.height)
        let offset = min(max(min(0, visible.minY), visible.minY + distance / 4), maximum) - visible.minY
        guard offset != 0 else { return false }
        scrollView.contentOffset.y += offset
        return true
    }

    /// Scrolls wide content if the keyboard has moved one end of the selection out of sight.
    private func showMovedEnd(since previous: NSRange?) {
        guard dragGesture == nil, let previous, let range = controller.selectedRange else { return }
        if range.location == previous.location {
            controller.scrollContent(toShow: NSRange(location: NSMaxRange(range), length: 0))
        } else if NSMaxRange(range) == NSMaxRange(previous) {
            controller.scrollContent(toShow: NSRange(location: range.location, length: 0))
        }
    }

    // MARK: Text
    func text(in range: UITextRange) -> String? {
        let range = NSIntersectionRange(nsRange(range), fullRange)
        return (controller.document.text as NSString).substring(with: range)
    }

    // The text cannot be edited.
    func insertText(_: String) {}
    func deleteBackward() {}
    func replace(_: UITextRange, withText _: String) {}
    func setMarkedText(_: String?, selectedRange _: NSRange) {}
    func unmarkText() {}

    // MARK: Positions
    private func offset(_ position: UITextPosition) -> Int {
        (position as? UIKitTextPosition)?.offset ?? 0
    }

    private func nsRange(_ range: UITextRange) -> NSRange {
        (range as? UIKitTextRange)?.range ?? NSRange(location: 0, length: 0)
    }

    func textRange(from start: UITextPosition, to end: UITextPosition) -> UITextRange? {
        let (start, end) = (offset(start), offset(end))
        return UIKitTextRange(NSRange(location: min(start, end), length: abs(end - start)))
    }

    func position(from position: UITextPosition, offset distance: Int) -> UITextPosition? {
        let result = offset(position) + distance
        return (0 ... length).contains(result) ? UIKitTextPosition(result) : nil
    }

    func position(from position: UITextPosition, in direction: UITextLayoutDirection, offset distance: Int) -> UITextPosition? {
        let start = offset(position)
        switch direction {
        case .up, .down:
            let end = (0 ..< distance).reduce(start) { offset, _ in
                controller.layout.textOffset(inLineNextTo: offset, isBelow: direction == .down)
            }
            return UIKitTextPosition(end)
        default:
            let isForward = (direction == .right) != controller.layout.isRightToLeft(at: start)
            let text = controller.document.text as NSString
            // An emoji consists of several code units.
            let end = (0 ..< distance).reduce(start) { offset, _ in
                if isForward {
                    offset < length ? NSMaxRange(text.rangeOfComposedCharacterSequence(at: offset)) : length
                } else {
                    offset > 0 ? text.rangeOfComposedCharacterSequence(at: offset - 1).location : 0
                }
            }
            return UIKitTextPosition(end)
        }
    }

    func compare(_ position: UITextPosition, to other: UITextPosition) -> ComparisonResult {
        let (first, second) = (offset(position), offset(other))
        return first < second ? .orderedAscending : first > second ? .orderedDescending : .orderedSame
    }

    func offset(from: UITextPosition, to end: UITextPosition) -> Int {
        offset(end) - offset(from)
    }

    func position(within range: UITextRange, farthestIn direction: UITextLayoutDirection) -> UITextPosition? {
        isForward(direction, at: range.start) ? range.end : range.start
    }

    func characterRange(byExtending position: UITextPosition, in direction: UITextLayoutDirection) -> UITextRange? {
        textRange(from: position, to: isForward(direction, at: position) ? endOfDocument : beginningOfDocument)
    }

    private func isForward(_ direction: UITextLayoutDirection, at position: UITextPosition) -> Bool {
        switch direction {
        case .up: false
        case .down: true
        default: (direction == .right) != controller.layout.isRightToLeft(at: offset(position))
        }
    }

    func baseWritingDirection(for position: UITextPosition, in _: UITextStorageDirection) -> NSWritingDirection {
        controller.layout.isRightToLeft(at: offset(position)) ? .rightToLeft : .leftToRight
    }

    func setBaseWritingDirection(_: NSWritingDirection, for _: UITextRange) {}

    // MARK: Geometry
    func firstRect(for range: UITextRange) -> CGRect {
        controller.layout.selectionRects(for: nsRange(range), near: controller.visibleArea).first ?? .zero
    }

    func caretRect(for position: UITextPosition) -> CGRect {
        controller.layout.caretRect(at: offset(position))
    }

    func selectionRects(for range: UITextRange) -> [UITextSelectionRect] {
        let range = nsRange(range)
        let layout = controller.layout
        let isRightToLeft = layout.isRightToLeft(at: range.location)
        var frames = layout.selectionRects(for: range, near: controller.visibleArea)
        // The system always shows two handles. If the edge of wide content cuts off an end, its handle has to be somewhere
        // outside of the screen.
        let outside = CGRect(x: -10000, y: frames.first?.minY ?? 0, width: 0, height: 20)
        let (isStartVisible, isEndVisible) = layout.visibleEnds(of: range)
        if !isStartVisible { frames.insert(outside, at: 0) }
        if !isEndVisible { frames.append(outside) }
        return frames.enumerated().map { index, frame in
            UIKitSelectionRect(frame, isRightToLeft: isRightToLeft, isFirst: index == 0, isLast: index == frames.count - 1)
        }
    }

    func closestPosition(to point: CGPoint) -> UITextPosition? {
        if dragGesture != nil { displayLink.start(for: self) }
        return UIKitTextPosition(textOffset(closestTo: point))
    }

    private func textOffset(closestTo point: CGPoint) -> Int {
        controller.layout.textOffset(closestTo: controller.layout.visiblePoint(closestTo: point))
    }

    func closestPosition(to point: CGPoint, within range: UITextRange) -> UITextPosition? {
        let range = nsRange(range)
        let offset = textOffset(closestTo: point)
        return UIKitTextPosition(min(max(offset, range.location), NSMaxRange(range)))
    }

    func characterRange(at point: CGPoint) -> UITextRange? {
        guard hasText else { return nil }
        let text = controller.document.text as NSString
        var offset = min(controller.layout.textOffset(closestTo: point), text.length - 1)
        // The closest position can be the one behind the character.
        if offset > 0,
           !controller.layout.selectionRects(for: NSRange(location: offset, length: 1)).contains(where: { $0.contains(point) })
        {
            let previous = text.rangeOfComposedCharacterSequence(at: offset - 1)
            if controller.layout.selectionRects(for: previous).contains(where: { $0.contains(point) }) {
                offset = previous.location
            }
        }
        return UIKitTextRange(text.rangeOfComposedCharacterSequence(at: offset))
    }
}

extension UIKitSelectionView: UIEditMenuInteractionDelegate {
    func editMenuInteraction(_: UIEditMenuInteraction, targetRectFor _: UIEditMenuConfiguration) -> CGRect {
        selectedArea
    }

    func editMenuInteraction(
        _: UIEditMenuInteraction,
        menuFor _: UIEditMenuConfiguration,
        suggestedActions: [UIMenuElement],
    ) -> UIMenu? {
        controller.selectedRange.flatMap { editMenu(for: UIKitTextRange($0), suggestedActions: suggestedActions) }
    }

    func editMenuInteraction(
        _ interaction: UIEditMenuInteraction,
        willDismissMenuFor _: UIEditMenuConfiguration,
        animator: any UIEditMenuInteractionAnimating,
    ) {
        animator.addCompletion { [weak self] in self?.removeInteraction(interaction) }
    }
}
#endif
