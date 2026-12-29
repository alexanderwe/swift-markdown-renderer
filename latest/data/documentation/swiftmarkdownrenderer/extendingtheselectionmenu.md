<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/ExtendingTheSelectionMenu",
  "metadataVersion" : "0.1.0",
  "role" : "collectionGroup",
  "title" : "Changing the selection menu"
}
-->

# Changing the selection menu

Let people quote, mark or translate the text they have selected, and remove commands they do not need.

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

A [`MarkdownMenuButton`](/documentation/MarkdownRenderer/MarkdownMenuButton) is created like a `Button`, and a [`MarkdownMenu`](/documentation/MarkdownRenderer/MarkdownMenu) is a submenu. They are not views, because iOS cannot show SwiftUI views in this menu.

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

### Remove commands of the system

If a command does not fit your app, or if you have a better one, remove it:

```swift
MarkdownView(message.text)
    .markdownEditMenu { selection in
        MarkdownMenuButton("Translate", systemImage: "translate") { translate(selection.text) }
    }
    .markdownEditMenuRemoveCommands(.lookUp)
```

In UIKit and AppKit, set [`removedMenuCommands`](/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands) instead. These commands exist:

|                                                                                                                       |iOS, iPadOS, visionOS                            |macOS                                         |
|-----------------------------------------------------------------------------------------------------------------------|-------------------------------------------------|----------------------------------------------|
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/copy``        |Copy                                             |Copy                                          |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/selectAll``   |Select All                                       |–                                             |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/lookUp``      |Look Up, Translate and Search Web                |Look Up                                       |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/share``       |Share                                            |Share                                         |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/writingTools``|Writing Tools, on devices with Apple Intelligence|Writing Tools, on Macs with Apple Intelligence|

Look Up, Translate and Search Web can only be removed together, because the system does not offer a way to tell them apart. The commands for a link stay, and so do those that people have turned on in the accessibility settings, such as Speak.

This only changes the menu. People can still copy the text with the keyboard or drag it to another app. If they should not be able to do that, turn off the selection with [`markdownTextSelection(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownTextSelection(_:)).

### Use the Markdown of the selection

[`text`](/documentation/MarkdownRenderer/MarkdownTextSelection/text) is what people get when they copy the text. To keep the formatting, find the part of the source:

```swift
let source = selection.document.source.utf8
let range = selection.document.sourceRange(forTextRange: selection.range)
let start = source.index(source.startIndex, offsetBy: range.lowerBound)
let end = source.index(source.startIndex, offsetBy: range.upperBound)
let markdown = String(selection.document.source[start ..< end])
```

### Change the whole menu in UIKit and AppKit

The delegate of a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) gets the menu without the [`removedMenuCommands`](/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands). It can add and reorder commands, and remove more of them for a certain selection. In UIKit, the method works like the one of a `UITextViewDelegate`:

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

[`MarkdownMenuButton`](/documentation/MarkdownRenderer/MarkdownMenuButton)

A command in the menu for selected text, see [`markdownEditMenu(menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenu(menu:)).

[`MarkdownMenu`](/documentation/MarkdownRenderer/MarkdownMenu)

A submenu in the menu for selected text, see [`markdownEditMenu(menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenu(menu:)).

[`MarkdownTextSelection`](/documentation/MarkdownRenderer/MarkdownTextSelection)

The text that is selected in a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) when somebody opens the menu for it.

[`MarkdownMenuBuilder`](/documentation/MarkdownRenderer/MarkdownMenuBuilder)

Collects the items of a menu for selected text. It supports conditions, loops and checks for availability.

[`MarkdownMenuContent`](/documentation/MarkdownRenderer/MarkdownMenuContent)

The items that a [`MarkdownMenuBuilder`](/documentation/MarkdownRenderer/MarkdownMenuBuilder) has collected.

### Removing commands of the system

[`MarkdownSystemCommands`](/documentation/MarkdownRenderer/MarkdownSystemCommands)

The commands of the system in the menu for selected text.

