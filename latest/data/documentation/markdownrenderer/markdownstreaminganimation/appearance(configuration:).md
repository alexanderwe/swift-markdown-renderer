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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownStreamingAnimation/appearance(configuration:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A18StreamingAnimationP10appearance13configurationAA0aC10AppearanceVAA0acD13ConfigurationV_tF"
  },
  "title" : "appearance(configuration:)"
}
-->

# appearance(configuration:)

Returns the appearance of the text that arrived at the same time.

```
func appearance(configuration: Configuration) -> MarkdownStreamingAppearance
```

## Discussion

It is called for every frame, so it should be fast.