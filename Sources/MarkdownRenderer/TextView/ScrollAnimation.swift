#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import QuartzCore
import SwiftUI

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Moves the text smoothly to a position that the scroll view has already reached once.
///
/// The animations of UIKit and AppKit lead to a fixed position. In a long document, that position changes on the way, because
/// real heights replace the estimated ones above it. So this one calculates in every frame how far the target still is away.
@MainActor
final class ScrollAnimation {
    // MARK: - Public Properties
    /// Long enough to see where the text goes, and short enough to go through many search results quickly.
    static let duration: TimeInterval = 0.3

    // MARK: - Private Properties
    private weak var view: MarkdownTextView?
    /// The beginning of the range to scroll to. The text around it does not move relative to it.
    private let textOffset: Int
    /// The distance from the visible edge to the target, when the animation is over.
    private let finalDistance: CGFloat
    /// How much further away it is at the beginning.
    private let travel: CGFloat
    private var displayLink: CADisplayLink?
    private var startTime: TimeInterval?

    // MARK: - Initializers
    /// Goes back to where the animation begins. Call it while the scroll view is where the animation has to end.
    ///
    /// - Parameters:
    ///   - range: The range that is visible now.
    ///   - origin: The position before the scroll view got there. If it was further away than the visible height, the animation
    ///     begins closer to its target. That way it takes the same time everywhere, and only needs a little text.
    init?(of view: MarkdownTextView, to range: NSRange, from origin: CGFloat) {
        guard let position = view.scrollPosition, let distance = view.distanceToVisibleEdge(ofTextAt: range.location) else {
            return nil
        }
        let height = view.visibleScrollHeight
        self.view = view
        textOffset = range.location
        finalDistance = distance
        travel = max(-height, min(height, position - origin))
        guard abs(travel) >= 1 else { return nil }
        view.prepareToScroll(by: -travel)
        move(progress: 0)
    }

    // MARK: - Methods
    func start() {
        guard displayLink == nil, let view else { return }
        #if canImport(UIKit)
        let displayLink = CADisplayLink(target: self, selector: #selector(showNextFrame))
        #else
        let displayLink = view.displayLink(target: self, selector: #selector(showNextFrame))
        // Scrolling with a mouse wheel has no beginning, so both are necessary.
        for name in [NSScrollView.willStartLiveScrollNotification, NSScrollView.didLiveScrollNotification] {
            let scrollView = view.enclosingScrollView
            NotificationCenter.default.addObserver(self, selector: #selector(userDidScroll), name: name, object: scrollView)
        }
        #endif
        displayLink.add(to: .main, forMode: .common)
        self.displayLink = displayLink
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc
    private func showNextFrame(_ displayLink: CADisplayLink) {
        update(at: displayLink.targetTimestamp)
    }

    /// Shows a frame, or ends the animation.
    func update(at time: TimeInterval) {
        // Another request can have taken its place.
        guard let view, view.scrollRequest?.animation === self else { return stop() }
        #if canImport(UIKit)
        guard !view.isScrolledByUser else { return finish(isInterrupted: true) }
        #endif
        let startTime = startTime ?? time
        self.startTime = startTime
        let progress = min(1, (time - startTime) / Self.duration)
        move(progress: progress)
        if progress == 1 { finish(isInterrupted: false) }
    }

    private func move(progress: Double) {
        // Without a layout, there is another one before the next frame.
        guard let view, let distance = view.distanceToVisibleEdge(ofTextAt: textOffset) else { return }
        let remaining = travel * (1 - UnitCurve.easeInOut.value(at: progress))
        view.scroll(by: distance - finalDistance - remaining)
    }

    #if canImport(AppKit) && !targetEnvironment(macCatalyst)
    @objc
    private func userDidScroll() {
        guard view?.scrollRequest?.animation === self else { return }
        finish(isInterrupted: true)
    }
    #endif

    private func finish(isInterrupted: Bool) {
        stop()
        view?.scrollAnimationDidEnd(isInterrupted: isInterrupted)
    }
}
#endif
