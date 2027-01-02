#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import UIKit

extension MarkdownTextView {
    /// The actions that the app adds to the menu for selected text, for VoiceOver.
    ///
    /// VoiceOver moves from paragraph to paragraph and does not select text, so nobody who uses it would see the menu.
    func menuAccessibilityActions(for range: NSRange) -> [UIAccessibilityCustomAction] {
        guard isSelectable, range.length > 0 else { return [] }
        let menu = delegate?.markdownTextView(self, editMenuForTextIn: range, suggestedActions: [])
        return menu?.children.flatMap { $0.accessibilityActions(in: []) } ?? []
    }

    /// The actions for an item, for VoiceOver: those in its context menu, and the primary one of an image between words.
    ///
    /// An image between words has no element of its own, so its actions belong to the text around it. With several images or
    /// links in a text, nobody would know which one an action refers to.
    func itemAccessibilityActions(in range: NSRange) -> [UIAccessibilityCustomAction] {
        guard delegate != nil, range.length > 0 else { return [] }
        var items = textItems(at: range.location).filter { NSIntersectionRange($0.range, range) == range }
        var actions: [UIAccessibilityCustomAction] = []
        if items.isEmpty, let image = document.onlyImage(in: range) {
            items = textItems(at: image.range.location)
            if let action = onlyImageAction(in: range) {
                actions.append(UIAccessibilityCustomAction(name: action.name) { _ in action.perform() })
            }
        }
        return actions + (contextMenu(for: items)?.menu.children.flatMap { $0.accessibilityActions(in: []) } ?? [])
    }
}

@MainActor
extension [UIMenuElement] {
    /// The menu of the system without some of its commands.
    ///
    /// It also contains many commands that are hidden because the text cannot be edited. The group with Copy always stays, so
    /// that apps can add their own commands next to it.
    func removing(_ commands: MarkdownSystemCommands) -> [UIMenuElement] {
        guard !commands.isEmpty else { return self }
        return filter { !commands.contains($0) }.map { element in
            guard let menu = element as? UIMenu else { return element }
            return menu.replacingChildren(menu.children.removing(commands))
        }
    }
}

@MainActor
extension MarkdownSystemCommands {
    /// Whether an element of the menu of the system is one of these commands, or a group of them.
    fileprivate func contains(_ element: UIMenuElement) -> Bool {
        if let menu = element as? UIMenu {
            return switch menu.identifier {
            case .lookup: contains(.lookUp)
            case .share: contains(.share)
            default: false
            }
        }
        let action = (element as? UICommand)?.action
        #if !os(visionOS)
        if action == #selector((any UIResponderStandardEditActions).showWritingTools(_:)) { return contains(.writingTools) }
        #endif
        return switch action {
        case #selector((any UIResponderStandardEditActions).copy(_:)): contains(.copy)
        case #selector((any UIResponderStandardEditActions).selectAll(_:)): contains(.selectAll)
        default: false
        }
    }
}

extension UIMenuElement {
    /// All actions in this element that can be performed.
    ///
    /// - Parameter path: The titles of the menus around it. Without them, "Shorter" would not say much.
    fileprivate func accessibilityActions(in path: [String]) -> [UIAccessibilityCustomAction] {
        if let menu = self as? UIMenu {
            let path = menu.title.isEmpty ? path : path + [menu.title]
            return menu.children.flatMap { $0.accessibilityActions(in: path) }
        }
        guard let action = self as? UIAction, action.attributes.isDisjoint(with: [.disabled, .hidden]) else { return [] }
        let state = action.state == .on ? [String(localized: "Checked", bundle: .module)] : []
        let name = (path + [action.title] + state).joined(separator: ", ")
        let result = UIAccessibilityCustomAction(name: name, image: action.image) { _ in
            action.performWithSender(nil, target: nil)
            return true
        }
        result.category = UIAccessibilityCustomAction.editCategory
        return [result]
    }
}
#endif
