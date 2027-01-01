<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC19removedMenuCommandsAA0a6SystemG0Vvp"
  },
  "title" : "removedMenuCommands"
}
-->

# removedMenuCommands

The commands of the system that are not in the menu for selected text.

```
@MainActor var removedMenuCommands: MarkdownSystemCommands
```

## Discussion

```swift
textView.removedMenuCommands = [.lookUp, .share]
```

They are already missing in the menu that the [`delegate`](/documentation/MarkdownRenderer/MarkdownTextView/delegate) gets. The Edit menu and the keyboard shortcuts stay
the same.