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
        let name = (path + [action.title]).joined(separator: ", ")
        let result = UIAccessibilityCustomAction(name: name, image: action.image) { _ in
            action.performWithSender(nil, target: nil)
            return true
        }
        result.category = UIAccessibilityCustomAction.editCategory
        return [result]
    }
}
#endif
