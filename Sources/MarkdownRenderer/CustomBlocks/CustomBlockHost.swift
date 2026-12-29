#if !os(watchOS)
import SwiftUI

#if canImport(UIKit)
import UIKit

typealias PlatformView = UIView
private typealias HostingController = UIHostingController
#else
import AppKit

typealias PlatformView = NSView
private typealias HostingController = NSHostingController
#endif

/// Embeds the view of the app for a single block.
@MainActor
final class CustomBlockHost {
    // MARK: - Public Properties
    /// Called when the view has changed its size by itself, for example because somebody has opened a disclosure group in it.
    var didChangeSize: ((_ size: CGSize, _ width: CGFloat) -> Void)?
    /// When the view was last near the visible area, compared to other views.
    var lastUse = 0

    var isRightToLeft: Bool {
        get { controller.rootView.isRightToLeft }
        set { if newValue != isRightToLeft { controller.rootView.isRightToLeft = newValue } }
    }

    var isSelected: Bool {
        get { controller.rootView.isSelected }
        set { if newValue != isSelected { controller.rootView.isSelected = newValue } }
    }

    /// The view for assistive technologies.
    var view: PlatformView { controller.view }

    // MARK: - Private Properties
    private let controller: HostingController<CustomBlockRoot>
    /// The block the current content was created with.
    private var block: AnyHashable?
    /// The sizes of the current content by the available width.
    private var sizes: [CGFloat: CGSize] = [:]
    /// The size that the text view knows.
    private var knownSize: (size: CGSize, width: CGFloat)?

    // MARK: - Initializers
    init() {
        controller = HostingController(rootView: CustomBlockRoot())
        controller.safeAreaRegions = []
        #if canImport(UIKit)
        controller.view.backgroundColor = nil
        #else
        controller.sizingOptions = []
        #endif
        controller.rootView.didChangeSize = { [weak self] in self?.contentDidChangeSize($0) }
    }

    // MARK: - Methods

    // MARK: Content
    /// Shows a content. As long as its type stays the same, it keeps its state.
    func show(_ content: CustomBlockViews.BlockView?, environment: EnvironmentValues?) {
        // Usually only the last block of a message is different from the previous version.
        guard content == nil || content?.block != block else { return }
        block = content?.block
        sizes = [:]
        var root = controller.rootView
        root.content = content?.body ?? AnyView(EmptyView())
        root.environment = environment
        controller.rootView = root
    }

    /// Makes sure that the next content is shown, even if it was created with the same block.
    func invalidate() {
        block = nil
    }

    /// Makes sure that the next content does not inherit the state of the current one.
    func forgetState() {
        controller.rootView.identity += 1
    }

    /// The size the content chooses for a width. It cannot be wider.
    func size(fitting width: CGFloat) -> CGSize {
        if let size = sizes[width] { return size }
        // The large width that stands in for infinity would become the size of flexible views.
        let proposal = CGSize(width: width.isUnlimited ? .infinity : width, height: .infinity)
        let size = controller.sizeThatFits(in: proposal).roundedUp(maximumWidth: width)
        sizes[width] = size
        return size
    }

    private func contentDidChangeSize(_ size: CGSize) {
        guard let (known, width) = knownSize else { return }
        let size = size.roundedUp(maximumWidth: width)
        guard known != size else { return }
        sizes = [width: size]
        knownSize = (size, width)
        didChangeSize?(size, width)
    }

    // MARK: View
    /// Shows the view at a position in the text view.
    ///
    /// - Parameter frame: The whole available width, whatever the content needs of it.
    func place(at frame: CGRect, opacity: Double, in view: PlatformView) {
        knownSize = (size(fitting: frame.width), frame.width)
        attach(to: view)
        if controller.view.frame != frame { controller.view.frame = frame }
        #if canImport(UIKit)
        if controller.view.alpha != opacity { controller.view.alpha = opacity }
        #else
        if controller.view.alphaValue != opacity { controller.view.alphaValue = opacity }
        #endif
    }

    #if canImport(UIKit)
    /// The controller has to be a child of the controller that contains the text, so that the content can present others.
    private func attach(to view: UIView) {
        let parent = sequence(first: view as UIResponder) { $0.next }.lazy.compactMap { $0 as? UIViewController }.first
        guard controller.view.superview !== view || controller.parent !== parent else { return }
        detach()
        parent?.addChild(controller)
        view.addSubview(controller.view)
        controller.didMove(toParent: parent)
    }

    func detach() {
        guard controller.view.superview != nil else { return }
        controller.willMove(toParent: nil)
        controller.view.removeFromSuperview()
        controller.removeFromParent()
    }
    #else
    private func attach(to view: NSView) {
        if controller.view.superview !== view { view.addSubview(controller.view) }
    }

    func detach() {
        controller.view.removeFromSuperview()
    }
    #endif
}

extension CGSize {
    /// The size in whole points, like that of all other blocks.
    fileprivate func roundedUp(maximumWidth: CGFloat) -> CGSize {
        /// Measuring and showing the same view can give slightly different numbers.
        func rounded(_ length: CGFloat) -> CGFloat { length.isFinite ? max(0, (length - 0.01).rounded(.up)) : 0 }
        return CGSize(width: width.isFinite ? min(rounded(width), maximumWidth) : maximumWidth, height: rounded(height))
    }
}

/// The root of the views in a ``CustomBlockHost``.
private struct CustomBlockRoot: View {
    // MARK: - Public Properties
    var content = AnyView(EmptyView())
    /// Another number removes the state of the content.
    var identity = 0
    /// The environment of the ``MarkdownView``, or `nil` in an app without SwiftUI.
    var environment: EnvironmentValues?
    var isRightToLeft = false
    var isSelected = false
    var didChangeSize: @MainActor (CGSize) -> Void = { _ in }

    // MARK: - Subviews
    var body: some View {
        CustomBlockLayout {
            // Several views become a single one.
            VStack(alignment: .leading) { content }
                .id(identity)
                .onGeometryChange(for: CGSize.self, of: \.size, action: didChangeSize)
                .overlay {
                    // The highlight behind the text would be invisible.
                    if isSelected { Rectangle().fill(.tint.opacity(0.15)).allowsHitTesting(false) }
                }
        }
        .transformEnvironment(\.self) { [environment, isRightToLeft] values in
            if let environment { values = environment }
            // The text decides about the direction, and not only the language of the app.
            values.layoutDirection = isRightToLeft ? .rightToLeft : .leftToRight
            // The view can show the usual block together with something else.
            values.markdownBlockViews = CustomBlockViews()
            // These ranges belong to the text around it.
            values.markdownSelection = nil
            values.markdownHighlights = []
            values.markdownScrollTarget = nil
        }
    }
}

/// Proposes the available width to the content and lets it choose its height.
///
/// Until the text view has adopted a new size, the content stays at the top, instead of moving to the center.
private struct CustomBlockLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        // Only measuring proposes an infinite height.
        if let width = proposal.width, let height = proposal.height, height < .infinity {
            return CGSize(width: width, height: height)
        }
        let width = proposal.width.flatMap { $0 < .infinity ? $0 : nil }
        return subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}
#endif
