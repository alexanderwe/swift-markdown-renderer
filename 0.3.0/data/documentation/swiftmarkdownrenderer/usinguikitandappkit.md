<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/UsingUIKitAndAppKit",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Using UIKit and AppKit"
}
-->

# Using UIKit and AppKit

Add Markdown to your view hierarchy without SwiftUI.

## Overview

[`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) is a `UIView` or an `NSView` with the same features as [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView). It has an intrinsic height for its width, so you only need constraints for its position and width. It doesn’t scroll, so put long documents into a scroll view.

```swift
let textView = MarkdownTextView(frame: .zero)
textView.document = MarkdownDocument(parsing: "# Title\n\nSome *text*.")
textView.tableStyle = .grid
// Without a loader, you see the alternative text of an image.
textView.imageLoader = MarkdownRemoteImageLoader()
```

Before you load images in a text from other people or from a language model, read <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingUntrustedText>.

### Respond to links and selection changes

Links do nothing until you allow them, because a text can contain links to anything. Implement a [`MarkdownTextViewDelegate`](/documentation/MarkdownRenderer/MarkdownTextViewDelegate) to decide which ones to open, and to find out when the selection changes. [`selectedRange`](/documentation/MarkdownRenderer/MarkdownTextView/selectedRange) counts UTF-16 code units in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), which is the text on screen and not the source.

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

Your delegate can also provide a context menu for parts of a text, such as a link or an image, and do something of its own when someone taps them, for example show an image in full size. <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/AddingMenusAndActions> contains examples for both frameworks.

### Change the selection menu

To remove system commands such as Share, set [`removedMenuCommands`](/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands). To add your own commands, implement the menu method of your delegate, which works like the one in `UITextViewDelegate` or `NSTextViewDelegate`. <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ExtendingTheSelectionMenu> shows both.

### Highlight text

Set [`highlights`](/documentation/MarkdownRenderer/MarkdownTextView/highlights) to mark ranges of the text, and call [`scrollRangeToVisible(_:animated:)`](/documentation/MarkdownRenderer/MarkdownTextView/scrollRangeToVisible(_:animated:)) to scroll to one of them. To build a search with them, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingText>.

### Show text while it arrives

Observe a [`MarkdownStream`](/documentation/MarkdownRenderer/MarkdownStream) and pass each new document to [`setDocument(_:animated:)`](/documentation/MarkdownRenderer/MarkdownTextView/setDocument(_:animated:)):

```swift
for await document in Observations({ stream.document }) {
    textView.setDocument(document, animated: true)
}
```