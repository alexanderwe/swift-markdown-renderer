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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownDocument/parse(_:options:)",
  "metadataVersion" : "0.1.0",
  "role" : "Type Method",
  "symbol" : {
    "kind" : "Type Method",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A8DocumentV5parse_7optionsACSS_AA0A14ParsingOptionsVtYaFZ"
  },
  "title" : "parse(_:options:)"
}
-->

# parse(_:options:)

Parses a Markdown source without blocking the calling actor.

```
@concurrent static func parse(_ source: String, options: MarkdownParsingOptions = MarkdownParsingOptions()) async -> MarkdownDocument
```