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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownIncrementalParser",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A17IncrementalParserV"
  },
  "title" : "MarkdownIncrementalParser"
}
-->

# MarkdownIncrementalParser

Parses a Markdown source that arrives piece by piece.

```
struct MarkdownIncrementalParser
```

## Overview

Only the blocks at the end that may still change are parsed again when text is appended, so the effort does not depend on
the length of the whole document:

```swift
var parser = MarkdownIncrementalParser()
for try await token in response {
    parser.append(token)
    show(parser.provisionalDocument)
}
parser.finish()
show(parser.document)
```

The parser is a value without any connection to a thread. Use it off the main actor for long documents.