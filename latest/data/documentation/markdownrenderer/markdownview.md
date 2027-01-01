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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "MarkdownView"
}
-->

# MarkdownView

Shows Markdown with text that can be selected across all paragraphs, code blocks and tables.

```
@MainActor struct MarkdownView
```

## Overview

```swift
MarkdownView("**Hello**, _world_!")
```

The view is as large as its content and never truncates or scrolls it. Put long documents into a `ScrollView`.

### Showing text while it is received

Pass everything that was received so far, and whether that is all. The view continues where it stopped, closes markup that
is still open, and can animate the new text:

```swift
MarkdownView(message.text, isComplete: message.isComplete)
    .markdownStreamingAnimation(.fade)
```

If you receive single pieces and not the whole text, append them to a [`MarkdownStream`](/documentation/MarkdownRenderer/MarkdownStream).

### Changing the appearance

Modifiers for the font, the line spacing, the text alignment and the tint work as with a `Text`. They can be applied to a
whole screen, like [`markdownTheme(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownTheme(_:)) and the other modifiers of this library.

Some modifiers have no effect, because only the views of SwiftUI itself can read them:

- Instead of `foregroundStyle(_:)`, use the colors of a ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownTheme``.
- Instead of `textSelection(_:)`, use ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/SwiftUICore/View/markdownTextSelection(_:)``.
- Instead of `tint(_:)` on macOS, use ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownTheme/Text-swift.struct/linkColor``.
- `lineLimit(_:)` and `truncationMode(_:)` have no counterpart.

### Showing images

You see the alternative text of an image until you choose where images may come from, see
[`markdownImageLoader(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownImageLoader(_:)-6h83g).

### Opening links

Links do nothing until you allow them with [`markdownAllowsOpeningLinks(where:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownAllowsOpeningLinks(where:)). They then open with the
`openURL` action of the environment. Replace it to ask for confirmation first or to handle links in your app, which is
recommended for text you do not trust.