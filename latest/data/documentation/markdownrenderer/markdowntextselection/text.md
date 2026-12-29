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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextSelection/text",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A13TextSelectionV4textSSvp"
  },
  "title" : "text"
}
-->

# text

The selected text, in the same form in which it is copied.

```
var text: String { get }
```

## Discussion

List items have their markers, for example. Use [`sourceRange(forTextRange:)`](/documentation/MarkdownCore/MarkdownDocument/sourceRange(forTextRange:)) to
find the Markdown.