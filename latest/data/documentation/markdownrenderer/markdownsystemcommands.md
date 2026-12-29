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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownSystemCommands",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A14SystemCommandsV"
  },
  "title" : "MarkdownSystemCommands"
}
-->

# MarkdownSystemCommands

The commands of the system in the menu for selected text.

```
struct MarkdownSystemCommands
```

## Overview

Remove them with [`markdownEditMenuRemoveCommands(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenuRemoveCommands(_:)) or with
`MarkdownTextView.removedMenuCommands`. Not all of them exist on every platform. Removing one that does not exist has no
effect.