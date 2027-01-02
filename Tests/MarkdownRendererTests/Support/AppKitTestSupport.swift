#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
@testable import MarkdownRenderer

/// A window that is never on screen, but can pretend to be active.
final class TestWindow: NSWindow {
    var isActive = true
    /// Whether nothing hides the window.
    var isUncovered = true {
        didSet { NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: self) }
    }

    override var isKeyWindow: Bool { isActive }
    override var occlusionState: NSWindow.OcclusionState { isUncovered ? .visible : [] }
    override var canBecomeKey: Bool { true }

    private var postedEvents: [NSEvent] = []

    /// The tests run without an app. Reading from its queue of events would end the process, and the tests would seem to pass.
    override func postEvent(_ event: NSEvent, atStart: Bool) {
        postedEvents.insert(event, at: atStart ? 0 : postedEvents.count)
    }

    override func nextEvent(
        matching mask: NSEvent.EventTypeMask, until _: Date?, inMode _: RunLoop.Mode, dequeue: Bool,
    ) -> NSEvent? {
        guard let index = postedEvents.firstIndex(where: { mask.contains(NSEvent.EventTypeMask(type: $0.type)) })
        else { return nil }
        return dequeue ? postedEvents.remove(at: index) : postedEvents[index]
    }
}

enum TestScrollBars {
    /// Without a trackpad, scroll bars are always visible and take up space. AppKit only finds out about that some time after the
    /// start, and then the text of a test would suddenly get narrower. The setting only changes for this process.
    static func useSameStyleEverywhere() {
        let domain = UserDefaults.argumentDomain
        var arguments = UserDefaults.standard.volatileDomain(forName: domain)
        guard arguments["AppleShowScrollBars"] == nil else { return }
        arguments["AppleShowScrollBars"] = "WhenScrolling"
        UserDefaults.standard.setVolatileDomain(arguments, forName: domain)
    }
}

/// Shows views in a window and sends events to them, without using the real mouse and keyboard.
@MainActor
final class TestStage {
    // MARK: - Public Properties
    let window: TestWindow
    let scrollView: NSScrollView
    let view: MarkdownTextView

    // MARK: - Private Properties
    private var time = 1000.0
    private var pressedView: NSView?

