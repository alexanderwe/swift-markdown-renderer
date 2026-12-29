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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/selectionAnchorRect",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "c:@CM@MarkdownRenderer@objc(cs)MarkdownTextView(py)selectionAnchorRect"
  },
  "title" : "selectionAnchorRect"
}
-->

# selectionAnchorRect

Where the menu appears that is opened with the keyboard or by an assistive technology.

```
@MainActor var selectionAnchorRect: NSRect { get }
```

## Discussion

AppKit asks for the menu at the center of this area. It is a single line, because the center of several lines does not
have to be on the selected text, and the menu would then select something else.