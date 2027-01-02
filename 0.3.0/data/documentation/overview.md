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

Render Markdown natively in SwiftUI, UIKit and AppKit.

## Overview

Pass your Markdown to a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) to render it like native text. People can select it across paragraphs, tables and code blocks, and navigate its headings, links and tables with VoiceOver. The text follows the text size, writing direction and appearance they have set on their device.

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

In UIKit and AppKit, use a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView).

The library is also made for chat apps. Chats with thousands of messages scroll smoothly, and an answer from a language model is rendered while it’s still arriving, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingConversations>.

The library supports CommonMark and GitHub’s extensions: tables, task lists, strikethrough, automatic links and footnotes. HTML tags that format text, such as `<br>` and `<sub>`, work as well. All other HTML is shown as text unless you provide a view for it, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingYourOwnViews>.

Two features are off by default. Enable them with package traits:

- `Math` renders LaTeX formulas between `$…$`, `$$…$$`, `\(…\)` and `\[…\]`, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/PlatformDifferences>.
- `SyntaxHighlighting` adds colors to code blocks, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingCode>.

## Topics

### Essentials

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/UsingUIKitAndAppKit>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingUntrustedText>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/PlatformDifferences>

### Chat and streaming

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingConversations>

### Appearance

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/StylingDocuments>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingCode>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingYourOwnViews>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/LoadingImages>

### Selection and highlights

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingText>

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ExtendingTheSelectionMenu>

### Menus and actions

  <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/AddingMenusAndActions>

### Modules

The library has two public modules. Import `MarkdownRenderer`, which also gives you everything from `MarkdownRendererCore`.

[`MarkdownRenderer`](/documentation/MarkdownRenderer)

Show Markdown in your app, and customize its appearance and behavior.

[`MarkdownRendererCore`](/documentation/MarkdownRendererCore)

Parse Markdown and work with its structure, without any user interface.

