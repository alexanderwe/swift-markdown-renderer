#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import MarkdownRendererCore
import UIKit

/// Copies the code of a block. The layout keeps a place free for it, see ``CopyButtonPlacement``.
final class CopyButton: UIButton {
    // MARK: - Public Properties
    /// Whether there is a checkmark at the moment, because the code was copied.
    private(set) var isConfirming = false {
        didSet { showSymbol() }
    }

    // MARK: - Private Properties
    private static let minimumTouchLength: CGFloat = 44

    private var placement: CopyButtonPlacement?
    private var confirmation: Task<Void, Never>?

    // MARK: - Initializers
    init(action: @escaping @MainActor () -> Void) {
        super.init(frame: .zero)
        var configuration = UIButton.Configuration.plain()
        configuration.contentInsets = .zero
        configuration.symbolContentTransition = UISymbolContentTransition(.replace)
        self.configuration = configuration
        showSymbol()
        isPointerInteractionEnabled = true
        // ``UIKitCopyElement`` describes it, even while it is not on screen.
        isAccessibilityElement = false
        addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods
    func show(_ placement: CopyButtonPlacement) {
        guard placement != self.placement else { return }
        if placement.pointSize != self.placement?.pointSize || placement.color != self.placement?.color {
            configuration?.baseForegroundColor = placement.color
            configuration?.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(
                pointSize: placement.pointSize,
                weight: .regular,
                scale: .medium,
            )
        }
        self.placement = placement
        frame = placement.frame
        alpha = placement.opacity
    }

    /// Shows a checkmark for a moment.
    func confirm() {
        isConfirming = true
        confirmation?.cancel()
        confirmation = Task { [weak self] in
            guard await (try? Task.sleep(for: MarkdownTextView.copyConfirmationDuration)) != nil else { return }
            self?.isConfirming = false
        }
    }

    private func showSymbol() {
        configuration?.image = UIImage(systemName: isConfirming ? "checkmark" : "document.on.document")
    }

    /// VoiceOver looks for the element under a finger, and this view lies above it.
    override func accessibilityHitTest(_ point: CGPoint, event: UIEvent?) -> Any? {
        guard self.point(inside: point, with: event), let placement else { return nil }
        return (superview as? MarkdownTextView)?.accessibilityTree.copyElement(for: placement.block)
    }

    /// The header can be too low for a finger.
    override func point(inside point: CGPoint, with _: UIEvent?) -> Bool {
        bounds.insetBy(
            dx: min(0, (bounds.width - Self.minimumTouchLength) / 2),
            dy: min(0, (bounds.height - Self.minimumTouchLength) / 2),
        )
        .contains(point)
    }
}

extension MarkdownTextView {
    func write(_ code: String) {
        pasteboard.string = code
    }
}
#endif
