<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownPrimaryAction(for:perform:)-9fuej",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE21markdownPrimaryAction3for7performQrAD0D8ItemTypeVyqd__G_yAD0d4TextK0Vyqd__GYbScMYccSgtSHRd__s8SendableRd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownPrimaryAction(for:perform:)"
}
-->

# markdownPrimaryAction(for:perform:)

Performs an action when the user taps parts of the text, such as links or images, in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownPrimaryAction<Content>(for type: MarkdownItemType<Content>, perform action: (@MainActor (MarkdownTextItem<Content>) -> Void)?) -> some View where Content : Hashable, Content : Sendable
```

## Parameters

`type`

The items to react to.

`action`

Receives the item that was tapped. Use `nil` to restore the usual behavior in a part of your app, although a
view around it has an action. This also removes the actions for a part of these items, such as links with a certain
scheme.

## Discussion

```swift
MarkdownView(message.text)
    .markdownPrimaryAction(for: .image) { item in
        presentedImage = item
    }
```

The action also runs for a click, and with VoiceOver. For links, it runs with the keyboard and with the remote of an
Apple TV as well. The remote also reaches images on a line of their own.

For links, the action replaces opening them. It also runs for links that [`markdownAllowsOpeningLinks(where:)`](/documentation/MarkdownRenderer/MarkdownView/markdownAllowsOpeningLinks(where:)) does not
allow. To open some links as usual, return [`systemAction`](/documentation/MarkdownRenderer/MarkdownPrimaryActionResult/systemAction) for them. Commands that open a
link, such as the one in the menu for selected text, never run the action.

Apply the modifier several times for different items. A link with its own scheme uses the action for that scheme, and the
innermost modifier wins if there are several for the same type. A tap on an image that is a link belongs to the link.

On watchOS, images between words are shown as text, so only those on a line of their own react. Views that are disabled do
not react at all.