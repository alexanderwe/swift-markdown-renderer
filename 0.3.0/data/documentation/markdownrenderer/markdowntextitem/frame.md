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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextItem/frame",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextItemV5frameSo6CGRectVSgvp"
  },
  "title" : "frame"
}
-->

# frame

The area of the item in the coordinates of the view that shows the text, for example to show a popover next to it.

```
var frame: CGRect? { get }
```

## Discussion

If a link has several lines, this is the one that the user touched, or otherwise the first one. The area describes the
moment of the interaction, and does not change when the text moves. It is `nil` on watchOS, and for an item that is not on
screen.