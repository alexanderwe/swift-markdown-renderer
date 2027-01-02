#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore

/// What the mouse does while its button is pressed.
enum MouseAction {
    case none
    /// Opens a link if the button is released on it, or selects text if the mouse moves before.
    case press(UnitLink, at: CGPoint)
    /// Tells the app about a click on the image at an offset, or selects text like ``press(_:at:)``. The event is the first one,
    /// because the views around the text receive it if nobody else wants the click.
    case pressImage(Int, NSEvent)
    /// Drags the selected text to another place, or removes the selection if the mouse does not move.
    case drag(NSEvent)
    /// Extends the selection. The event is the last one, to continue while the mouse rests outside of the visible area.
    case select(NSEvent)
}

/// Selecting text with the mouse and the keyboard.
extension MarkdownTextView {
    // MARK: - Public Properties
    var navigator: TextNavigator {
        TextNavigator(document: controller.document, layout: controller.layout, customBlocks: controller.customBlocks)
    }

    override public var acceptsFirstResponder: Bool {
        isSelectable || (NSApp.isFullKeyboardAccessEnabled && !links.isEmpty)
    }

    override public var canBecomeKeyView: Bool {
        // Otherwise the Tab key would stop at every message on the way to the text field.
        super.canBecomeKeyView && NSApp.isFullKeyboardAccessEnabled
    }

    override public var mouseDownCanMoveWindow: Bool { !isSelectable }

    // MARK: - Private Properties
    /// All views that have a selection.
    private static let selectedViews = NSHashTable<MarkdownTextView>.weakObjects()

    // MARK: - Methods
    func select(_ selection: TextSelection?, byUser: Bool) {
        userSelection = byUser ? selection : nil
        controller.selectedRange = selection?.range
        // The user can also start a selection with a click, which does not select anything yet.
        if byUser || selectedRange != nil {
            clearSelectionInOtherViews()
        }
        updateSelectionHighlight()
        reportSelectionChange()
    }

    /// Calls the delegate if the selection has changed since the last call.
    func reportSelectionChange() {
        guard selectedRange != reportedSelection else { return }
        reportedSelection = selectedRange
        if selectedRange == nil {
            Self.selectedViews.remove(self)
        } else {
            Self.selectedViews.add(self)
        }
        NSAccessibility.post(element: self, notification: .selectedTextChanged)
        delegate?.markdownTextViewDidChangeSelection(self)
    }

    /// In a chat, every message is a view of its own, but the user expects a single selection.
    private func clearSelectionInOtherViews() {
        guard let window else { return }
        for view in Self.selectedViews.allObjects where view !== self && view.window === window {
            view.select(nil, byUser: false)
        }
    }

    func isSelectableDidChange() {
        window?.invalidateCursorRects(for: self)
        guard !isSelectable else { return }
        stopAutoscroll()
        mouseAction = .none
        // The user could not remove it anymore. A selection by the app stays.
        if userSelection != nil {
            select(nil, byUser: false)
        }
        if window?.firstResponder === self {
            window?.makeFirstResponder(nil)
        }
    }

    // MARK: Highlight
    @objc
    func updateSelectionHighlight() {
        let area = shownArea.union(overdrawArea).insetBy(dx: 0, dy: -shownArea.height)
        let rects = selectedRange.map { range in
            controller.layout.selectionRects(for: controller.layout.visiblePart(of: range, in: area))
        }
        let isActive = window?.isKeyWindow == true && window?.firstResponder === self
        layers.showSelection(
            rects ?? [],
            color: isActive ? .selectedTextBackgroundColor : .unemphasizedSelectedTextBackgroundColor,
            environment: layerEnvironment,
        )
        controller.customBlocks.showSelection(selectedRange)
    }

