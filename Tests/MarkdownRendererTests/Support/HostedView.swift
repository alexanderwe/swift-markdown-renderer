#if !os(watchOS)
import SwiftUI
@testable import MarkdownRenderer

/// A SwiftUI view in a window of its own, so that the platform views in it are created and laid out as in an app.
@MainActor
final class HostedView<Content: View> {
    // MARK: - Public Properties
    var content: Content {
        get { controller.rootView }
        set {
            controller.rootView = newValue
            layOut()
        }
    }

    /// The text views from top to bottom.
    var textViews: [MarkdownTextView] {
        func find(in view: PlatformView) -> [MarkdownTextView] {
            (view as? MarkdownTextView).map { [$0] } ?? view.subviews.flatMap(find)
        }
        return find(in: controller.view).sorted { frame(of: $0).minY < frame(of: $1).minY }
    }

    var textView: MarkdownTextView? { textViews.first }

    #if canImport(AppKit) && !targetEnvironment(macCatalyst)
    var appearance: NSAppearance? {
        get { window.appearance }
        set { window.appearance = newValue }
    }
    #endif

    // MARK: - Private Properties
    #if canImport(UIKit)
    private let controller: UIHostingController<Content>
    #else
    private let controller: NSHostingController<Content>
    #endif
    private let window: PlatformWindow

    // MARK: - Initializers
    init(_ content: Content, size: CGSize = CGSize(width: 400, height: 600)) {
        let frame = CGRect(origin: .zero, size: size)
        #if canImport(UIKit)
        controller = UIHostingController(rootView: content)
        controller.safeAreaRegions = []
        // Tests of a package run without a scene. The initializers for such windows are deprecated, but the one from NSObject
        // is not.
        guard let window = (UIWindow.self as NSObject.Type).init() as? UIWindow else { fatalError("This is always a window.") }
        self.window = window
        window.frame = frame
        window.rootViewController = controller
        window.isHidden = false
        #else
        TestScrollBars.useSameStyleEverywhere()
        controller = NSHostingController(rootView: content)
        controller.sizingOptions = []
        window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentViewController = controller
        window.setContentSize(size)
        #endif
        controller.view.frame = frame
        layOut()
    }

    // MARK: - Methods
    /// The size the content chooses if it can use the given size.
    func size(fitting size: CGSize) -> CGSize {
        controller.sizeThatFits(in: size)
    }

    func frame(of view: PlatformView) -> CGRect {
        view.convert(view.bounds, to: controller.view)
    }

    #if canImport(AppKit) && !targetEnvironment(macCatalyst)
    /// Writes what the view looks like to a file.
    func writeSnapshot(to url: URL) throws {
        layOut()
        let view = controller.view
        let representation = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        representation.map { view.cacheDisplay(in: view.bounds, to: $0) }
        try representation?.representation(using: .png, properties: [:])?.write(to: url)
    }
    #endif

    func layOut() {
        // SwiftUI needs a second pass if a view asks to be measured again during the first one.
        for _ in 0 ..< 3 {
            #if canImport(UIKit)
            controller.view.setNeedsLayout()
            controller.view.layoutIfNeeded()
            #else
            controller.view.needsLayout = true
            controller.view.layoutSubtreeIfNeeded()
            #endif
        }
    }

    /// Lays out until a condition is fulfilled. Gives up after some seconds, so that the test can report what is wrong.
    func wait(until condition: () -> Bool) async {
        for _ in 0 ..< 300 {
            layOut()
            if condition() { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}

#if canImport(UIKit)
typealias PlatformView = UIView
typealias PlatformWindow = UIWindow
#else
typealias PlatformView = NSView
typealias PlatformWindow = NSWindow
#endif
#endif
