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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownStream/init(_:options:)",
  "metadataVersion" : "0.1.0",
  "role" : "Initializer",
  "symbol" : {
    "kind" : "Initializer",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A6StreamC_7optionsACSS_0aB4Core0A14ParsingOptionsVtcfc"
  },
  "title" : "init(_:options:)"
}
-->

# init(_:options:)

Creates a stream.

```
@MainActor init(_ source: String = "", options: MarkdownParsingOptions = MarkdownParsingOptions())
```

## Parameters

`source`

The beginning of the text, if there is one already. It appears at once and without an animation.

`options`

The syntax extensions. The stream does not use those from the environment.