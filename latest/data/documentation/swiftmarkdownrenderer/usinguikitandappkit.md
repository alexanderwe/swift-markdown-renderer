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

Show Markdown in a view hierarchy without SwiftUI.

## Overview

[`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) is a `UIView` or an `NSView` with the same features as [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView). It has an intrinsic height for the width it gets, so constraints for its position and width are enough. It does not scroll, so put long documents into a scroll view.

```swift
let textView = MarkdownTextView(frame: .zero)
textView.document = MarkdownDocument(parsing: "# Title\n\nSome *text*.")
textView.tableStyle = .grid
textView.imageLoader = nil
```

### Follow the selection and links

[`selectedRange`](/documentation/MarkdownRenderer/MarkdownTextView/selectedRange) counts UTF-16 code units in the text on screen, which is `document.text` and not the source.

```swift
final class NoteController: MarkdownTextViewDelegate {
    func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool {
        url.scheme == "https"
    }

    func markdownTextViewDidChangeSelection(_ textView: MarkdownTextView) {
        guard let range = textView.selectedRange else { return }
        show(quote: textView.document.copyText(in: range))
    }

    private func show(quote: String) {}
}
```

### Change the menu for selected text

Set [`removedMenuCommands`](/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands) to remove commands of the system, such as Share. The delegate can add commands, with a method like the one of a `UITextViewDelegate` or an `NSTextViewDelegate`. <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ExtendingTheSelectionMenu> shows both.

### Highlight text

Set [`highlights`](/documentation/MarkdownRenderer/MarkdownTextView/highlights) to mark ranges of the same text, and call [`scrollRangeToVisible(_:)`](/documentation/MarkdownRenderer/MarkdownTextView/scrollRangeToVisible(_:)) to show one of them. <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingText> explains how to use them for a search.

### Show text while it arrives

Set each document of a [`MarkdownStream`](/documentation/MarkdownRenderer/MarkdownStream) with an animation:

```swift
for await document in Observations({ stream.document }) {
    textView.setDocument(document, animated: true)
}
```