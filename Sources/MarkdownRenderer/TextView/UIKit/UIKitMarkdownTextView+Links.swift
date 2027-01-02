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
        let view = super.hitTest(point, with: event)
        guard let itemMenu, let event, event.type == .touches else { return view }
        itemMenu.isSecondaryClick = event.isSecondaryClick
        // The view for the selection would show its own menu.
        guard event.isSecondaryClick, let view, view === selectionView,
              contextMenu(for: textItems(at: point)) != nil else { return view }
        return self
    }

    /// Includes tables that are wider than the view.
    override public func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) || controller.layout.isOverflowing(at: point)
    }

    func prepareForLinks() {
        guard linkRecognizer == nil else { return }
        let recognizer = UIKitLinkRecognizer(target: self, action: #selector(activateTouchedItem))
        recognizer.containsItem = { [weak self] point in
            guard let layout = self?.controller.layout else { return false }
            return layout.link(at: point) != nil || layout.image(at: point) != nil
        }
        addGestureRecognizer(recognizer)
        linkRecognizer = recognizer
    }

    @objc
    private func activateTouchedItem(_ recognizer: UIKitLinkRecognizer) {
        let point = recognizer.location(in: self)
        if let link = controller.layout.link(at: point) {
            activate(link, at: point)
        } else if let image = controller.layout.image(at: point) {
            activateImage(at: image.offset)
        }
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

/// Recognizes a tap on a link or an image.
final class UIKitLinkRecognizer: UIKitPassiveTapRecognizer {
    // MARK: - Public Properties
    var containsItem: ((CGPoint) -> Bool)?

    // MARK: - Methods
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        // An image can be a link and have a button. Touching the button should not open the link as well.
        if touches.contains(where: { $0.view is PlaybackButton }) || containsItem?(location(in: view)) != true {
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
