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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownEditMenuRemoveCommands(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE30markdownEditMenuRemoveCommandsyQrAD0d6SystemJ0VF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownEditMenuRemoveCommands(_:)"
}
-->

# markdownEditMenuRemoveCommands(_:)

Removes commands of the system from the menu that appears when people select text in `MarkdownView`s within this view.

```
nonisolated func markdownEditMenuRemoveCommands(_ commands: MarkdownSystemCommands) -> some View
```

## Parameters

`commands`

The commands to remove. An empty set changes nothing.

## Discussion

```swift
MarkdownView(message.text)
    .markdownEditMenuRemoveCommands([.lookUp, .share])
```

Several of these modifiers add up. The commands of `markdownEditMenu(menu:)` stay in any case. If there are no commands
at all, no menu appears.

This only changes the menu. People can still copy text with the keyboard or drag it to another app. Use
`markdownTextSelection(_:)` if they should not be able to select it.