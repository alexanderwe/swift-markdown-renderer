#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
#if canImport(UIKit)
import UIKit
#endif

/// The parts of the text that an app can add a menu or an action to.
extension MarkdownTextView {
    // MARK: Finding items
    /// The items at a point. An image comes before the link it belongs to.
    func textItems(at point: CGPoint) -> [AnyMarkdownTextItem] {
        let image = controller.layout.image(at: point).flatMap { imageItem(at: $0.offset) }
        let link = controller.layout.link(at: point).flatMap { linkItem(for: $0, at: point) }
        return [image, link].compactMap(\.self)
    }

    /// The items at a position in the text. An image comes before the link it belongs to.
    func textItems(at offset: Int) -> [AnyMarkdownTextItem] {
        [imageItem(at: offset), document.link(at: offset).map { item(for: $0) }].compactMap(\.self)
    }

    /// - Parameter point: Where the user has touched the link, or `nil` if it was not touched.
    private func linkItem(for link: UnitLink, at point: CGPoint?) -> AnyMarkdownTextItem? {
        // The layout can be older than the document while text is arriving.
        guard let element = document.link(at: link.range.location), element.link?.destination == link.destination
        else { return nil }
        return item(for: element, at: point)
    }

    func imageItem(at offset: Int) -> AnyMarkdownTextItem? {
        document.image(at: offset).map { item(for: $0) }
    }

    private func item(for element: MarkdownElement, at point: CGPoint? = nil) -> AnyMarkdownTextItem {
        var item = AnyMarkdownTextItem(element, in: document)
        switch element.content {
        case .link:
            let lines = rects(for: element.range)
            item.frame = lines.first { line in point.map(line.contains) ?? false } ?? lines.first
        case let .image(image):
            item.frame = controller.layout.imageFrame(at: element.range.location)?.frame
            item.loadedImage = controller.attachments.loadedImage(for: .image(image.source))
        }
        return item
    }

    // MARK: Primary action
    /// What a tap on an item does, or `nil` for nothing.
    ///
    /// The action returns whether anything has happened. In SwiftUI, an app only decides that while its action is running.
    func primaryAction(for item: AnyMarkdownTextItem) -> (title: String?, perform: () -> Bool)? {
        var open: (@MainActor () -> Void)?
        if case let .link(link) = item.content {
            open = { [weak self] in self?.open(UnitLink(destination: link.destination, range: item.range)) }
        }
        let defaultAction = open.map { open in
            (title: String?.none, perform: { open(); return true })
        }
        if let coordinator = delegate as? TextViewCoordinator {
            return coordinator.primaryAction(for: item).map { action in
                (nil, { action() == .handled || defaultAction?.perform() == true })
            } ?? defaultAction
        }
        guard let delegate else { return defaultAction }
        #if canImport(UIKit)
        let action = delegate.markdownTextView(
            self, primaryActionFor: item, defaultAction: open.map { open in UIAction { _ in open() } },
        )
        return action.map { action in
            (action.title.isEmpty ? nil : action.title, { [weak self] in
                action.performWithSender(self, target: nil)
                return true
            })
        }
        #else
        return delegate.markdownTextView(self, primaryActionFor: item, defaultAction: open).map { action in
            (nil, { action(); return true })
        }
        #endif
    }

    /// Does what a tap on a link stands for.
    ///
    /// Commands that say what they do, such as Open Link, call `open(_:)` directly.
    func activate(_ link: UnitLink, at point: CGPoint? = nil) {
        if let item = linkItem(for: link, at: point) {
            activate(item)
        } else {
            open(link)
        }
    }

    /// Does what a tap on an image stands for, which is nothing by default.
    ///
    /// - Returns: Whether anything has happened.
    @discardableResult
    func activateImage(at offset: Int) -> Bool {
        imageItem(at: offset).map { activate($0) } ?? false
    }

    @discardableResult
    func activate(_ item: AnyMarkdownTextItem) -> Bool {
        primaryAction(for: item)?.perform() ?? false
    }

    /// Whether a tap on an image does something.
    func hasPrimaryAction(forImageAt offset: Int) -> Bool {
        delegate != nil && imageItem(at: offset).flatMap { primaryAction(for: $0) } != nil
    }

    /// The primary action of an image between words, for assistive technologies.
    ///
    /// Such an image has no element of its own, so the action belongs to the text around it. With several images, nobody would
    /// know which one is meant, and then there is no action.
    func onlyImageAction(in range: NSRange) -> (name: String, perform: @MainActor () -> Bool)? {
        guard delegate != nil, let element = document.onlyImage(in: range), case let .image(image) = element.content,
              let action = primaryAction(for: item(for: element)) else { return nil }
        let name = action.title ?? (image.label.isEmpty ? String(localized: "Image", bundle: .module) : image.label)
        // The document and the image can have changed until somebody chooses the action.
        return (name, { [weak self] in self?.activateImage(at: element.range.location) ?? false })
    }
}

@MainActor
extension DocumentLayout {
    /// The position of the image at a point in the text, and its area.
    func image(at point: CGPoint) -> (offset: Int, frame: CGRect, cornerRadius: CGFloat)? {
        let unit = units[unitIndices(in: CGRect(origin: point, size: .zero))].first { $0.visibleFrame.contains(point) }
        guard let unit, let image = unit.content?.attachments.first(where: {
            if case .image = $0.source { $0.frame.contains(unit.contentPoint(for: point)) } else { false }
        }) else { return nil }
        return (unit.segment.textRange.location + image.offset, unit.documentRect(for: image.frame), image.cornerRadius)
    }

    /// The visible area of the image at a position in the text, or `nil` if it has none.
    func imageFrame(at offset: Int) -> (frame: CGRect, cornerRadius: CGFloat)? {
        guard let unit = unitIndex(forTextOffset: offset).map({ units[$0] }),
              let image = unit.content?.attachments.first(where: { unit.segment.textRange.location + $0.offset == offset })
        else { return nil }
        let frame = unit.documentRect(for: image.frame).intersection(unit.visibleFrame)
        return frame.isEmpty ? nil : (frame, image.cornerRadius)
    }
}
#endif
