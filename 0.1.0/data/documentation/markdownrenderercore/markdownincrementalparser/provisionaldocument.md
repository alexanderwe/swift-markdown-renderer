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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownIncrementalParser/provisionalDocument",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A17IncrementalParserV19provisionalDocumentAA0aG0Vvp"
  },
  "title" : "provisionalDocument"
}
-->

# provisionalDocument

The document to show while text is still being received.

```
var provisionalDocument: MarkdownDocument { get }
```

## Discussion

Markup that is not closed yet, for example `**bold`, is shown as if it were closed. Otherwise the text would first appear
with its syntax and jump as soon as the rest arrives. Equals [`document`](/documentation/MarkdownRendererCore/MarkdownIncrementalParser/document) after [`finish()`](/documentation/MarkdownRendererCore/MarkdownIncrementalParser/finish()).