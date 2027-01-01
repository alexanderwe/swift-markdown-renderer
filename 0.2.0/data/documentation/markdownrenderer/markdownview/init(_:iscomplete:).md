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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/init(_:isComplete:)",
  "metadataVersion" : "0.1.0",
  "role" : "Initializer",
  "symbol" : {
    "kind" : "Initializer",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A4ViewV_10isCompleteACSS_Sbtcfc"
  },
  "title" : "init(_:isComplete:)"
}
-->

# init(_:isComplete:)

Creates a view that parses a Markdown source.

```
@MainActor init(_ source: String, isComplete: Bool = true)
```

## Parameters

`source`

The Markdown source. If it changes and still starts with the previous one, only the new text is parsed.

`isComplete`

Whether no more text is expected. While it is `false`, markup that is still open, such as `**bold`,
is shown as if it were closed. The text does not jump when the rest arrives.

## Discussion

Long sources are parsed in the background. Their beginning is visible at once.