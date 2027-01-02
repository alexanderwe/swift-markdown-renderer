#if canImport(UIKit) && !os(watchOS)
import UIKit

extension MarkdownTextView {
    // MARK: - Public Properties
    #if !os(tvOS)
    /// Whether the system shows the selection with its handles. Otherwise this view highlights the text itself.
    var isSystemShowingSelection: Bool { selectionView?.isFirstResponder == true }
    #endif

    // MARK: - Private Properties
    /// The views with a selection. There is never more than one in a window.
    private static let selectedViews = NSHashTable<MarkdownTextView>.weakObjects()

    // MARK: - Methods
    /// Call this after everything that can change the selection.
    func selectionDidChange() {
        guard reportedRange != selectedRange else { return }
        reportedRange = selectedRange
        if selectedRange == nil {
            Self.selectedViews.remove(self)
        } else {
            if let window {
                for view in Self.selectedViews.allObjects where view !== self && view.window === window {
                    view.selectedRange = nil
                }
            }
            Self.selectedViews.add(self)
        }
        updateHighlights()
        delegate?.markdownTextViewDidChangeSelection(self)
    }

    #if os(tvOS)
    func presentSelection() {}
    #else
    /// Creates what is needed to react to touches. Most messages in a chat are never touched.
    func prepareForTouches() {
        prepareForLinks()
        prepareForItemMenus()
        guard isSelectable, selectionView == nil else { return }
        let view = UIKitSelectionView(textView: self)
        // The buttons need the touches above them.
        if let button = subviews.first(where: { $0 is CopyButton || $0 is PlaybackButton }) {
            insertSubview(view, belowSubview: button)
        } else {
            addSubview(view)
        }
        selectionView = view
        // Otherwise the new view would get their touches.
        controller.customBlocks.bringToFront()
    }

    func selectabilityDidChange() {
        guard !isSelectable, let selectionView else { return }
        // A selection made by the app stays, but without the handles.
        self.selectionView = nil
        renderer.restoreContents()
        selectionView.removeFromSuperview()
        updateHighlights()
    }

    /// Shows the handles for a selection that was not made by the user, or hides them if nothing is selected.
    func presentSelection() {
        guard selectedRange != nil else {
            selectionView?.deselect()
            return
        }
        // UIKit and SwiftUI do not support a change of the first responder while they update their views.
        DispatchQueue.main.async { [weak self] in
            guard let self, isSelectable, selectedRange != nil, let window, !window.isEditingText else { return }
            prepareForTouches()
            selectionView?.present()
            updateHighlights()
        }
    }

    /// Called when another view becomes the first responder, for example because it was touched.
    func didEndSelecting() {
        let range = selectedRange
        // Only later it is clear whether the reason was that this view is not in a window anymore, like after scrolling away.
        // The selection becomes visible again as soon as the view does.
        DispatchQueue.main.async { [weak self] in
            guard let self, !isSystemShowingSelection else { return }
            if isSelectable, window != nil, selectedRange == range {
                selectedRange = nil
            }
            updateHighlights()
        }
    }
    #endif
}

#if !os(tvOS)
extension UIView {
    /// Whether the user is typing somewhere in this view.
    fileprivate var isEditingText: Bool {
        if isFirstResponder { return self is any UIKeyInput && !(self is UIKitSelectionView) }
        return subviews.contains { $0.isEditingText }
    }
}
#endif
#endif
