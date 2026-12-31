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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownEditMenu(removing:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE16markdownEditMenu8removingQrAD0D14SystemCommandsV_tF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownEditMenu(removing:)"
}
-->

# markdownEditMenu(removing:)

Removes system commands from the menu that appears when the user selects text in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownEditMenu(removing commands: MarkdownSystemCommands) -> some View
```

## Parameters

`commands`

The commands to remove. An empty set changes nothing.

## Discussion

```swift
MarkdownView(message.text)
    .markdownEditMenu(removing: [.lookUp, .share])
```

Several of these modifiers add up. The commands of [`markdownEditMenu(menu:)`](/documentation/MarkdownRenderer/MarkdownView/markdownEditMenu(menu:)) stay in any case. If there are no commands
at all, no menu appears.

This only changes the menu. Users can still copy text with the keyboard or drag it to another app. To prevent that,
disable the selection with [`markdownTextSelection(_:)`](/documentation/MarkdownRenderer/MarkdownView/markdownTextSelection(_:)).