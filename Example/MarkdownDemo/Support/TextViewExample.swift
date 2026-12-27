import MarkdownRenderer
import SwiftUI

private let introduction = """
# MarkdownTextView

This is the view for apps without SwiftUI. It has the *same* features:

- Auto Layout determines its height
- A delegate decides about [links](https://example.com)
- `setDocument(_:animated:)` shows new text with an animation

"""

#if canImport(UIKit)
import UIKit

/// A `MarkdownTextView` in a view controller, without any SwiftUI.
struct TextViewExample: UIViewControllerRepresentable {
    func makeUIViewController(context _: Context) -> TextViewController {
        TextViewController()
    }

    func updateUIViewController(_: TextViewController, context _: Context) {}
}

final class TextViewController: UIViewController {
    private let textView = MarkdownTextView()
    private var parser = MarkdownIncrementalParser()
    private var paragraphCount = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        parser.append(introduction)
        textView.document = parser.document
        textView.theme.headings.color = .indigo
        textView.streamingAnimation = RiseMarkdownStreamingAnimation()
        textView.delegate = self

        let action = UIAction(title: "Append a Paragraph") { [weak self] _ in self?.appendParagraph() }
        let button = UIButton(configuration: .bordered(), primaryAction: action)
        let stack = UIStackView(arrangedSubviews: [textView, button])
        stack.axis = .vertical
        stack.spacing = 20
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false

        let scrollView = UIScrollView(frame: view.bounds)
        scrollView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scrollView.addSubview(stack)
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: view.readableContentGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.readableContentGuide.trailingAnchor),
        ])
    }

    private func appendParagraph() {
        paragraphCount += 1
        parser.append("\nParagraph \(paragraphCount) was appended with **an animation**.\n")
        textView.setDocument(parser.document, animated: true)
    }
}

extension TextViewController: MarkdownTextViewDelegate {
    func markdownTextView(_: MarkdownTextView, shouldOpen url: URL) -> Bool {
        let alert = UIAlertController(title: "Open this link?", message: url.absoluteString, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Open", style: .default) { _ in UIApplication.shared.open(url) })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
        return false
    }
}
#else
import AppKit

/// A `MarkdownTextView` in a view controller, without any SwiftUI.
struct TextViewExample: NSViewControllerRepresentable {
    func makeNSViewController(context _: Context) -> TextViewController {
        TextViewController()
    }

    func updateNSViewController(_: TextViewController, context _: Context) {}
}

final class TextViewController: NSViewController {
    /// Starts at the top instead of the bottom.
    private final class FlippedView: NSView {
        override var isFlipped: Bool { true }
    }

    private let textView = MarkdownTextView()
    private var parser = MarkdownIncrementalParser()
    private var paragraphCount = 0

    override func loadView() {
        parser.append(introduction)
        textView.document = parser.document
        textView.theme.headings.color = .indigo
        textView.streamingAnimation = RiseMarkdownStreamingAnimation()
        textView.delegate = self

        let button = NSButton(title: "Append a Paragraph", target: self, action: #selector(appendParagraph))
        let content = FlippedView()
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.documentView = content
        for view in [textView, button, content] {
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        content.addSubview(textView)
        content.addSubview(button)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
            content.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            content.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            textView.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            textView.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            textView.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            button.topAnchor.constraint(equalTo: textView.bottomAnchor, constant: 20),
            button.leadingAnchor.constraint(equalTo: textView.leadingAnchor),
            button.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
        ])
        view = scrollView
    }

    @objc
    private func appendParagraph() {
        paragraphCount += 1
        parser.append("\nParagraph \(paragraphCount) was appended with **an animation**.\n")
        textView.setDocument(parser.document, animated: true)
    }
}

extension TextViewController: MarkdownTextViewDelegate {
    func markdownTextView(_: MarkdownTextView, shouldOpen url: URL) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Open this link?"
        alert.informativeText = url.absoluteString
        alert.addButton(withTitle: "Open")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }
}
#endif
