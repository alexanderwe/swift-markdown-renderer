# Adding commands to the selection menu

Let people quote, mark or translate the text they have selected.

## Overview

When people select text, a menu with commands of the system appears, such as Copy and Look Up. Add your own next to them:

```swift
MarkdownView(message.text)
    .markdownEditMenu { selection in
        MarkdownMenuButton("Quote", systemImage: "text.quote") {
            draft.quote(selection.text)
        }
    }
```

A ``MarkdownMenuButton`` is created like a `Button`, and a ``MarkdownMenu`` is a submenu. They are not views, because iOS cannot show SwiftUI views in this menu.

The closure is called whenever the menu opens. The commands can therefore depend on the selection and on the state of the app:

```swift
.markdownEditMenu { selection in
    if highlights.contains(selection.range) {
        MarkdownMenuButton("Remove Highlight", systemImage: "eraser", role: .destructive) {
            highlights.removeAll { $0 == selection.range }
        }
    } else {
        MarkdownMenuButton("Highlight", systemImage: "highlighter") {
            highlights.append(selection.range)
        }
    }
    MarkdownMenu("Rewrite", systemImage: "wand.and.sparkles") {
        for tone in Tone.allCases {
            MarkdownMenuButton(tone.name) { rewrite(selection.text, tone) }
                .disabled(!assistant.isAvailable)
        }
    }
}
```

On an iPhone, there is only room for one or two of your commands before people have to open the rest of the menu. Put the most important one first and choose short titles. The images only appear when the whole menu is open, and macOS 27 usually hides them.

### Use the Markdown of the selection

``MarkdownTextSelection/text`` is what people get when they copy the text. To keep the formatting, find the part of the source:

```swift
let source = selection.document.source.utf8
let range = selection.document.sourceRange(forTextRange: selection.range)
let start = source.index(source.startIndex, offsetBy: range.lowerBound)
let end = source.index(source.startIndex, offsetBy: range.upperBound)
let markdown = String(selection.document.source[start ..< end])
```

### Change the whole menu in UIKit and AppKit

The delegate of a ``MarkdownTextView`` gets the complete menu, so it can also remove and reorder commands. In UIKit, the method works like the one of a `UITextViewDelegate`:

```swift
func markdownTextView(
    _ textView: MarkdownTextView,
    editMenuForTextIn range: NSRange,
    suggestedActions: [UIMenuElement],
) -> UIMenu? {
    let text = textView.document.copyText(in: range)
    let quote = UIAction(title: "Quote", image: UIImage(systemName: "text.quote")) { [weak self] _ in
        self?.quote(text)
    }
    return UIMenu(children: [quote] + suggestedActions)
}
```

In AppKit, it works like the one of an `NSTextViewDelegate`:

```swift
func markdownTextView(
    _ textView: MarkdownTextView,
    menu: NSMenu,
    for event: NSEvent,
    at characterIndex: Int,
) -> NSMenu? {
    guard textView.selectedRange != nil else { return menu }
    let quote = NSMenuItem(title: "Quote", action: #selector(quoteSelection), keyEquivalent: "")
    quote.target = self
    menu.insertItem(quote, at: 0)
    return menu
}
```

### Consider people who use VoiceOver

On iOS, VoiceOver moves from paragraph to paragraph instead of selecting text. It offers your commands as actions of each paragraph and table cell, and calls your code with the whole text of it. Therefore use the text and the range you get, and not the current selection of the view. On macOS, VoiceOver opens the same menu as a click.

## Topics

### Creating a menu

- ``MarkdownMenuButton``
- ``MarkdownMenu``
- ``MarkdownTextSelection``
- ``MarkdownMenuBuilder``
- ``MarkdownMenuContent``
