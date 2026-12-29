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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownBlockType/html(element:)",
  "metadataVersion" : "0.1.0",
  "role" : "Type Method",
  "symbol" : {
    "kind" : "Type Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A9BlockTypeVAASSRszrlE4html7elementACySSGSS_tFZ"
  },
  "title" : "html(element:)"
}
-->

# html(element:)

The HTML that begins with a certain element, such as `video`. Upper and lower case make no difference.

```
static func html(element: String) -> MarkdownBlockType<Content>
```

## Discussion

All other HTML is still shown as text. See [`html`](/documentation/MarkdownRenderer/MarkdownBlockType/html) for what is included.