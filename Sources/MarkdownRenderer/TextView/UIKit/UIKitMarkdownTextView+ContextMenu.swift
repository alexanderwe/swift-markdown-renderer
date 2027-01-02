#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import UIKit

/// The context menus of items, such as links and images.
extension MarkdownTextView {
    /// Adds the interaction if the app could have a menu. It sees all touches, so views without one should not have it.
    func prepareForItemMenus() {
        let mayHaveMenus = (delegate as? TextViewCoordinator)?.hasItemMenus ?? (delegate != nil)
        guard mayHaveMenus, itemMenu == nil else { return }
        let itemMenu = UIKitItemMenu(textView: self)
        // The view for the selection has an interaction with a menu as well. In the same view, both would react to a secondary
        // click, and it would be random which one comes first.
        addInteraction(UIContextMenuInteraction(delegate: itemMenu))
        self.itemMenu = itemMenu
    }

    /// The menu of the app for the first item that has one.
    func contextMenu(for items: [AnyMarkdownTextItem]) -> (item: AnyMarkdownTextItem, menu: UIMenu)? {
        guard let delegate else { return nil }
        for item in items {
            let suggestedActions = if case let .link(link) = item.content {
                linkActions(for: UnitLink(destination: link.destination, range: item.range))
            } else {
                [UIMenuElement]()
            }
            if let menu = delegate.markdownTextView(self, menuFor: item, suggestedActions: suggestedActions),
               !menu.children.isEmpty
            {
                return (item, menu)
            }
        }
        return nil
    }

    // MARK: Links
    /// The commands for a link, or an empty array if it has no valid address. An Apple TV can neither copy nor share it.
    ///
    /// Without a menu of the app, they are part of the menu for a selection within the link. A context menu takes away the long
    /// press, with which the user selects text, so links only have one if the app wants it.
    func linkActions(for link: UnitLink, excluding excludedCommands: MarkdownLinkCommands.Commands = []) -> [UIMenuElement] {
        guard let url = link.url else { return [] }
        var actions: [UIAction] = []
        if canOpenLinks, !excludedCommands.contains(.open) {
            actions.append(UIAction(
                title: String(localized: "Open Link", bundle: .module),
                image: UIImage(systemName: "safari"),
                identifier: .markdownOpenLink,
            ) { [weak self] _ in
                self?.open(link)
            })
        }
        #if !os(tvOS)
        if !excludedCommands.contains(.copy) {
            actions.append(UIAction(
                title: String(localized: "Copy Link", bundle: .module),
                image: UIImage(systemName: "document.on.document"),
                identifier: .markdownCopyLink,
            ) { [weak self] _ in
                self?.pasteboard.url = url
            })
        }
        if !excludedCommands.contains(.share) {
            actions.append(UIAction(
                title: String(localized: "Share Link…", bundle: .module),
                image: UIImage(systemName: "square.and.arrow.up"),
                identifier: .markdownShareLink,
            ) { [weak self] _ in
                self?.share(url, nextTo: link.range)
            })
        }
        #endif
        return actions
    }

    #if !os(tvOS)
    /// - Parameter range: The text that is shared or stands for the item. The view for sharing points to it on a large screen.
    func share(_ item: Any, nextTo range: NSRange) {
        let responders = sequence(first: self as UIResponder) { $0.next }
        guard let presenter = responders.lazy.compactMap({ $0 as? UIViewController }).first else { return }
        let controller = UIActivityViewController(activityItems: [item], applicationActivities: nil)
        controller.popoverPresentationController?.sourceView = self
        controller.popoverPresentationController?.sourceRect = rects(for: range).first ?? bounds
        presenter.present(controller, animated: true)
    }
    #endif

    // MARK: Lifting items off the text
    /// The areas an item covers, or an empty array if it does not exist anymore.
    fileprivate func areas(of item: AnyMarkdownTextItem) -> (rects: [CGRect], cornerRadius: CGFloat?) {
        guard textItems(at: item.range.location).contains(where: { $0.content == item.content }) else { return ([], nil) }
        if case .image = item.content {
            guard let (frame, cornerRadius) = controller.layout.imageFrame(at: item.range.location) else { return ([], nil) }
            return ([frame], cornerRadius)
        }
        return (controller.layout.textRects(for: item.range), nil)
    }

