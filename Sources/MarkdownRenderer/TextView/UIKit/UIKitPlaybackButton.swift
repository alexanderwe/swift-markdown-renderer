#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import UIKit

/// The button that pauses and plays an animated image. A ``PlaybackButtonPlacement`` tells it where to go and what to show.
final class PlaybackButton: UIButton {
    // MARK: - Private Properties
    private static let minimumTouchLength: CGFloat = 44

    private var placement: PlaybackButtonPlacement?

    private static var baseConfiguration: UIButton.Configuration {
        #if os(visionOS)
        // Buttons have no Liquid Glass here, so this one is a dark circle. You never know which colors an image has, so the
        // button brings its own colors, which work everywhere.
        var configuration = UIButton.Configuration.filled()
        configuration.baseBackgroundColor = UIColor.black.withAlphaComponent(0.6)
        configuration.baseForegroundColor = .white
        // Keeps the circle visible on a black image.
        configuration.background.strokeColor = UIColor.white.withAlphaComponent(0.35)
        configuration.background.strokeWidth = 1
        return configuration
        #else
        return .glass()
        #endif
    }

    // MARK: - Initializers
    init(action: @escaping @MainActor (PlaybackButtonPlacement) -> Void) {
        super.init(frame: .zero)
        var configuration = Self.baseConfiguration
        configuration.cornerStyle = .capsule
        configuration.contentInsets = .zero
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        configuration.symbolContentTransition = UISymbolContentTransition(.replace)
        self.configuration = configuration
        #if !os(visionOS)
        // You never know which colors an image has. On a bright one, the symbol is hard to see on dark glass, so the glass is
        // always light.
        overrideUserInterfaceStyle = .light
        #endif
        isPointerInteractionEnabled = true
        // VoiceOver already offers this as an action of the image, so the button would only be in the way.
        isAccessibilityElement = false
        addAction(UIAction { [weak self] _ in
            if let placement = self?.placement { action(placement) }
        }, for: .primaryActionTriggered)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods
    func show(_ placement: PlaybackButtonPlacement) {
        guard placement != self.placement else { return }
        if placement.state != self.placement?.state {
            configuration?.image = UIImage(systemName: placement.symbolName)
        }
        self.placement = placement
        frame = placement.frame
        alpha = placement.opacity
    }

    /// The button covers a part of the image. If the user puts a finger there, VoiceOver should still find the image.
    override func accessibilityHitTest(_ point: CGPoint, event: UIEvent?) -> Any? {
        guard self.point(inside: point, with: event), let textView = superview as? MarkdownTextView,
              let id = textView.playbackButtons.first(where: { $0.value === self })?.key else { return nil }
        return textView.accessibilityTree.imageElement(for: id)
    }

    override func point(inside point: CGPoint, with _: UIEvent?) -> Bool {
        bounds.insetBy(
            dx: min(0, (bounds.width - Self.minimumTouchLength) / 2),
            dy: min(0, (bounds.height - Self.minimumTouchLength) / 2),
        )
        .contains(point)
    }
}
#endif
