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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:primaryActionFor:defaultAction:)-4abw0",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP08markdowncD0_16primaryActionFor07defaultH0So8UIActionCSgAA0acD0C_AA0aC4ItemVyAA0aL7ContentOGAItF"
  },
  "title" : "markdownTextView(_:primaryActionFor:defaultAction:)"
}
-->

# markdownTextView(_:primaryActionFor:defaultAction:)

Asks for what happens when the user taps an item, such as a link or an image.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, primaryActionFor item: AnyMarkdownTextItem, defaultAction: UIAction?) -> UIAction?
```

## Parameters

`textView`

The view that shows the item.

`item`

The item. Later versions can have other types of items, so return `defaultAction` for those you do not know.

`defaultAction`

What the view would do, or `nil` if it would do nothing.

## Return Value

The action to perform, or `nil` if nothing should happen.

## Discussion

By default, a link opens if [`markdownTextView(_:shouldOpen:)`](/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:shouldOpen:)) allows it, and an image does nothing. Return an action of
your own to do something else:

```swift
func markdownTextView(
    _ textView: MarkdownTextView, primaryActionFor item: AnyMarkdownTextItem, defaultAction: UIAction?,
) -> UIAction? {
    guard let image = item.converted(to: .image) else { return defaultAction }
    return UIAction(title: "Show Image") { [weak self] _ in self?.showFullScreen(image) }
}
```

The method works like `textView(_:primaryActionFor:defaultAction:)` of a `UITextViewDelegate`. It is also called to find
out whether an item reacts to a tap, so only do something in the action and not in the method itself.

The action also runs for a click and with VoiceOver, which reads the title of your action if an image is between words.
The remote of an Apple TV reaches links, and images on a line of their own. A tap on an image that is a link belongs to
the link.