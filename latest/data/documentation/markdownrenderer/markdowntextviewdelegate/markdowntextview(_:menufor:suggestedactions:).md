<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:menuFor:suggestedActions:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP08markdowncD0_7menuFor16suggestedActionsSo6UIMenuCSgAA0acD0C_AA0aC4ItemVyAA0aL7ContentOGSaySo0K7ElementCGtF"
  },
  "title" : "markdownTextView(_:menuFor:suggestedActions:)"
}
-->

# markdownTextView(_:menuFor:suggestedActions:)

Asks for the context menu of an item, such as a link or an image. It appears after a long press or a secondary click.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, menuFor item: AnyMarkdownTextItem, suggestedActions: [UIMenuElement]) -> UIMenu?
```

## Parameters

`textView`

The view that shows the menu.

`item`

The item. Later versions can have other types of items, so return `nil` for those you do not know. Otherwise, a
long press on them would not select text anymore.

`suggestedActions`

The commands that open, copy and share a link, which have an identifier such as
`UIAction.Identifier.markdownCopyLink`. Empty for images.

## Return Value

The menu to show, or `nil` for none. The long press then selects text.

## Discussion

```swift
func markdownTextView(
    _ textView: MarkdownTextView, menuFor item: AnyMarkdownTextItem, suggestedActions: [UIMenuElement],
) -> UIMenu? {
    guard let link = item.converted(to: .link) else { return nil }
    let save = UIAction(title: "Save for Later", image: UIImage(systemName: "bookmark")) { [weak self] _ in
        self?.readingList.add(link.content.destination)
    }
    return UIMenu(children: suggestedActions + [save])
}
```

An item with a menu can still be selected, but the long press has to start next to it. For an image that is a link, the
method is called for the image first, and then for the link if the image has no menu.

The method can be called several times before the menu opens. VoiceOver offers the actions of the menu as well.