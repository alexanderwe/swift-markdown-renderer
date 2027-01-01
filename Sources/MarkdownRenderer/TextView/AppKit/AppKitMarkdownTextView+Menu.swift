#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore

/// Commands for the selected text: the Edit menu, the context menu, services and drag and drop.
extension MarkdownTextView {
    // MARK: - Public Properties
    /// Registers the type of the text for the Services menu when it is read for the first time.
    static let registersServices: Bool = {
        NSApplication.shared.registerServicesMenuSendTypes([.string, .html], returnTypes: [])
        return true
    }()

    // MARK: - Private Properties
    /// The selected text as it is copied, or `nil` if nothing is selected.
    private var selectedText: String? {
        selectedRange.map(controller.document.plainText(in:)).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Apps can find the item by its action, to add their own items next to it.
    private var copyItem: NSMenuItem {
        let item = NSMenuItem(title: .systemText("Copy"), action: #selector(copy(_:)), keyEquivalent: "")
        item.target = self
        return item
    }

    // MARK: - Methods
    /// The selected text as plain and as formatted text. Other apps choose the type they can handle.
    private func pasteboardItem(types: [NSPasteboard.PasteboardType] = [.string, .html]) -> NSPasteboardItem? {
        guard let selectedText, let selectedRange else { return nil }
        let item = NSPasteboardItem()
        if types.contains(.string) { item.setString(selectedText, forType: .string) }
        if types.contains(.html) { item.setString(controller.document.html(in: selectedRange), forType: .html) }
        return item.types.isEmpty ? nil : item
    }

    // MARK: Edit menu
    /// Copies the selected text.
    @objc
    public func copy(_: Any?) {
        _ = writeSelection(to: pasteboard, types: [.string, .html])
    }

    // MARK: Context menu
    override public func menu(for event: NSEvent) -> NSMenu? {
        // An app can provide its own menu.
        guard menu == nil else { return super.menu(for: event) }
        let point = convert(event.locationInWindow, from: nil)
        let menu = NSMenu()
        // AppKit adds them when the menu opens.
        menu.automaticallyInsertsWritingToolsItems = !removedMenuCommands.contains(.writingTools)
        if let link = controller.layout.link(at: point), let url = link.url {
            if canOpenLinks {
                menu.addItem(ActionItem(.systemText("Open Link")) { [weak self] in self?.open(link) })
            }
            menu.addItem(ActionItem(.systemText("Copy Link")) { [pasteboard] in
                pasteboard.clearContents()
                pasteboard.writeObjects([url as NSURL])
                pasteboard.setString(link.destination, forType: .string)
            })
        }
        if isSelectable {
            // Like in other text views, the commands refer to the word under the pointer.
            if !(selectedRange.map { navigator.contains(point, in: $0) } ?? false) {
                select(TextSelection(at: point, granularity: .word, navigator: navigator), byUser: true)
            }
            addSelectionItems(to: menu)
        }
        guard let delegate else { return menu.items.isEmpty ? super.menu(for: event) : menu }
        let result = delegate.markdownTextView(self, menu: menu, for: event, at: navigator.character(at: point))
        return result?.items.isEmpty == true ? super.menu(for: event) : result
    }

    /// Shows the menu for a text, as if somebody had selected it and clicked on it.
    func showMenu(for range: NSRange) {
        // A part of the text that is already selected is what the menu should refer to.
        if selectedRange.map({ NSIntersectionRange($0, range) == $0 }) != true {
            selectForAccessibility(range)
        }
        showContextMenuForSelection(nil)
    }

    private func addSelectionItems(to menu: NSMenu) {
        guard let selectedText, let selectedRange else { return }
        let groups = [
            removedMenuCommands.contains(.lookUp) ? [] : [lookUpItem(for: selectedText)],
            removedMenuCommands.contains(.copy) ? [] : [copyItem],
            appMenuItems(selectedRange),
            removedMenuCommands.contains(.share) ? [] : [NSSharingServicePicker(items: [selectedText]).standardShareMenuItem],
        ]
        for group in groups where !group.isEmpty {
            if !menu.items.isEmpty {
                menu.addItem(.separator())
            }
            group.forEach(menu.addItem)
        }
    }

    private func lookUpItem(for text: String) -> NSMenuItem {
        let title = text.replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespaces)
        let shortTitle = title.count > 30 ? title.prefix(30) + "…" : title
        return ActionItem(String(format: .systemText("Look Up \u{201C}%@\u{201D}"), shortTitle)) { [weak self] in
            self?.showDefinitionOfSelection()
        }
    }

    // MARK: Services
    override public func validRequestor(
        forSendType sendType: NSPasteboard.PasteboardType?,
        returnType: NSPasteboard.PasteboardType?,
    ) -> Any? {
        if sendType == .string || sendType == .html, returnType == nil, selectedRange != nil { return self }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }

    /// The method of `NSServicesMenuRequestor`, which would otherwise be a part of the public API.
    @objc(writeSelectionToPasteboard:types:)
    func writeSelection(to pasteboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        guard let item = pasteboardItem(types: types) else { return false }
        pasteboard.clearContents()
        return pasteboard.writeObjects([item])
    }

    // MARK: Dictionary
    /// Looks up the word under the pointer after a force click or the keyboard shortcut of the system.
    override public func quickLook(with event: NSEvent) {
        guard isSelectable else { return super.quickLook(with: event) }
        let point = convert(event.locationInWindow, from: nil)
        let range =
            if let selectedRange, navigator.contains(point, in: selectedRange) {
                selectedRange
            } else {
                navigator.word(at: navigator.character(at: point))
            }
        showDefinition(for: range)
    }

    private func showDefinitionOfSelection() {
        selectedRange.map(showDefinition)
    }

    private func showDefinition(for range: NSRange) {
        guard let text = attributedText(in: range), let origin = baselineOrigin(of: range) else { return }
        showDefinition(for: text, at: origin)
    }

    /// The part of a range in its first unit, which looks the same as on screen.
    private func attributedText(in range: NSRange) -> NSAttributedString? {
        guard let index = controller.layout.unitIndex(forTextOffset: range.location) else { return nil }
        let unit = controller.layout.units[index]
        let part = NSIntersectionRange(range, unit.segment.textRange)
        guard part.length > 0, let content = unit.content as? TextUnitContent else { return nil }
        let start = part.location - unit.segment.textRange.location
        return content.text.string.attributedSubstring(from: NSRange(location: start, length: part.length))
    }

    private func baselineOrigin(of range: NSRange) -> CGPoint? {
        guard let rect = controller.layout.textRects(for: range).first,
              let font = attributedText(in: range)?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        else { return nil }
        return CGPoint(x: rect.minX, y: rect.maxY + font.descender)
    }

    // MARK: Drag and drop
    func dragSelectedText(with event: NSEvent) {
        guard let item = selectedTextDraggingItem() else { return }
        beginDraggingSession(with: [item], event: event, source: TextDraggingSource.shared)
    }

    /// The selected text with a picture of the part that is visible.
    func selectedTextDraggingItem() -> NSDraggingItem? {
        guard let selectedRange, let content = pasteboardItem() else { return nil }
        let layout = controller.layout
        let rects = layout.selectionRects(for: layout.visiblePart(of: selectedRange, in: shownArea))
        let frame = rects.reduce(CGRect.null) { $0.union($1) }.intersection(shownArea)
        guard !frame.isEmpty else { return nil }
        let environment = drawingEnvironment
        let image = NSImage(size: frame.size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.translateBy(x: -frame.minX, y: -frame.minY)
            context.clip(to: rects)
            layout.draw(in: context, dirtyRect: frame, environment: environment)
            return true
        }
        let item = NSDraggingItem(pasteboardWriter: content)
        item.setDraggingFrame(frame, contents: image)
        return item
    }
}

extension MarkdownTextView: NSViewContentSelectionInfo {
    /// Where the menu appears that is opened with the keyboard or by an assistive technology.
    ///
    /// AppKit asks for the menu at the center of this area. It is a single line, because the center of several lines does not
    /// have to be on the selected text, and the menu would then select something else.
    public var selectionAnchorRect: NSRect {
        guard let selectedRange else { return .null }
        let layout = controller.layout
        let rects = layout.selectionRects(for: layout.visiblePart(of: selectedRange, in: shownArea))
        return rects.lazy.map { $0.intersection(self.shownArea) }.first { !$0.isEmpty } ?? .null
    }
}

extension MarkdownTextView: NSMenuItemValidation {
    public func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if let action = item.action, Self.findCommands.contains(action) { return canPerformFindCommand(item) }
        return switch item.action {
        case #selector(copy(_:)): selectedRange != nil
        case #selector(selectAll(_:)): isSelectable && navigator.length > 0
        default: true
        }
    }
}

