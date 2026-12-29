<!--
{
  "availability" : [
    "iOS: 26.0 -",
    "iPadOS: 26.0 -",
    "macCatalyst: 26.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenu(menu:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE16markdownEditMenu4menuQrAD0dH7ContentVAD0D13TextSelectionVYbScMYcc_tF"
  },
  "title" : "markdownEditMenu(menu:)"
}
-->

# markdownEditMenu(menu:)

Adds commands to the menu that appears when people select text in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownEditMenu(@MarkdownMenuBuilder menu: @escaping @MainActor (MarkdownTextSelection) -> MarkdownMenuContent) -> some View
```

## Parameters

`menu`

Creates the commands for a selection. It is called whenever the menu opens. On iOS, VoiceOver also
offers
the commands as actions of each paragraph, and calls the closure for the whole text of it.

## Discussion

The commands appear next to those of the system, such as Copy. Use [`markdownEditMenuRemoveCommands(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenuRemoveCommands(_:)) to remove
those.

```swift
MarkdownView(message.text)
    .markdownEditMenu { selection in
        MarkdownMenuButton("Quote", systemImage: "text.quote") {
            draft.quote(selection.text)
        }
        MarkdownMenu("Rewrite", systemImage: "wand.and.sparkles") {
            for tone in Tone.allCases {
                MarkdownMenuButton(tone.name) { rewrite(selection.text, tone) }
            }
        }
    }
```

Apply this modifier to a single view or to a whole screen. The innermost one wins if there are several. It has no effect
on tvOS and watchOS, where people cannot select text.