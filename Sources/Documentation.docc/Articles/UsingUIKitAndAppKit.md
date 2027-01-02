# Using UIKit and AppKit

Add Markdown to your view hierarchy without SwiftUI.

## Overview

``/MarkdownRenderer/MarkdownTextView`` is a `UIView` or an `NSView` with the same features as ``/MarkdownRenderer/MarkdownView``. It has an intrinsic height for its width, so you only need constraints for its position and width. It doesn't scroll, so put long documents into a scroll view.

```swift
let textView = MarkdownTextView(frame: .zero)
textView.document = MarkdownDocument(parsing: "# Title\n\nSome *text*.")
textView.tableStyle = .grid
// Without a loader, you see the alternative text of an image.
textView.imageLoader = MarkdownRemoteImageLoader()
```

Before you load images in a text from other people or from a language model, read <doc:ShowingUntrustedText>.

### Respond to links and selection changes

Links do nothing until you allow them, because a text can contain links to anything. Implement a ``/MarkdownRenderer/MarkdownTextViewDelegate`` to decide which ones to open, and to find out when the selection changes. ``/MarkdownRenderer/MarkdownTextView/selectedRange`` counts UTF-16 code units in ``/MarkdownRendererCore/MarkdownDocument/text``, which is the text on screen and not the source.

```swift
final class NoteController: MarkdownTextViewDelegate {
    func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool {
        url.scheme == "https"
    }

    func markdownTextViewDidChangeSelection(_ textView: MarkdownTextView) {
        guard let range = textView.selectedRange else { return }
        show(quote: textView.document.plainText(in: range))
    }

    private func show(quote: String) {}
}
```

### Add menus and actions to parts of a text

Your delegate can also provide a context menu for parts of a text, such as a link or an image, and do something of its own when someone taps them, for example show an image in full size. <doc:AddingMenusAndActions> contains examples for both frameworks.

### Change the selection menu

To remove system commands such as Share, set ``/MarkdownRenderer/MarkdownTextView/removedMenuCommands``. To add your own commands, implement the menu method of your delegate, which works like the one in `UITextViewDelegate` or `NSTextViewDelegate`. <doc:ExtendingTheSelectionMenu> shows both.

### Highlight text

Set ``/MarkdownRenderer/MarkdownTextView/highlights`` to mark ranges of the text, and call ``/MarkdownRenderer/MarkdownTextView/scrollRangeToVisible(_:animated:)`` to scroll to one of them. To build a search with them, see <doc:HighlightingText>.

### Show text while it arrives

Observe a ``/MarkdownRenderer/MarkdownStream`` and pass each new document to ``/MarkdownRenderer/MarkdownTextView/setDocument(_:animated:)``:

```swift
for await document in Observations({ stream.document }) {
    textView.setDocument(document, animated: true)
}
```
