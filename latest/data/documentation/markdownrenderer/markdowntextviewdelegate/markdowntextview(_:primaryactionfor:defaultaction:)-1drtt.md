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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:primaryActionFor:defaultAction:)-1drtt",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP08markdowncD0_16primaryActionFor07defaultH0yyYbScMYccSgAA0acD0C_AA0aC4ItemVyAA0aK7ContentOGAGtF"
  },
  "title" : "markdownTextView(_:primaryActionFor:defaultAction:)"
}
-->

# markdownTextView(_:primaryActionFor:defaultAction:)

Asks for what happens when the user taps an item, such as a link or an image.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, primaryActionFor item: AnyMarkdownTextItem, defaultAction: (@MainActor () -> Void)?) -> (@MainActor () -> Void)?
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
    _ textView: MarkdownTextView, primaryActionFor item: AnyMarkdownTextItem, defaultAction: (@MainActor () -> Void)?,
) -> (@MainActor () -> Void)? {
    guard let image = item.converted(to: .image) else { return defaultAction }
    return { [weak self] in self?.showFullScreen(image) }
}
```

It is also called to find out whether an item reacts to a click, for example while the pointer is above it. Only do
something in the action and not in the method itself.

The action also runs with VoiceOver, and for links with the keyboard. A click on an image that is a link belongs to the
link.