import QuartzCore

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Calls a closure once per frame of the screen, as long as the main thread keeps up.
@MainActor
final class DisplayLink {
    /// `CADisplayLink` keeps its target alive, so the target is a separate object.
    private final class Target: NSObject {
        // MARK: - Public Properties
        var action: (CADisplayLink) -> Void = { _ in }

        // MARK: - Methods
        @objc
        func tick(_ link: CADisplayLink) {
            action(link)
        }
    }

    // MARK: - Private Properties
    private let target = Target()
    private var link: CADisplayLink?

    // MARK: - Methods
    /// Starts calling the closure. Returns `false` if there is no window on a screen, because then there are no frames.
    func start(action: @escaping (CADisplayLink) -> Void) -> Bool {
        stop()
        target.action = action
        #if canImport(UIKit)
        let link = CADisplayLink(target: target, selector: #selector(Target.tick))
        #else
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.occlusionState.contains(.visible) }) else {
            return false
        }
        let link = window.displayLink(target: target, selector: #selector(Target.tick))
        #endif
        // Asks for the highest rate. Otherwise the system picks a lower one while little is moving, and the deadlines
        // would differ from run to run. Screens with less than 120 Hz use their own maximum.
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
        return true
    }

    func stop() {
        link?.invalidate()
        link = nil
    }
}
