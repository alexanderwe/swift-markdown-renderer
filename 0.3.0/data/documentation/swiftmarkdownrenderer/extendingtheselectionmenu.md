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

Add your own commands to the menu for selected text, and remove system commands you don’t need.

## Overview

When someone selects text, the system shows a menu with commands such as Copy and Look Up. Add your own commands to it with [`markdownEditMenu(menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenu(menu:)):

```swift
MarkdownView(message.text)
    .markdownEditMenu { selection in
        MarkdownMenuButton("Quote", systemImage: "text.quote") {
            draft.quote(selection.plainText)
        }
    }
```

You create a [`MarkdownMenuButton`](/documentation/MarkdownRenderer/MarkdownMenuButton) like a `Button`, a [`MarkdownMenuToggle`](/documentation/MarkdownRenderer/MarkdownMenuToggle) like a `Toggle`, and a [`MarkdownMenuShareLink`](/documentation/MarkdownRenderer/MarkdownMenuShareLink) like a `ShareLink`. To group commands, put them in a [`MarkdownMenuSection`](/documentation/MarkdownRenderer/MarkdownMenuSection) or in a submenu with a [`MarkdownMenu`](/documentation/MarkdownRenderer/MarkdownMenu). These types aren’t views, because iOS can’t show SwiftUI views in this menu.

The closure runs every time the menu opens, so your commands can depend on the selection and on the state of your app:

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
            MarkdownMenuButton(tone.name) { rewrite(selection.plainText, tone) }
                .disabled(!assistant.isAvailable)
        }
    }
}
```

An iPhone only has room for one or two of your commands before people have to expand the menu. Put the most important one first and keep the titles short. Images only appear in the expanded menu, and macOS 27 usually hides them.

To offer commands for a part of the text that isn’t selected, such as a link or an image, add a context menu, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/AddingMenusAndActions>.

### Remove system commands

If a system command doesn’t fit your app, or if you replace it with your own, remove it with [`markdownEditMenu(removing:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenu(removing:)):

```swift
MarkdownView(message.text)
    .markdownEditMenu { selection in
        MarkdownMenuButton("Translate", systemImage: "translate") { translate(selection.plainText) }
    }
    .markdownEditMenu(removing: .lookUp)
```

In UIKit and AppKit, set [`removedMenuCommands`](/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands) instead. You can remove these commands:

|                                                                                                                       |iOS, iPadOS, visionOS                            |macOS                                         |
|-----------------------------------------------------------------------------------------------------------------------|-------------------------------------------------|----------------------------------------------|
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/copy``        |Copy                                             |Copy                                          |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/selectAll``   |Select All                                       |–                                             |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/lookUp``      |Look Up, Translate and Search Web                |Look Up                                       |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/share``       |Share                                            |Share                                         |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownSystemCommands/writingTools``|Writing Tools, on devices with Apple Intelligence|Writing Tools, on Macs with Apple Intelligence|

You can only remove Look Up, Translate and Search Web together, because the system doesn’t offer a way to tell them apart. The commands for links always stay, and so do those someone has turned on in the accessibility settings, such as Speak.

Removing a command only changes the menu. Without Copy, people can still copy text with the keyboard, and on a Mac they can also drag it to another app. To prevent that, disable the selection with [`markdownTextSelection(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownTextSelection(_:)).

### Get the Markdown of the selection

[`plainText`](/documentation/MarkdownRenderer/MarkdownTextSelection/plainText) contains the text as it would be copied, without its formatting. If you need the Markdown, use the range of the selection to find the matching part of the source:

```swift
let source = selection.document.source.utf8
let range = selection.document.sourceRange(forTextRange: selection.range)
let start = source.index(source.startIndex, offsetBy: range.lowerBound)
let end = source.index(source.startIndex, offsetBy: range.upperBound)
let markdown = String(selection.document.source[start ..< end])
```

### Read and change the selection yourself

Your commands don’t have to be in the menu. With [`markdownSelection(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownSelection(_:)), your app always knows what is selected, for example to offer a button in the toolbar:

```swift
struct NoteView: View {
    @State private var selection: NSRange?

    let document: MarkdownDocument
    let quote: (String) -> Void

    var body: some View {
        ScrollView {
            MarkdownView(document)
                .markdownSelection($selection)
        }
        .toolbar {
            Button("Quote", systemImage: "text.quote") {
                if let selection { quote(document.plainText(in: selection)) }
            }
            .disabled(selection == nil)
        }
    }
}
```

It also works the other way around: set a range to select text, or `nil` to remove the selection. Ranges count UTF-16 code units in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), which is the text on screen and not the source. They mean something different in every document, so apply the modifier to a single [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView).

In UIKit and AppKit, use [`selectedRange`](/documentation/MarkdownRenderer/MarkdownTextView/selectedRange).

### Customize the whole menu in UIKit and AppKit

For full control over the menu, implement the menu method of [`MarkdownTextViewDelegate`](/documentation/MarkdownRenderer/MarkdownTextViewDelegate). You receive the menu without the [`removedMenuCommands`](/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands), and can add, reorder or remove commands depending on the selection. In UIKit, the method works like the one in `UITextViewDelegate`:

```swift
func markdownTextView(
    _ textView: MarkdownTextView,
    editMenuForTextIn range: NSRange,
    suggestedActions: [UIMenuElement],
) -> UIMenu? {
    let text = textView.document.plainText(in: range)
    let quote = UIAction(title: "Quote", image: UIImage(systemName: "text.quote")) { [weak self] _ in
        self?.quote(text)
    }
    return UIMenu(children: [quote] + suggestedActions)
}
```

In AppKit, it works like the one in `NSTextViewDelegate`:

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

### Support VoiceOver

On iOS, VoiceOver moves from paragraph to paragraph and doesn’t select text. Instead, it offers your commands as actions of each paragraph and table cell, and passes the whole text of that paragraph or cell to your code. The view’s current selection can be empty or a different text in this case, so always use the text and the range your code receives. On macOS, VoiceOver opens the same menu as a click.

## Topics

### Creating a menu

[`MarkdownMenuButton`](/documentation/MarkdownRenderer/MarkdownMenuButton)

A command in the menu for selected text or in the context menu of a part of the text, such as a link.

[`MarkdownMenuToggle`](/documentation/MarkdownRenderer/MarkdownMenuToggle)

A command that turns something on and off, in the menu for selected text or for a part of the text, such as a link.

[`MarkdownMenuShareLink`](/documentation/MarkdownRenderer/MarkdownMenuShareLink)

A command that shares something, in the menu for selected text or for a part of the text, such as an image.

[`MarkdownMenuSection`](/documentation/MarkdownRenderer/MarkdownMenuSection)

A group of commands that is separated from the others, in the menu for selected text or for a part of the text.

[`MarkdownMenu`](/documentation/MarkdownRenderer/MarkdownMenu)

A submenu in the menu for selected text or in the context menu of a part of the text, such as a link.

[`MarkdownTextSelection`](/documentation/MarkdownRenderer/MarkdownTextSelection)

The text that is selected in a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) when the user opens the menu for it.

[`MarkdownMenuBuilder`](/documentation/MarkdownRenderer/MarkdownMenuBuilder)

Collects the items of a menu for selected text or for a part of the text.

[`MarkdownMenuContent`](/documentation/MarkdownRenderer/MarkdownMenuContent)

The items that a [`MarkdownMenuBuilder`](/documentation/MarkdownRenderer/MarkdownMenuBuilder) has collected.

### Removing system commands

[`MarkdownSystemCommands`](/documentation/MarkdownRenderer/MarkdownSystemCommands)

The commands of the system in the menu for selected text.

