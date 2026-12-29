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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownSyntaxHighlighter/tokens(in:language:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A17SyntaxHighlighterP6tokens2in8languageSayAA0aC5TokenVGSS_SStYaF"
  },
  "title" : "tokens(in:language:)"
}
-->

# tokens(in:language:)

Returns the parts of the code that can have a color of their own.

```
func tokens(in code: String, language: String) async -> [MarkdownSyntaxToken]
```

## Parameters

`code`

The whole code of the block.

`language`

The first word after the opening fence, for example `swift`. Not called for code without one.

## Discussion

While a message is received, this is called again and again with more code. At most two code blocks are highlighted at
the same time. The task is cancelled if the code is not visible anymore.