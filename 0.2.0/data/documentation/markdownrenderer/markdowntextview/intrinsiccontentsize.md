<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/intrinsicContentSize",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "c:@CM@MarkdownRenderer@objc(cs)MarkdownTextView(py)intrinsicContentSize"
  },
  "title" : "intrinsicContentSize"
}
-->

# intrinsicContentSize

The width of the document without line breaks and the height for the current width.

```
@MainActor override var intrinsicContentSize: CGSize { get }
```

## Discussion

The width does not depend on the current one. Otherwise a chat bubble that once shrank to fit a short message could
not grow again while more text arrives.