#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import MarkdownRendererCore
public import UIKit
import UIKit.UIGestureRecognizerSubclass

extension MarkdownTextView {
    // MARK: Touches
    /// Adds the gestures as soon as the first touch arrives, which is early enough for them to see it.
    override public func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if self.point(inside: point, with: event) {
            prepareForTouches()
            prepareForScrolling(at: point)
        }
        return super.hitTest(point, with: event)
    }

    /// Includes tables that are wider than the view.
    override public func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) || controller.layout.isOverflowing(at: point)
    }

    func prepareForLinks() {
        guard linkRecognizer == nil else { return }
        let recognizer = UIKitLinkRecognizer(target: self, action: #selector(openTouchedLink))
        recognizer.containsLink = { [weak self] point in self?.controller.layout.link(at: point) != nil }
        addGestureRecognizer(recognizer)
        linkRecognizer = recognizer
    }

    @objc
    private func openTouchedLink(_ recognizer: UIKitLinkRecognizer) {
        guard let link = controller.layout.link(at: recognizer.location(in: self)) else { return }
        open(link)
    }

    /// Scroll views delay and cancel the touches of views, so a link does not flash when the user starts to scroll.
    override public func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        pressedLink = touches.first.flatMap { controller.layout.link(at: $0.location(in: self)) }
    }

    override public func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        pressedLink = nil
    }

    override public func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        pressedLink = nil
    }

    // MARK: Menu
    /// The actions for a selection within a link, or an empty array.
    ///
    /// They are part of the menu for the selection. A context menu of its own would take away the long press, with which
    /// the user selects text.
    func linkActions(for range: NSRange) -> [UIMenuElement] {
        guard let link = controller.layout.link(containing: range), let url = link.url else { return [] }
        let openAction = UIAction(
            title: String(localized: "Open Link", bundle: .module),
            image: UIImage(systemName: "safari"),
        ) { [weak self] _ in
            self?.open(link)
        }
        return (canOpenLinks ? [openAction] : []) + [
            UIAction(
                title: String(localized: "Copy Link", bundle: .module),
                image: UIImage(systemName: "document.on.document"),
            ) { [weak self] _ in
                self?.pasteboard.url = url
            },
            UIAction(
                title: String(localized: "Share Link…", bundle: .module),
                image: UIImage(systemName: "square.and.arrow.up"),
            ) { [weak self] _ in
                self?.share(link, url: url)
            },
        ]
    }

    private func share(_ link: UnitLink, url: URL) {
        let responders = sequence(first: self as UIResponder) { $0.next }
        guard let presenter = responders.lazy.compactMap({ $0 as? UIViewController }).first else { return }
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.popoverPresentationController?.sourceView = self
        controller.popoverPresentationController?.sourceRect = self.controller.layout.textRects(for: link.range).first ?? bounds
        presenter.present(controller, animated: true)
    }
}

/// Recognizes taps in addition to all other gestures, instead of competing with them.
class UIKitPassiveTapRecognizer: UITapGestureRecognizer {
    // MARK: - Initializers
    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    // MARK: - Methods
    override func canPrevent(_: UIGestureRecognizer) -> Bool { false }

    override func canBePrevented(by recognizer: UIGestureRecognizer) -> Bool {
        !(recognizer is UITapGestureRecognizer) && super.canBePrevented(by: recognizer)
    }
}

/// Recognizes a tap on a link.
final class UIKitLinkRecognizer: UIKitPassiveTapRecognizer {
    // MARK: - Public Properties
    var containsLink: ((CGPoint) -> Bool)?

    // MARK: - Methods
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        // An image can be a link and have a button. Touching the button should not open the link as well.
        if touches.contains(where: { $0.view is PlaybackButton }) || containsLink?(location(in: view)) != true {
            state = .failed
        }
    }
}

@MainActor
extension DocumentLayout {
    /// The link that contains a whole range.
    func link(containing range: NSRange) -> UnitLink? {
        guard range.length > 0, let index = unitIndex(forTextOffset: range.location) else { return nil }
        let links = units[index].content?.links() ?? []
        return links.lazy.map(units[index].documentLink).first { NSIntersectionRange($0.range, range) == range }
    }
}
#endif
