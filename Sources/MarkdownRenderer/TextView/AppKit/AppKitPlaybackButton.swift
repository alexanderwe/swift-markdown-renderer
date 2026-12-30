#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit

/// The button that pauses and plays an animated image. A ``PlaybackButtonPlacement`` tells it where to go and what to show.
///
/// The button does not distract from an image that is playing. It only appears when the pointer is over the image, or when the
/// user reaches it with the keyboard.
final class PlaybackButton: NSButton {
    // MARK: - Public Properties
    private(set) var isRevealed = false

    // MARK: - Private Properties
    private static let fadeDuration = 0.15

    private let changePlayback: @MainActor (PlaybackButtonPlacement) -> Void
    private var placement: PlaybackButtonPlacement?

    // MARK: - Initializers
    init(action: @escaping @MainActor (PlaybackButtonPlacement) -> Void) {
        self.changePlayback = action
        super.init(frame: .zero)
        alphaValue = 0
        bezelStyle = .glass
        borderShape = .circle
        // You never know which colors an image has. On a bright one, the symbol is hard to see on dark glass, so the glass is
        // always light.
        appearance = NSAppearance(named: .aqua)
        imagePosition = .imageOnly
        symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
            // By default, the symbol of a glass button is very pale, and the label color hardly helps.
            .applying(NSImage.SymbolConfiguration(paletteColors: [.black]))
        target = self
        self.action = #selector(press)
        // VoiceOver already offers this as an action of the image, so the button would only be in the way.
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods
    func show(_ placement: PlaybackButtonPlacement) {
        guard placement != self.placement else { return }
        if placement.state != self.placement?.state {
            image = NSImage(systemSymbolName: placement.symbolName, accessibilityDescription: nil)
            toolTip = placement.title
        }
        self.placement = placement
        frame = placement.frame
        if isRevealed { alphaValue = placement.opacity }
    }

    /// Shows the button when the user may need it, and hides it otherwise.
    ///
    /// - Parameter point: The position of the pointer in the coordinate system of the text view, or `nil` if it is not there.
    func reveal(forPointerAt point: CGPoint?) {
        guard let placement else { return }
        let isPointerOverImage = point.map(placement.imageFrame.contains) ?? false
        let isRevealed = placement.state == .stopped || isPointerOverImage || window?.firstResponder === self
        guard isRevealed != self.isRevealed else { return }
        self.isRevealed = isRevealed
        // Only the opacity changes. With `isHidden`, the user could not reach the button with the keyboard anymore.
        let opacity = isRevealed ? placement.opacity : 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fadeDuration
            animator().alphaValue = opacity
        }
    }

    override func becomeFirstResponder() -> Bool {
        defer { focusDidChange() }
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        defer { focusDidChange() }
        return super.resignFirstResponder()
    }

    /// Shows or hides the button a moment later, because the window does not know its new first responder yet.
    private func focusDidChange() {
        DispatchQueue.main.async { [weak self] in
            (self?.superview as? MarkdownTextView)?.revealPlaybackButtons()
        }
    }

    @objc
    private func press() {
        if let placement { changePlayback(placement) }
    }
}

extension MarkdownTextView {
    /// Shows the button of the image under the pointer and those of all paused images, and hides the others.
    func revealPlaybackButtons() {
        guard !playbackButtons.isEmpty else { return }
        let point = pointerLocation.map { convert($0, from: nil) }.flatMap { visibleRect.contains($0) ? $0 : nil }
        for button in playbackButtons.values { button.reveal(forPointerAt: point) }
    }
}
#endif
