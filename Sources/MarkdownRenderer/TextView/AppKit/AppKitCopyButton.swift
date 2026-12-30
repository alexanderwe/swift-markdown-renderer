#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore

/// Copies the code of a block. The layout keeps a place free for it, see ``CopyButtonPlacement``.
final class CopyButton: NSButton {
    // MARK: - Public Properties
    /// Whether there is a checkmark at the moment, because the code was copied.
    private(set) var isConfirming = false {
        didSet { showSymbol() }
    }

    // MARK: - Private Properties
    private let copyCode: @MainActor () -> Void
    private var placement: CopyButtonPlacement?
    private var confirmation: Task<Void, Never>?

    // MARK: - Initializers
    init(action: @escaping @MainActor () -> Void) {
        self.copyCode = action
        super.init(frame: .zero)
        bezelStyle = .accessoryBar
        showsBorderOnlyWhileMouseInside = true
        imagePosition = .imageOnly
        toolTip = String(localized: "Copy Code", bundle: .module)
        target = self
        self.action = #selector(press)
        // ``CopyAccessibilityElement`` describes it, also while it is not on screen.
        setAccessibilityElement(false)
        showSymbol()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods
    func show(_ placement: CopyButtonPlacement) {
        guard placement != self.placement else { return }
        if placement.pointSize != self.placement?.pointSize || placement.color != self.placement?.color {
            // A button with a border ignores its tint.
            symbolConfiguration = NSImage.SymbolConfiguration(pointSize: placement.pointSize, weight: .regular)
                .applying(NSImage.SymbolConfiguration(paletteColors: [placement.color]))
        }
        self.placement = placement
        frame = placement.frame
        alphaValue = placement.opacity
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
        let name = isConfirming ? "checkmark" : "document.on.document"
        image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
    }

    @objc
    private func press() {
        copyCode()
    }
}

extension MarkdownTextView {
    func write(_ code: String) {
        pasteboard.clearContents()
        pasteboard.setString(code, forType: .string)
    }
}
#endif
