import MarkdownRenderer
import SwiftUI

private let introduction = """
# MarkdownTextView

This is the view for apps without SwiftUI. It has the *same* features:

- Auto Layout determines its height
- A delegate decides about [links](https://example.com) and adds a command to the menu for selected text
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
    // MARK: - Private Properties
    private let textView = MarkdownTextView()
    private var parser = MarkdownIncrementalParser()
    private var paragraphCount = 0
    #if !os(tvOS)
    private lazy var findInteraction = UIFindInteraction(sessionDelegate: self)
    private var visibleHeight: CGFloat = 0
    #endif
    #if os(iOS)
    private var bottomConstraint: NSLayoutConstraint?
    #endif
    private let scrollView = UIScrollView()

    // MARK: - Methods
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
        #if !os(tvOS)
        let findAction = UIAction(title: "Find in Text") { [weak self] _ in self?.find(nil) }
        stack.addArrangedSubview(UIButton(configuration: .bordered(), primaryAction: findAction))
        view.addInteraction(findInteraction)
        #endif
        stack.translatesAutoresizingMaskIntoConstraints = false

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)
        view.addSubview(scrollView)
        let bottom = scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        #if os(iOS)
        bottomConstraint = bottom
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillChangeFrame),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil,
        )
        #endif
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottom,
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: view.readableContentGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.readableContentGuide.trailingAnchor),
        ])
    }

    #if os(iOS)
    /// Ends the scroll view above the keyboard and the find bar, which would cover the matches at the end.
    ///
    /// The `keyboardLayoutGuide` is too low when the keyboard returns while the find bar is visible (iOS 27.3).
    @objc
    private func keyboardWillChangeFrame(_ notification: Notification) {
        guard let screen = notification.object as? UIScreen,
              let screenFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
        else { return }
        let frame = view.convert(screenFrame, from: screen.coordinateSpace)
        // A keyboard that floats does not reach the bottom. The numbers are not exact.
        let isAtBottom = frame.maxY > view.bounds.maxY - 1
        bottomConstraint?.constant = isAtBottom ? min(0, frame.minY - view.bounds.maxY) : 0
        view.layoutIfNeeded()
    }
    #endif

    private func appendParagraph() {
        paragraphCount += 1
        parser.append("\nParagraph \(paragraphCount) was appended with **an animation**.\n")
        textView.setDocument(parser.document, animated: true)
        #if !os(tvOS)
        (findInteraction.activeFindSession as? TextFindSession)?.update()
        #endif
    }

    private func appendQuote(_ text: String) {
        parser.append("\n\(text.asQuote)\n")
        textView.setDocument(parser.document, animated: true)
    }
}

#if !os(tvOS)
/// The system find bar, which also reacts to the shortcuts ⌘F, ⌘G and ⇧⌘G.
extension TextViewController: UIFindInteractionDelegate {
    // MARK: - Public Properties
    override var canBecomeFirstResponder: Bool { true }

    // MARK: - Methods
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Only then do the shortcuts arrive here.
        becomeFirstResponder()
    }

    /// The keyboard can appear after a match, for example if somebody returns to the search field.
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let height = scrollView.bounds.height
        if height < visibleHeight {
            (findInteraction.activeFindSession as? TextFindSession)?.scrollToCurrentMatch()
        }
        visibleHeight = height
    }

    override func find(_: Any?) {
        findInteraction.presentFindNavigator(showingReplace: false)
    }

    override func findNext(_: Any?) {
        findInteraction.findNext()
    }

    override func findPrevious(_: Any?) {
        findInteraction.findPrevious()
    }

    func findInteraction(_ interaction: UIFindInteraction, sessionFor _: UIView) -> UIFindSession? {
        TextFindSession(textView: textView, interaction: interaction)
    }

    func findInteraction(_: UIFindInteraction, didEnd _: UIFindSession) {
        textView.highlights = []
    }
}
#endif

extension TextViewController: MarkdownTextViewDelegate {
    func markdownTextView(_: MarkdownTextView, shouldOpen url: URL) -> Bool {
        let alert = UIAlertController(title: "Open this link?", message: url.absoluteString, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Open", style: .default) { _ in UIApplication.shared.open(url) })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
        return false
    }

    #if !os(tvOS)
    func markdownTextView(
        _ textView: MarkdownTextView,
        editMenuForTextIn range: NSRange,
        suggestedActions: [UIMenuElement],
    ) -> UIMenu? {
        let text = textView.document.plainText(in: range)
        let quote = UIAction(title: "Quote", image: UIImage(systemName: "text.quote")) { [weak self] _ in
            self?.appendQuote(text)
        }
        return UIMenu(children: [quote] + suggestedActions)
    }
    #endif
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

    // MARK: - Private Properties
    private let textView = MarkdownTextView()
    private var parser = MarkdownIncrementalParser()
    private var paragraphCount = 0

    // MARK: - Methods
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

    @objc
    private func quoteSelection() {
        guard let range = textView.selectedRange else { return }
        parser.append("\n\(textView.document.plainText(in: range).asQuote)\n")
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

    func markdownTextView(_ textView: MarkdownTextView, menu: NSMenu, for _: NSEvent, at _: Int) -> NSMenu? {
        guard textView.selectedRange != nil else { return menu }
        let quote = NSMenuItem(title: "Quote", action: #selector(quoteSelection), keyEquivalent: "")
        quote.image = NSImage(systemSymbolName: "text.quote", accessibilityDescription: nil)
        quote.target = self
        menu.insertItem(quote, at: 0)
        menu.insertItem(.separator(), at: 1)
        return menu
    }
}
#endif

extension String {
    /// The text as a block quote in Markdown.
    fileprivate var asQuote: String {
        split(separator: "\n", omittingEmptySubsequences: false).map { "> \($0)" }.joined(separator: "\n")
    }
}