    // MARK: Focus
    override public func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        focusLinkAfterTabKey()
        // The window changes its first responder after this method returns.
        DispatchQueue.main.async { [weak self] in self?.updateSelectionHighlight() }
        return true
    }

    override public func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        focus(nil)
        DispatchQueue.main.async { [weak self] in self?.updateSelectionHighlight() }
        return true
    }

    // MARK: Mouse
    override public func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        focus(nil)
        guard !event.modifierFlags.contains(.control) else {
            // Another way to open the context menu.
            mouseAction = .none
            return super.mouseDown(with: event)
        }
        if event.clickCount == 1, !event.modifierFlags.contains(.shift), let link = controller.layout.link(at: point) {
            mouseAction = .press(link, at: point)
            return
        }
        if event.clickCount == 1, !event.modifierFlags.contains(.shift), let image = controller.layout.image(at: point),
           hasPrimaryAction(forImageAt: image.offset)
        {
            mouseAction = .pressImage(image.offset, event)
            return
        }
        guard isSelectable else {
            mouseAction = .none
            return super.mouseDown(with: event)
        }
        if event.modifierFlags.contains(.shift), var selection = userSelection ?? selectedRange.map({ TextSelection($0) }) {
            selection.extend(byClickingAt: point, navigator: navigator)
            mouseAction = .select(event)
            select(selection, byUser: true)
        } else if event.clickCount == 1, let selectedRange, navigator.contains(point, in: selectedRange) {
            mouseAction = .drag(event)
            clearSelectionInOtherViews()
        } else {
            startSelecting(at: point, event: event)
        }
    }

    private func startSelecting(at point: CGPoint, event: NSEvent) {
        mouseAction = .select(event)
        let granularity: TextSelection.Granularity =
            switch event.clickCount {
            case ...1: .character
            case 2: .word
            default: .paragraph
            }
        select(TextSelection(at: point, granularity: granularity, navigator: navigator), byUser: true)
    }

    override public func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        switch mouseAction {
        case .none:
            super.mouseDragged(with: event)
        case let .press(_, start):
            // A click is rarely perfectly still.
            guard isSelectable, hypot(point.x - start.x, point.y - start.y) > 3 else { return }
            startSelecting(at: start, event: event)
            extendSelection(with: event)
        case let .pressImage(_, mouseDown):
            let start = convert(mouseDown.locationInWindow, from: nil)
            guard hypot(point.x - start.x, point.y - start.y) > 3 else { return }
            if isSelectable {
                startSelecting(at: start, event: event)
                extendSelection(with: event)
            } else {
                mouseAction = .none
                super.mouseDown(with: mouseDown)
                super.mouseDragged(with: event)
            }
        case let .drag(start):
            // Like in other text views, moving the mouse immediately selects something else.
            if event.timestamp - start.timestamp > 0.15 {
                mouseAction = .none
                dragSelectedText(with: start)
            } else {
                startSelecting(at: convert(start.locationInWindow, from: nil), event: start)
                extendSelection(with: event)
            }
        case .select:
            extendSelection(with: event)
        }
    }

    override public func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let action = mouseAction
        mouseAction = .none
        stopAutoscroll()
        switch action {
        case .none:
            super.mouseUp(with: event)
        case let .press(link, _):
            if controller.layout.link(at: point) == link {
                activate(link, at: point)
            }
        case let .pressImage(offset, mouseDown):
            guard controller.layout.image(at: point)?.offset != offset || !activateImage(at: offset) else { break }
            // Nothing has happened, so the click does the same as elsewhere in the text.
            if isSelectable {
                let start = convert(mouseDown.locationInWindow, from: nil)
                select(TextSelection(at: start, granularity: .character, navigator: navigator), byUser: true)
            } else {
                passOn(mouseDown, mouseUp: event)
            }
        case .drag:
            select(TextSelection(at: point, granularity: .character, navigator: navigator), byUser: true)
        case .select:
            break
        }
    }

    /// Gives a click that was held back to the views around the text, such as a table that selects the row.
    private func passOn(_ mouseDown: NSEvent, mouseUp: NSEvent) {
        // Some views wait for the button to be released while they handle the first event, so the second one has to be there.
        window?.postEvent(mouseUp, atStart: true)
        super.mouseDown(with: mouseDown)
        // Others return at once and receive it afterwards.
        let remaining = window?.nextEvent(matching: .leftMouseUp, until: nil, inMode: .eventTracking, dequeue: true)
        if let remaining { super.mouseUp(with: remaining) }
    }

    private func extendSelection(with event: NSEvent) {
        mouseAction = .select(event)
        // Does nothing as long as the mouse is in the visible area.
        let isScrollingVertically = autoscroll(with: event)
        let isScrolling = autoscrollContent(with: event) || isScrollingVertically
        var selection = userSelection
        let point = controller.layout.visiblePoint(closestTo: convert(event.locationInWindow, from: nil))
        selection?.extend(to: point, navigator: navigator)
        select(selection, byUser: true)
        if isScrolling {
            startAutoscroll()
        } else {
            stopAutoscroll()
        }
    }

    // MARK: Autoscrolling
    /// Scrolls the wide content next to the mouse if the mouse has left it on the left or on the right.
    private func autoscrollContent(with event: NSEvent) -> Bool {
        let point = convert(event.locationInWindow, from: nil)
        guard let index = controller.layout.unitIndex(closestTo: point.y),
              let content = controller.layout.wideContent(ofUnitAt: index) else { return false }
        let offset = content.offset(selectingAt: point.x, margin: 0)
        controller.scroll(content.id, to: offset)
        return offset != content.offset
    }

    /// Repeats the last event, because there are no new ones while the mouse rests outside of the visible area.
    private func startAutoscroll() {
        guard autoscrollTimer == nil else { return }
        let timer = Timer(
            timeInterval: 1 / 60,
            target: self,
            selector: #selector(continueAutoscroll),
            userInfo: nil,
            repeats: true,
        )
        RunLoop.main.add(timer, forMode: .common)
        autoscrollTimer = timer
    }

    @objc
    private func continueAutoscroll() {
        guard case let .select(event) = mouseAction else { return stopAutoscroll() }
        extendSelection(with: event)
    }

    func stopAutoscroll() {
        autoscrollTimer?.invalidate()
        autoscrollTimer = nil
    }

    // MARK: Keyboard
    override public func keyDown(with event: NSEvent) {
        if openFocusedLink(with: event) { return }
        isPerformingKeyCommand = false
        interpretKeyEvents([event])
        if !isPerformingKeyCommand {
            // Other keys are for the views around it, for example to scroll.
            super.keyDown(with: event)
        }
    }

    override public func doCommand(by selector: Selector) {
        isPerformingKeyCommand = perform(command: selector)
    }

    /// Ignores typed text, because the document cannot be edited.
    override public func insertText(_: Any) {}

    /// Returns `false` for commands the view does not know or that would have no effect.
    private func perform(command: Selector) -> Bool {
        switch command {
        case #selector(insertTab): return moveFocus(.selectingNext)
        case #selector(insertBacktab): return moveFocus(.selectingPrevious)
        case #selector(cancelOperation):
            guard isSelectable, selectedRange != nil else { return false }
            select(nil, byUser: true)
            return true
        default:
            guard isSelectable, let movement = TextNavigator.Movement.commands[command] else { return false }
            return extendSelection(by: movement)
        }
    }

    private func extendSelection(by movement: TextNavigator.Movement) -> Bool {
        guard var selection = userSelection ?? selectedRange.map({ TextSelection($0) }) else { return false }
        selection.extend(by: movement, pageHeight: shownArea.height, navigator: navigator)
        select(selection, byUser: true)
        if let head = selection.head {
            let previous = navigator.caretRect(for: head).minX
            controller.scrollContent(toShow: NSRange(location: head.offset, length: 0))
            // The next line has to be entered at the same character and not at the same position on the screen.
            userSelection?.contentDidScroll(by: previous - navigator.caretRect(for: head).minX)
            scrollToVisible(navigator.caretRect(for: head).insetBy(dx: -10, dy: -4))
        }
        return true
    }

    override public func selectAll(_: Any?) {
        guard isSelectable else { return }
        select(TextSelection(NSRange(location: 0, length: navigator.length)), byUser: true)
    }
}
#endif
