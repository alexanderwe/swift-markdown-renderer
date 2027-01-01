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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownStream",
  "metadataVersion" : "0.1.0",
  "role" : "Class",
  "symbol" : {
    "kind" : "Class",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A6StreamC"
  },
  "title" : "MarkdownStream"
}
-->

# MarkdownStream

Markdown that is received piece by piece, such as the answer of a language model.

```
@MainActor final class MarkdownStream
```

## Overview

Append every piece as it arrives. Only the new text is parsed, away from the main thread:

```swift
@State private var stream = MarkdownStream()

var body: some View {
    MarkdownView(stream)
        .markdownStreamingAnimation(.fade)
        .task {
            for await token in model.answer(to: question) {
                stream.append(token)
            }
            stream.finish()
        }
}
```

Pieces can be of any length and end in the middle of a word or of the markup. Markup that is still open, such as `**bold`, is
shown as if it were closed. Pieces that arrive in quick succession are combined, so that the text changes at most once per
frame.

A [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) can follow a stream as well:

```swift
for await document in Observations({ stream.document }) {
    textView.setDocument(document, animated: true)
}
```