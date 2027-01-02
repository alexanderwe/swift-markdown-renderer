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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownItemType/link(scheme:)",
  "metadataVersion" : "0.1.0",
  "role" : "Type Method",
  "symbol" : {
    "kind" : "Type Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8ItemTypeVAA0aB4Core0A4LinkVRszrlE4link6schemeACyAFGSS_tFZ"
  },
  "title" : "link(scheme:)"
}
-->

# link(scheme:)

The links whose address begins with a scheme, such as `mailto`. Upper and lower case make no difference.

```
static func link(scheme: String) -> MarkdownItemType<Content>
```

## Parameters

`scheme`

The scheme without a colon. It consists of letters, digits, `+`, `-` and `.`, and starts with a
letter.