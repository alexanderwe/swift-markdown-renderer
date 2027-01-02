#if canImport(UIKit) && !os(watchOS)
import SwiftUI
import UIKit

/// Shows the preview of an app next to a context menu, in the size of its content.
///
/// The content can change while the menu is open, for example when something has been loaded. A `UIHostingController` can also
/// follow the size of its content, but it only asks for the ideal one. That is a single line for a text, and the original size
/// for an image.
final class UIKitPreviewController: UIHostingController<UIKitPreviewController.Content> {
    /// The preview with the environment of the text.
    struct Content: View {
        // MARK: - Public Properties
        let preview: AnyView
        let environment: EnvironmentValues?
        let availableSize: CGSize
        let model: Model

        // MARK: - Subviews
        var body: some View {
            FittingLayout(availableSize: availableSize, model: model) {
                preview.transformEnvironment(\.self) { [environment] values in
                    if let environment { values = environment }
                }
            }
            .scaleEffect(model.scale)
            #if os(tvOS)
            // Unlike on iOS, the view has no background, and the text behind it would shine through.
            .background(.regularMaterial)
            #endif
        }
    }

    /// Connects the content with the controller.
    @MainActor
    @Observable
    final class Model {
        // MARK: - Public Properties
        /// Is less than 1 if the system does not have enough space for the preview.
        var scale: CGFloat = 1
        @ObservationIgnored var didChangeSize: ((CGSize) -> Void)?
    }

    /// Finds out how large the content would like to be, whatever the current size of the preview is.
    private struct FittingLayout: Layout {
        // MARK: - Public Properties
        let availableSize: CGSize
        let model: Model

        // MARK: - Methods
        func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
            fittingSize(of: subviews)
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
            for subview in subviews {
                subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
            }
            let size = fittingSize(of: subviews)
            // The size of a view controller must not change while SwiftUI lays out its views.
            Task { @MainActor [model] in model.didChangeSize?(size) }
        }

        private func fittingSize(of subviews: Subviews) -> CGSize {
            subviews.map { $0.sizeThatFits(ProposedViewSize(availableSize)) }.reduce(.zero) { size, other in
                CGSize(width: max(size.width, other.width), height: max(size.height, other.height))
            }
        }
    }

    // MARK: - Public Properties
    var scale: CGFloat { model.scale }

    // MARK: - Private Properties
    private let model = Model()

    // MARK: - Initializers
    /// Returns `nil` if the preview is empty.
    init?(_ preview: AnyView, environment: EnvironmentValues?, availableSize: CGSize) {
        super.init(rootView: Content(preview: preview, environment: environment, availableSize: availableSize, model: model))
        let size = sizeThatFits(in: availableSize)
        guard size.width >= 1, size.height >= 1 else { return nil }
        preferredContentSize = size
        model.didChangeSize = { [weak self] size in
            guard let self, size.width >= 1, size.height >= 1, size != preferredContentSize else { return }
            preferredContentSize = size
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not available")
    }

    // MARK: - Methods
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let (size, needed) = (view.bounds.size, preferredContentSize)
        // The system keeps the proportions when it makes a preview smaller.
        let scale = min(1, size.width / needed.width, size.height / needed.height)
        if scale > 0, scale != model.scale { model.scale = scale }
    }
}
#endif
