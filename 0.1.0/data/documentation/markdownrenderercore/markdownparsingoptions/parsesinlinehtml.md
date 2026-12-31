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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownParsingOptions/parsesInlineHTML",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A14ParsingOptionsV16parsesInlineHTMLSbvp"
  },
  "title" : "parsesInlineHTML"
}
-->

# parsesInlineHTML

Recognizes the HTML tags within text that only format it.

```
var parsesInlineHTML: Bool
```

## Discussion- `<br>` starts a new line, which is the only way to do so in a table cell.
- `<sub>` and `<sup>` create subscripts and superscripts, `<u>` and `<ins>` underline text, and `<kbd>` shows a key in the
  style of inline code. Markdown has no equivalent for them.
- `<b>`, `<strong>`, `<i>`, `<em>`, `<s>`, `<strike>` and `<del>` are the same as emphasis and strikethrough.

Attributes are ignored. All other tags, and those that are never closed, are shown as text.