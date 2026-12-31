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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownIncrementalParser/document",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A17IncrementalParserV8documentAA0A8DocumentVvp"
  },
  "title" : "document"
}
-->

# document

The document for the text received so far.

```
var document: MarkdownDocument { get }
```

## Discussion

This always equals [`init(parsing:options:)`](/documentation/MarkdownRendererCore/MarkdownDocument/init(parsing:options:)) with [`source`](/documentation/MarkdownRendererCore/MarkdownIncrementalParser/source).