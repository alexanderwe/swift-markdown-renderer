<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/hitTest(_:with:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "c:@CM@MarkdownRenderer@objc(cs)MarkdownTextView(im)hitTest:withEvent:"
  },
  "title" : "hitTest(_:with:)"
}
-->

# hitTest(_:with:)

Adds the gestures as soon as the first touch arrives, which is early enough for them to see it.

```
@MainActor override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView?
```