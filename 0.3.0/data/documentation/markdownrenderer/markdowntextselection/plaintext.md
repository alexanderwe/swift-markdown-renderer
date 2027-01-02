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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextSelection/plainText",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A13TextSelectionV05plainC0SSvp"
  },
  "title" : "plainText"
}
-->

# plainText

The selected text, in the same form in which it is copied.

```
var plainText: String { get }
```

## Discussion

List items have their markers, for example. Use [`sourceRange(forTextRange:)`](/documentation/MarkdownRendererCore/MarkdownDocument/sourceRange(forTextRange:)) to
find the Markdown.