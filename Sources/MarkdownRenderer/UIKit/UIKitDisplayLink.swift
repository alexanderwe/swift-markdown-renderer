#if canImport(UIKit) && !os(watchOS)
import QuartzCore

/// Calls a function for every frame while it is running.
@MainActor
final class UIKitDisplayLink {
    var onFrame: (() -> Void)?
    private weak var owner: AnyObject?
    private var displayLink: CADisplayLink?

    var isRunning: Bool { displayLink != nil }

    /// - Parameter owner: The object whose life ends the calls, because a display link retains its target.
    func start(for owner: AnyObject) {
        guard displayLink == nil else { return }
        self.owner = owner
        let displayLink = CADisplayLink(target: self, selector: #selector(update))
        displayLink.add(to: .main, forMode: .common)
        self.displayLink = displayLink
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc
    private func update() {
        if owner != nil { onFrame?() } else { stop() }
    }
}
#endif