    // MARK: - Initializers
    /// - Parameters:
    ///   - isScrolling: Whether the view is inside of a scroll view of the given size.
    ///   - font: A font that no other test uses, if the document must not be in the cache.
    init(
        _ source: String,
        size: CGSize = CGSize(width: 320, height: 400),
        isScrolling: Bool = true,
        controller: DocumentController = DocumentController(),
        font: NSFont? = nil,
    ) {
        TestScrollBars.useSameStyleEverywhere()
        let content = NSRect(origin: .zero, size: size)
        self.window = TestWindow(contentRect: content, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        // The appearance of the system can change in the evening.
        window.appearance = NSAppearance(named: .aqua)
        self.view = MarkdownTextView(frame: content, controller: controller)
        self.scrollView = NSScrollView(frame: content)
        view.font = font
        view.document = MarkdownDocument(parsing: source)
        if isScrolling {
            scrollView.hasVerticalScroller = true
            scrollView.scrollerStyle = .overlay
            scrollView.drawsBackground = false
            scrollView.contentInsets = NSEdgeInsets()
            scrollView.automaticallyAdjustsContentInsets = false
            view.translatesAutoresizingMaskIntoConstraints = false
            scrollView.documentView = view
            NSLayoutConstraint.activate([
                view.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
                view.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
                view.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            ])
            window.contentView?.addSubview(scrollView)
        } else {
            window.contentView?.addSubview(view)
        }
        settle()
    }

    // MARK: - Methods
    /// Lets the window arrange its views, as it does before every frame.
    func settle() {
        // A new height can lead to another layout pass.
        for _ in 0 ..< 3 {
            window.contentView?.layoutSubtreeIfNeeded()
        }
    }

    /// Waits until everything is laid out, including what happens in the background.
    func settleCompletely() async throws {
        settle()
        while !view.controller.layout.isComplete {
            try await Task.sleep(for: .milliseconds(2))
        }
        settle()
    }

    func scroll(to y: CGFloat) {
        scrollView.contentView.scroll(to: CGPoint(x: 0, y: y))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    // MARK: Positions
    /// The range of a piece of text.
    func range(of text: String, after start: Int = 0) -> NSRange {
        let string = view.document.text as NSString
        return string.range(of: text, range: NSRange(location: start, length: string.length - start))
    }

    /// The middle of the first character of a piece of text.
    func point(at text: String) -> CGPoint {
        let first = NSRange(location: range(of: text).location, length: 1)
        let rect = view.controller.layout.textRects(for: first).first ?? .null
        return CGPoint(x: rect.midX, y: rect.midY)
    }

    /// The left edge of a piece of text.
    func start(of text: String) -> CGPoint {
        let rect = view.controller.layout.textRects(for: range(of: text)).first ?? .null
        return CGPoint(x: rect.minX, y: rect.midY)
    }

    // MARK: Events
    func mouse(
        _ type: NSEvent.EventType,
        at point: CGPoint,
        clicks: Int = 1,
        flags: NSEvent.ModifierFlags = [],
        after delay: TimeInterval = 0.01,
    ) throws(EventError) -> NSEvent {
        time += delay
        guard let event = NSEvent.mouseEvent(
            with: type,
            location: view.convert(point, to: nil),
            modifierFlags: flags,
            timestamp: time,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: clicks,
            pressure: 1,
        ) else { throw EventError() }
        return event
    }

    func click(at point: CGPoint, clicks: Int = 1, flags: NSEvent.ModifierFlags = []) throws(EventError) {
        try drag(from: point, to: [], clicks: clicks, flags: flags)
    }

    /// Presses the button, moves the mouse and releases the button at the last point.
    func drag(from start: CGPoint, to points: [CGPoint], clicks: Int = 1, flags: NSEvent.ModifierFlags = []) throws(EventError) {
        try send(mouse(.leftMouseDown, at: start, clicks: clicks, flags: flags))
        for point in points {
            try send(mouse(.leftMouseDragged, at: point, clicks: clicks, flags: flags))
        }
        try send(mouse(.leftMouseUp, at: points.last ?? start, clicks: clicks, flags: flags))
    }

    /// Does what the window does with a mouse event. It ignores them itself as long as it is not on screen.
    func send(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            pressedView = window.contentView?.superview?.hitTest(event.locationInWindow)
            if let pressedView, pressedView.acceptsFirstResponder {
                window.makeFirstResponder(pressedView)
            }
            pressedView?.mouseDown(with: event)
        case .leftMouseDragged:
            pressedView?.mouseDragged(with: event)
        case .leftMouseUp:
            pressedView?.mouseUp(with: event)
            pressedView = nil
        default:
            break
        }
    }

    /// Sends an event of a trackpad, or of a mouse wheel if there is no phase.
    func scroll(at point: CGPoint, x: Int32, y: Int32, phase: NSEvent.Phase = []) throws(EventError) {
        guard let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0,
        ) else { throw EventError() }
        // The values are different from those of AppKit.
        let phase: CGScrollPhase? =
            switch phase {
            case .began: .began
            case .changed: .changed
            case .ended: .ended
            case .cancelled: .cancelled
            case .mayBegin: .mayBegin
            default: nil
            }
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase?.rawValue ?? 0))
        let position = window.convertPoint(toScreen: view.convert(point, to: nil))
        event.location = CGPoint(x: position.x, y: (NSScreen.screens.first?.frame.maxY ?? 0) - position.y)
        // The scroll views calculate the speed with it.
        event.timestamp = DispatchTime.now().uptimeNanoseconds
        guard let event = NSEvent(cgEvent: event) else { throw EventError() }
        view.scrollWheel(with: event)
    }

    func press(_ key: TestKey, _ flags: NSEvent.ModifierFlags = []) throws(EventError) {
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: key.isFunctionKey ? flags.union([.function, .numericPad]) : flags,
            timestamp: time,
            windowNumber: window.windowNumber,
            context: nil,
            characters: key.characters,
            charactersIgnoringModifiers: key.characters,
            isARepeat: false,
            keyCode: key.code,
        ) else { throw EventError() }
        window.sendEvent(event)
    }

    // MARK: Pictures
    /// Draws what is on screen in the way the window does.
    func image(background: NSColor = .textBackgroundColor) -> TestImage {
        settle()
        let content = window.contentView ?? view
        let representation = content.bitmapImageRepForCachingDisplay(in: content.bounds)
        if let representation {
            content.cacheDisplay(in: content.bounds, to: representation)
        }
        return TestImage(
            size: content.bounds.size,
            scale: CGFloat(representation?.pixelsWide ?? 0) / max(1, content.bounds.width),
        ) { context in
            window.effectiveAppearance.performAsCurrentDrawingAppearance {
                context.setFillColor(background.cgColor)
            }
            context.fill(content.bounds)
            context.translateBy(x: 0, y: content.bounds.height)
            context.scaleBy(x: 1, y: -1)
            context.interpolationQuality = .none
            if let image = representation?.cgImage {
                context.draw(image, in: content.bounds)
            }
        }
    }
}

struct EventError: Error {}

struct TestKey {
    let characters: String
    let code: UInt16
    var isFunctionKey = false

    static let left = TestKey(characters: "\u{F702}", code: 123, isFunctionKey: true)
    static let right = TestKey(characters: "\u{F703}", code: 124, isFunctionKey: true)
    static let downArrow = TestKey(characters: "\u{F701}", code: 125, isFunctionKey: true)
    static let upArrow = TestKey(characters: "\u{F700}", code: 126, isFunctionKey: true)
    static let escape = TestKey(characters: "\u{1B}", code: 53)
    static let tab = TestKey(characters: "\t", code: 48)
    static let space = TestKey(characters: " ", code: 49)
    static let returnKey = TestKey(characters: "\r", code: 36)
}
#endif
