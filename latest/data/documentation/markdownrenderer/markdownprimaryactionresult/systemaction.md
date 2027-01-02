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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownPrimaryActionResult/systemAction",
  "metadataVersion" : "0.1.0",
  "role" : "Type Property",
  "symbol" : {
    "kind" : "Type Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A19PrimaryActionResultV06systemD0ACvpZ"
  },
  "title" : "systemAction"
}
-->

# systemAction

The view does what it would do without your action.

```
static let systemAction: MarkdownPrimaryActionResult
```

## Discussion

A link opens if [`markdownAllowsOpeningLinks(where:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownAllowsOpeningLinks(where:)) allows it, and with the `openURL` action of the
environment. An image does nothing.