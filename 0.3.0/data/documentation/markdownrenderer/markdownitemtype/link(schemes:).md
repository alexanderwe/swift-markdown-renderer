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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownItemType/link(schemes:)",
  "metadataVersion" : "0.1.0",
  "role" : "Type Method",
  "symbol" : {
    "kind" : "Type Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8ItemTypeVAA0aB4Core0A4LinkVRszrlE4link7schemesACyAFGSaySSG_tFZ"
  },
  "title" : "link(schemes:)"
}
-->

# link(schemes:)

The links whose address begins with one of several schemes, such as `http` and `https`.

```
static func link(schemes: [String]) -> MarkdownItemType<Content>
```

## Parameters

`schemes`

The schemes without a colon, see [`link(scheme:)`](/documentation/MarkdownRenderer/MarkdownItemType/link(scheme:)).