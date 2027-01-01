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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownStreamingAnimation",
  "metadataVersion" : "0.1.0",
  "role" : "Protocol",
  "symbol" : {
    "kind" : "Protocol",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A18StreamingAnimationP"
  },
  "title" : "MarkdownStreamingAnimation"
}
-->

# MarkdownStreamingAnimation

Defines how text appears that arrives while a message is streamed.

```
protocol MarkdownStreamingAnimation : Hashable, Sendable
```

## Overview

An animation describes the appearance of new text with values for every moment. It only changes how the text is drawn:
the layout is final at once, and the text can be selected and read by assistive technologies from the beginning.

```swift
struct PopStreamingAnimation: MarkdownStreamingAnimation {
    let duration = 0.25

    func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
        let progress = UnitCurve.easeOut.value(at: configuration.progress)
        return .init(opacity: progress, scale: 0.8 + 0.2 * progress)
    }
}
```

If the user prefers reduced motion, the offset and the scale are ignored, so every animation is safe to use.