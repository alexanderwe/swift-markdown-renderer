<!--
{
  "availability" : [
    "iOS: 26.0 -",
    "iPadOS: 26.0 -",
    "macCatalyst: 26.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:menu:for:at:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP08markdowncD0_4menu3for2atSo6NSMenuCSgAA0acD0C_AISo7NSEventCSitF"
  },
  "title" : "markdownTextView(_:menu:for:at:)"
}
-->

# markdownTextView(_:menu:for:at:)

Asks for the context menu that appears after a secondary click.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, menu: NSMenu, for event: NSEvent, at characterIndex: Int) -> NSMenu?
```

## Parameters

`textView`

The view that shows the menu.

`menu`

The menu that the view would show, without [`removedMenuCommands`](/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands). It is created for every
click, so it can be changed.

`event`

The click.

`characterIndex`

The position of the character under the pointer in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), in
UTF-16 code units.

## Return Value

The menu to show, or `nil` for none.

## Discussion

The method works like `textView(_:menu:for:at:)` of an `NSTextViewDelegate`:

```swift
func markdownTextView(
    _ textView: MarkdownTextView, menu: NSMenu, for event: NSEvent, at characterIndex: Int,
) -> NSMenu? {
    guard textView.selectedRange != nil else { return menu }
    let quote = NSMenuItem(title: "Quote", action: #selector(quoteSelection), keyEquivalent: "")
    quote.target = self
    menu.insertItem(quote, at: 0)
    return menu
}
```

If the text can be selected and the click was not on the selection, the word under the pointer is selected at this
point. The method is not called if the view has a `menu` of its own.