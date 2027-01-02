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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/init(_:)-75r9g",
  "metadataVersion" : "0.1.0",
  "role" : "Initializer",
  "symbol" : {
    "kind" : "Initializer",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A4ViewVyAC0aB4Core0A8DocumentVcfc"
  },
  "title" : "init(_:)"
}
-->

# init(_:)

Creates a view for a document that is already parsed.

```
@MainActor init(_ document: MarkdownDocument)
```

## Discussion

This is the fastest way to show many messages, because scrolling does not have to parse anything.