#if !os(watchOS) && !os(tvOS)
import Accessibility
import MarkdownRendererCore
import SwiftUI
#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#else
import UIKit
#endif

/// The place for a button in the layout, and how it looks there.
struct CopyButtonPlacement: Equatable {
    let block: MarkdownBlock.ID
    let frame: CGRect
    let color: PlatformColor
    let pointSize: CGFloat
    /// Less than 1 while the code is appearing.
    let opacity: Double
}

extension DocumentLayout {
    func copyButtons(in area: CGRect, reveals: [Reveal] = []) -> [CopyButtonPlacement] {
        guard let style else { return [] }
        return decorations.prefix { $0.frame.minY <= area.maxY }.compactMap { decoration in
            guard decoration.frame.maxY >= area.minY, case let .copyButton(block, color) = decoration.kind else { return nil }
            return CopyButtonPlacement(
                block: block,
                frame: decoration.frame,
                color: PlatformColor(color),
                pointSize: CodeBlockMetrics.headerFont(for: style.style).pointSize,
                opacity: reveals.appearance(ofSegmentAt: decoration.textOffset).opacity,
            )
        }
    }

    /// The place for the button of a block, or `nil` if it has none.
    func copyButtonFrame(for block: MarkdownBlock.ID) -> CGRect? {
        decorations.first { if case .copyButton(block, _) = $0.kind { true } else { false } }?.frame
    }
}

/// The buttons that copy code blocks.
extension MarkdownTextView {
    // MARK: - Public Properties
    /// How long a button shows that the code was copied.
    static let copyConfirmationDuration = Duration.seconds(2)

    // MARK: - Methods
    /// Shows the buttons in an area. Unlike everything else, they are views, so all others are removed.
    func updateCopyButtons(in area: CGRect, reveals: [Reveal]) {
        let placements = controller.layout.copyButtons(in: area, reveals: reveals)
        guard !placements.isEmpty || !copyButtons.isEmpty else { return }
        var unused = copyButtons
        copyButtons = [:]
        for placement in placements {
            let button = unused.removeValue(forKey: placement.block) ?? makeCopyButton(for: placement.block)
            button.show(placement)
            copyButtons[placement.block] = button
        }
        for button in unused.values { button.removeFromSuperview() }
    }

    private func makeCopyButton(for block: MarkdownBlock.ID) -> CopyButton {
        let button = CopyButton { [weak self] in self?.copyCode(of: block) }
        addSubview(button)
        return button
    }

    /// Copies all of the code that has been received so far.
    func copyCode(of block: MarkdownBlock.ID) {
        write(document.code(of: block))
        copyButtons[block]?.confirm()
        AccessibilityNotification.Announcement(String(localized: "Copied", bundle: .module)).post()
    }
}
#endif