/// Offers the text to other apps as a copy.
@MainActor
private final class TextDraggingSource: NSObject, NSDraggingSource {
    // MARK: - Public Properties
    static let shared = TextDraggingSource()

    // MARK: - Methods
    func draggingSession(_: NSDraggingSession, sourceOperationMaskFor _: NSDraggingContext) -> NSDragOperation {
        .copy
    }
}

/// A menu item that performs a closure.
final class ActionItem: NSMenuItem {
    // MARK: - Private Properties
    private let isAvailable: Bool
    private let handler: () -> Void

    // MARK: - Initializers
    init(_ title: String, isAvailable: Bool = true, handler: @escaping () -> Void) {
        self.isAvailable = isAvailable
        self.handler = handler
        super.init(title: title, action: #selector(performHandler), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) {
        fatalError("init(coder:) is not available")
    }

    // MARK: - Methods
    @objc
    private func performHandler() {
        handler()
    }
}

extension ActionItem: NSMenuItemValidation {
    func validateMenuItem(_: NSMenuItem) -> Bool { isAvailable }
}

extension String {
    /// A title that AppKit uses in its own menus, in the language of the app. The key is the English title.
    fileprivate static func systemText(_ key: String) -> String {
        Bundle(for: NSTextView.self).localizedString(forKey: key, value: key, table: "MenuCommands")
    }
}
#endif
