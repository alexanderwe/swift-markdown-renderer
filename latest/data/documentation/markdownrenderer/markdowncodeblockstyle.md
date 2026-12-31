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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownCodeBlockStyle",
  "metadataVersion" : "0.1.0",
  "role" : "Protocol",
  "symbol" : {
    "kind" : "Protocol",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A14CodeBlockStyleP"
  },
  "title" : "MarkdownCodeBlockStyle"
}
-->

# MarkdownCodeBlockStyle

Defines how code blocks look.

```
protocol MarkdownCodeBlockStyle : Hashable, Sendable
```

## Overview

A style describes the appearance with values instead of views. The code is therefore still drawn natively: it takes part in
the selection of the document and scrolls horizontally if it is too wide.

```swift
struct TerminalCodeBlockStyle: MarkdownCodeBlockStyle {
    func codeBlockAppearance(configuration: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
        .init(
            background: .black,
            textColor: .green,
            header: .init(color: .gray, showsLanguage: configuration.language != "sh"),
        )
    }
}
```

Styles are evaluated on background threads and are part of the layout cache key, hence `Sendable` and `Hashable`.
Structures get the `Hashable` conformance for free if all their properties are hashable.