    /// Lifts an item off the text, without what is next to it.
    fileprivate func targetedPreview(for item: AnyMarkdownTextItem) -> UITargetedPreview? {
        let (rects, cornerRadius) = areas(of: item)
        let area = rects.reduce(CGRect.null) { $0.union($1) }
        guard window != nil, !area.isNull, area.width > 0, area.height > 0 else { return nil }
        let image = UIGraphicsImageRenderer(size: area.size, format: UIGraphicsImageRendererFormat(for: traitCollection)).image {
            let context = $0.cgContext
            context.translateBy(x: -area.minX, y: -area.minY)
            context.clip(to: rects)
            traitCollection.performAsCurrent {
                controller.layout.draw(in: context, dirtyRect: area, environment: renderer.environment)
            }
        }
        let parameters: UIPreviewParameters
        if let cornerRadius {
            parameters = UIPreviewParameters()
            parameters.visiblePath = UIBezierPath(
                roundedRect: CGRect(origin: .zero, size: area.size),
                cornerRadius: min(cornerRadius, area.width / 2, area.height / 2),
            )
        } else {
            let lines = rects.map { NSValue(cgRect: $0.offsetBy(dx: -area.minX, dy: -area.minY)) }
            parameters = UIPreviewParameters(textLineRects: lines)
        }
        // White text in a colored bubble would be invisible on the standard background.
        if let color = backgroundColor(nextTo: area) { parameters.backgroundColor = color }
        let target = UIPreviewTarget(container: self, center: CGPoint(x: area.midX, y: area.midY))
        return UITargetedPreview(view: UIImageView(image: image), parameters: parameters, target: target)
    }

    /// The color on screen next to an area. Only the app knows what is behind the text, and it can be anything.
    private func backgroundColor(nextTo area: CGRect) -> UIColor? {
        guard let window else { return nil }
        // The item is still pressed at this moment, and its highlight must not become the background.
        let distance = Self.itemHighlightMargin.width + 2
        let point = convert(CGPoint(x: area.minX - distance, y: area.minY + 1), to: window)
        guard window.bounds.contains(point) else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1), format: format).image { _ in
            let frame = CGRect(origin: CGPoint(x: -point.x, y: -point.y), size: window.bounds.size)
            window.drawHierarchy(in: frame, afterScreenUpdates: false)
        }
        guard let pixel = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var components = [UInt8](repeating: 0, count: 4)
        let isDrawn = components.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            )
            context?.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return context != nil
        }
        // A window can be transparent, for example on visionOS.
        guard isDrawn, components[3] == .max else { return nil }
        let (red, green, blue) = (CGFloat(components[0]) / 255, CGFloat(components[1]) / 255, CGFloat(components[2]) / 255)
        return UIColor(red: red, green: green, blue: blue, alpha: 1)
    }
}

#if !os(tvOS)
extension UIEvent {
    /// Whether this is a click that opens a menu. A pointer can also do that with the Control key.
    var isSecondaryClick: Bool {
        type == .touches && (buttonMask.contains(.secondary) || buttonMask.contains(.primary) && modifierFlags.contains(.control))
    }
}

#endif

/// Shows the menu for the item under a finger or a pointer, or for the one with the focus on an Apple TV.
@MainActor
final class UIKitItemMenu: NSObject {
    // MARK: - Public Properties
    #if !os(tvOS)
    /// Whether the current touch is a click that opens a menu. It can be on a handle, where a finger would move the selection.
    var isSecondaryClick = false
    #endif

    // MARK: - Private Properties
    private weak var textView: MarkdownTextView?
    /// The item whose menu is open.
    private var item: AnyMarkdownTextItem?

    // MARK: - Initializers
    init(textView: MarkdownTextView) {
        self.textView = textView
    }

    // MARK: - Methods
    private func items(at location: CGPoint, in textView: MarkdownTextView) -> [AnyMarkdownTextItem] {
        #if os(tvOS)
        textView.focusedTextItems
        #else
        isSecondaryClick || textView.selectionView?.isOnHandle(location) != true ? textView.textItems(at: location) : []
        #endif
    }
}

extension UIKitItemMenu: UIContextMenuInteractionDelegate {
    func contextMenuInteraction(
        _: UIContextMenuInteraction,
        configurationForMenuAtLocation location: CGPoint,
    ) -> UIContextMenuConfiguration? {
        guard let textView, let (item, menu) = textView.contextMenu(for: items(at: location, in: textView)) else { return nil }
        self.item = item
        return UIContextMenuConfiguration(
            identifier: nil,
            previewProvider: { [weak textView] in
                textView.flatMap { $0.delegate?.markdownTextView($0, previewFor: item) }
            },
            actionProvider: { _ in menu },
        )
    }

    func contextMenuInteraction(
        _: UIContextMenuInteraction,
        configuration _: UIContextMenuConfiguration,
        highlightPreviewForItemWithIdentifier _: any NSCopying,
    ) -> UITargetedPreview? {
        item.flatMap { textView?.targetedPreview(for: $0) }
    }

    func contextMenuInteraction(
        _: UIContextMenuInteraction,
        configuration _: UIContextMenuConfiguration,
        dismissalPreviewForItemWithIdentifier _: any NSCopying,
    ) -> UITargetedPreview? {
        item.flatMap { textView?.targetedPreview(for: $0) }
    }

    #if !os(tvOS)
    func contextMenuInteraction(
        _: UIContextMenuInteraction,
        willPerformPreviewActionForMenuWith _: UIContextMenuConfiguration,
        animator: any UIContextMenuInteractionCommitAnimating,
    ) {
        guard let item else { return }
        animator.addCompletion { [weak textView] in textView?.activate(item) }
    }
    #endif
}
#endif
