#if !os(tvOS) && !os(watchOS)
import SwiftUI

#if canImport(UIKit)
import UIKit

@MainActor
extension MarkdownMenuContent.Item {
    func element(in locale: Locale) -> UIMenuElement {
        let title = title.string(in: locale)
        switch kind {
        case let .button(role, action):
            var attributes: UIMenuElement.Attributes = role == .destructive ? .destructive : []
            if isDisabled { attributes.insert(.disabled) }
            return UIAction(title: title, image: image?.platformImage, attributes: attributes) { _ in action() }
        case let .menu(items):
            return UIMenu(title: title, image: image?.platformImage, children: items.map { $0.element(in: locale) })
        }
    }
}

extension MarkdownMenuContent.Image {
    fileprivate var platformImage: UIImage? {
        switch self {
        case let .system(name): UIImage(systemName: name)
        case let .resource(resource): UIImage(resource: resource)
        }
    }
}
#else
import AppKit

@MainActor
extension MarkdownMenuContent.Item {
    func menuItem(in locale: Locale) -> NSMenuItem {
        let title = title.string(in: locale)
        let menuItem: NSMenuItem
        switch kind {
        case let .button(_, action):
            menuItem = ActionItem(title, isAvailable: !isDisabled, handler: action)
        case let .menu(items):
            menuItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            menuItem.submenu = NSMenu(title: title)
            menuItem.submenu?.items = items.map { $0.menuItem(in: locale) }
        }
        menuItem.image = image?.platformImage
        return menuItem
    }
}

extension MarkdownMenuContent.Image {
    fileprivate var platformImage: NSImage? {
        switch self {
        case let .system(name): NSImage(systemSymbolName: name, accessibilityDescription: nil)
        case let .resource(resource): NSImage(resource: resource)
        }
    }
}
#endif
#endif
