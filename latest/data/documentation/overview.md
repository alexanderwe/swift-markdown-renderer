<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/Overview",
  "metadataVersion" : "0.1.0",
  "role" : "collection",
  "title" : "Swift Markdown Renderer Documentation"
}
-->

# Swift Markdown Renderer Documentation

Native Markdown for SwiftUI, UIKit and AppKit, made for long conversations and text that is still being written.

## Overview

[`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) shows a Markdown source like the text of the system: people can select it across paragraphs, tables and code blocks, VoiceOver knows its headings, links and tables, and it follows the text size, the writing direction and the appearance of the device.

```swift
import MarkdownRenderer
import SwiftUI

struct MessageView: View {
    let text: String

    var body: some View {
        MarkdownView(text)
            .font(.callout)
            .markdownTableStyle(.striped)
    }
}
```

It supports CommonMark and the extensions of GitHub: tables, task lists, strikethrough, automatic links and footnotes. HTML is shown as text, or by a view of your own. Formulas between `$…$`, `$$…$$`, `\(…\)` and `\[…\]` are drawn if the package trait `Math` is turned on, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/PlatformDifferences>. With the trait `SyntaxHighlighting`, code blocks have colors, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingCode>.

In UIKit and AppKit, use a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView).

## Topics

### Essentials

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/UsingUIKitAndAppKit>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/PlatformDifferences>

### Conversations

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingConversations>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingUntrustedText>

### Appearance

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/StylingDocuments>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingCode>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingYourOwnViews>

### Selection and highlights

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingText>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ExtendingTheSelectionMenu>

### Targets

The package consists of two targets. Apps import `MarkdownRenderer`, which also contains everything from `MarkdownCore`.

[`MarkdownRenderer`](/documentation/MarkdownRenderer)

The views that show Markdown, and everything that changes their appearance and behavior.

[`MarkdownCore`](/documentation/MarkdownCore)

The parser and the document model, without any user interface.

