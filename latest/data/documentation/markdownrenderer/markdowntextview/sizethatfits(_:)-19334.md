<!--
{
  "availability" : [
    "iOS: 26.0 -",
    "iPadOS: 26.0 -",
    "macCatalyst: 26.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/sizeThatFits(_:)-19334",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC12sizeThatFitsySo6CGSizeVAFF"
  },
  "title" : "sizeThatFits(_:)"
}
-->

# sizeThatFits(_:)

Returns the size the document needs if the given width is available. The height is ignored.

```
@MainActor func sizeThatFits(_ size: CGSize) -> CGSize
```

## Discussion

A document with short lines is narrower. For a very long document, the height can be an estimate until all of it
is laid out in the background, and the view invalidates its [`intrinsicContentSize`](/documentation/MarkdownRenderer/MarkdownTextView/intrinsicContentSize) when it is known.