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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownStream/isFinished",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A6StreamC10isFinishedSbvp"
  },
  "title" : "isFinished"
}
-->

# isFinished

Whether [`document`](/documentation/MarkdownRenderer/MarkdownStream/document) is complete, which is the case a moment after [`finish()`](/documentation/MarkdownRenderer/MarkdownStream/finish()) was called.

```
@MainActor var isFinished: Bool { get set }
```