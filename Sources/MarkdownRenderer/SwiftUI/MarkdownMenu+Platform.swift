#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI

/// What the commands of a menu need to know about the place where it opens.
@MainActor
struct MenuContext {
    // MARK: - Public Properties
    let textView: MarkdownTextView
    /// The language of the titles, which can be different from the one of the app.
    let locale: Locale
    /// The text that the menu belongs to. The view for sharing appears next to it.
    let range: NSRange

    // MARK: - Methods
    fileprivate func unitLink(for link: MarkdownLink) -> UnitLink {
        UnitLink(destination: link.destination, range: range)
    }
}

#if canImport(UIKit)
import UIKit

@MainActor
extension [MarkdownMenuContent.Item] {
    func elements(in context: MenuContext) -> [UIMenuElement] {
        flatMap { $0.elements(in: context) }
    }
}

@MainActor
extension MarkdownMenuContent.Item {
    fileprivate func elements(in context: MenuContext) -> [UIMenuElement] {
        let title = title.string(in: context.locale)
        let image = image?.platformImage
        var attributes: UIMenuElement.Attributes = isDisabled ? .disabled : []
        switch kind {
        case let .button(role, action):
            if role == .destructive { attributes.insert(.destructive) }
            return [UIAction(title: title, image: image, attributes: attributes) { _ in action() }]
        case let .toggle(isOn):
            let state: UIMenuElement.State = isOn.wrappedValue ? .on : .off
            return [UIAction(title: title, image: image, attributes: attributes, state: state) { _ in
                isOn.wrappedValue.toggle()
            }]
        case let .menu(items):
            // Not every command exists on every platform and for every link, so a group can turn out to be empty.
            let children = items.elements(in: context)
            return children.isEmpty ? [] : [UIMenu(title: title, image: image, children: children)]
        case let .section(items):
            let children = items.elements(in: context)
            return children.isEmpty ? [] : [UIMenu(title: title, options: .displayInline, children: children)]
        case let .share(item):
            #if os(tvOS)
            return []
            #else
            let title = title.isEmpty ? String(localized: "Share…", bundle: .module) : title
            return [UIAction(title: title, image: image) { [weak textView = context.textView, range = context.range] _ in
                textView?.share(item.activityItem, nextTo: range)
            }]
            #endif
        case let .linkCommands(link, excludedCommands):
            return context.textView.linkActions(for: context.unitLink(for: link), excluding: excludedCommands)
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

#if !os(tvOS)
extension MarkdownMenuContent.SharedItem {
    fileprivate var activityItem: Any {
        switch self {
        case let .url(url): url
        case let .text(text): text
        case let .image(image): UIImage(cgImage: image.cgImage, scale: image.scale, orientation: .up)
        }
    }
}
#endif
#else
import AppKit

@MainActor
extension [MarkdownMenuContent.Item] {
    /// AppKit has no groups, so there are separators around the sections.
    func menuItems(in context: MenuContext) -> [NSMenuItem] {
        var result: [NSMenuItem] = []
        var isAfterSection = false
        for item in self {
            let title = item.title.string(in: context.locale)
            let isSection: Bool
            var items: [NSMenuItem]
            if case let .section(children) = item.kind {
                isSection = true
                items = children.menuItems(in: context)
                if !items.isEmpty, !title.isEmpty { items.insert(.sectionHeader(title: title), at: 0) }
            } else {
                isSection = false
                items = item.menuItems(title: title, in: context)
            }
            guard !items.isEmpty else { continue }
            if isSection || isAfterSection, !result.isEmpty { result.append(.separator()) }
            result += items
            isAfterSection = isSection
        }
        return result
    }
}

@MainActor
extension MarkdownMenuContent.Item {
    fileprivate func menuItems(title: String, in context: MenuContext) -> [NSMenuItem] {
        let menuItem: NSMenuItem
        switch kind {
        case let .button(_, action):
            menuItem = ActionItem(title, isAvailable: !isDisabled, handler: action)
        case let .toggle(isOn):
            menuItem = ActionItem(title, isAvailable: !isDisabled) { isOn.wrappedValue.toggle() }
            menuItem.state = isOn.wrappedValue ? .on : .off
        case let .menu(items):
            // Not every link has commands, so a submenu can turn out to be empty.
            let children = items.menuItems(in: context)
            guard !children.isEmpty else { return [] }
            menuItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            menuItem.submenu = NSMenu(title: title)
            menuItem.submenu?.items = children
        case let .section(items):
            return items.menuItems(in: context)
        case let .share(item):
            menuItem = NSSharingServicePicker(items: [item.sharingItem]).standardShareMenuItem
            if !title.isEmpty { menuItem.title = title }
        case let .linkCommands(link, excludedCommands):
            return context.textView.linkItems(for: context.unitLink(for: link), excluding: excludedCommands)
        }
        menuItem.image = image?.platformImage
        return [menuItem]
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

extension MarkdownMenuContent.SharedItem {
    fileprivate var sharingItem: Any {
        switch self {
        case let .url(url): url
        case let .text(text): text
        case let .image(image): NSImage(cgImage: image.cgImage, size: image.size)
        }
    }
}
#endif
#endif
