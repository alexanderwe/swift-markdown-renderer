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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownPrimaryAction(for:perform:)-67h6r",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE21markdownPrimaryAction3for7performQrAD0D8ItemTypeVyqd__G_AD0dgH6ResultVAD0d4TextK0Vyqd__GYbScMYcctSHRd__s8SendableRd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownPrimaryAction(for:perform:)"
}
-->

# markdownPrimaryAction(for:perform:)

Performs an action when the user taps parts of the text, and decides whether the view does what it usually does.

```
nonisolated func markdownPrimaryAction<Content>(for type: MarkdownItemType<Content>, perform action: @escaping @MainActor (MarkdownTextItem<Content>) -> MarkdownPrimaryActionResult) -> some View where Content : Hashable, Content : Sendable
```

## Parameters

`type`

The items to react to.

`action`

Receives the item that was tapped, and returns what should happen next.

## Discussion

This lets you react to some links only, or do something before a link opens:

```swift
MarkdownView(message.text)
    .markdownPrimaryAction(for: .link) { item in
        guard let order = Order(link: item.content) else { return .systemAction }
        show(order)
        return .handled
    }
    .markdownAllowsOpeningLinks { $0.scheme == "https" }
```

With [`systemAction`](/documentation/MarkdownRenderer/MarkdownPrimaryActionResult/systemAction), a link still needs the permission of
[`markdownAllowsOpeningLinks(where:)`](/documentation/MarkdownRenderer/MarkdownView/markdownAllowsOpeningLinks(where:)), and opens with the `openURL` action of the environment.

See [`markdownPrimaryAction(for:perform:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownPrimaryAction(for:perform:)-624q2) for everything else.