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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:menuFor:suggestedItems:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP08markdowncD0_7menuFor14suggestedItemsSo6NSMenuCSgAA0acD0C_AA0aC4ItemVyAA0aL7ContentOGSaySo0kL0CGtF"
  },
  "title" : "markdownTextView(_:menuFor:suggestedItems:)"
}
-->

# markdownTextView(_:menuFor:suggestedItems:)

Asks for the context menu of an item, such as a link or an image. It appears after a secondary click.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, menuFor item: AnyMarkdownTextItem, suggestedItems: [NSMenuItem]) -> NSMenu?
```

## Parameters

`textView`

The view that shows the menu.

`item`

The item. Later versions can have other types of items, so return `nil` for those you do not know.

`suggestedItems`

The commands that open, copy and share a link, which have an identifier such as
`NSUserInterfaceItemIdentifier.markdownCopyLink`. Empty for images.

## Return Value

The menu to show, or `nil` if the item has none of its own. The menu for the text under the pointer then
appears,
and [`markdownTextView(_:menu:for:at:)`](/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:menu:for:at:)) is called for it.

## Discussion

```swift
func markdownTextView(
    _ textView: MarkdownTextView, menuFor item: AnyMarkdownTextItem, suggestedItems: [NSMenuItem],
) -> NSMenu? {
    guard let image = item.converted(to: .image) else { return nil }
    let save = NSMenuItem(title: "Save Image…", action: #selector(saveImage), keyEquivalent: "")
    save.target = self
    save.representedObject = image
    let menu = NSMenu()
    menu.items = suggestedItems + [save]
    return menu
}
```

For an image that is a link, the method is called for the image first, and then for the link if the image has no menu. It
is not called if the view has a `menu` of its own.