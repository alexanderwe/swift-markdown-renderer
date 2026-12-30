#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import UIKit
@testable import MarkdownRenderer

/// A text view in a scroll view in a window, like in an app.
@MainActor
final class HostedTextView {
    // MARK: - Public Properties
    let window = UIWindow.withoutScene()
    let scrollView: UIScrollView
    let textView: MarkdownTextView

    // MARK: - Initializers
    init(
        _ source: String,
        in scrollView: UIScrollView = UIScrollView(),
        controller: DocumentController = DocumentController(),
    ) {
        self.scrollView = scrollView
        self.textView = MarkdownTextView(frame: .zero, controller: controller)
        scrollView.frame = CGRect(x: 0, y: 0, width: 400, height: 600)
        window.frame = scrollView.frame
        textView.document = MarkdownDocument(parsing: source)
        scrollView.contentInsetAdjustmentBehavior = .never
        textView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(textView)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            textView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            textView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
        ])
        window.rootViewController = UIViewController()
        window.rootViewController?.view.addSubview(scrollView)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    // MARK: - Methods
    /// Lets a part of the document appear, as if somebody had scrolled there.
    func scroll(to y: CGFloat) {
        scrollView.contentOffset.y = y
        window.layoutIfNeeded()
    }

    func wait(until condition: () -> Bool) async {
        for _ in 0 ..< 500 where !condition() {
            try? await Task.sleep(for: .milliseconds(10))
            window.layoutIfNeeded()
        }
    }
}

extension UIWindow {
    /// The tests run without an app, so there is no scene that a window could belong to.
    static func withoutScene() -> UIWindow {
        (SceneIndependentWindow() as any WindowProvider).makeWindow()
    }
}

/// Calling a deprecated function through a protocol does not cause a warning.
@MainActor
private protocol WindowProvider {
    func makeWindow() -> UIWindow
}

private struct SceneIndependentWindow: WindowProvider {
    @available(*, deprecated)
    func makeWindow() -> UIWindow { UIWindow(frame: .zero) }
}

/// Counts the events of a text view.
final class RecordingDelegate: MarkdownTextViewDelegate {
    // MARK: - Public Properties
    var selectionChanges: [NSRange?] = []
    var urls: [URL] = []

    // MARK: - Methods
    func markdownTextView(_: MarkdownTextView, shouldOpen url: URL) -> Bool {
        urls.append(url)
        return false
    }

    func markdownTextViewDidChangeSelection(_ textView: MarkdownTextView) {
        selectionChanges.append(textView.selectedRange)
    }
}
#endif
