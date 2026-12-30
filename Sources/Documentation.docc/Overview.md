# Swift Markdown Renderer Documentation

@Metadata {
    @TechnologyRoot
}

Render Markdown natively in SwiftUI, UIKit and AppKit.

## Overview

Pass your Markdown to a ``/MarkdownRenderer/MarkdownView`` to render it like native text. Your users can select it across paragraphs, tables and code blocks, and navigate its headings, links and tables with VoiceOver. The text follows the text size, writing direction and appearance they have set on their device.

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

In UIKit and AppKit, use a ``/MarkdownRenderer/MarkdownTextView``.

The library supports CommonMark and GitHub's extensions: tables, task lists, strikethrough, automatic links and footnotes. HTML tags that format text, such as `<br>` and `<sub>`, work as well. All other HTML is shown as text unless you provide a view for it, see <doc:ShowingYourOwnViews>.

Two features are off by default. Enable them with package traits:

- `Math` renders LaTeX formulas between `$…$`, `$$…$$`, `\(…\)` and `\[…\]`, see <doc:PlatformDifferences>.
- `SyntaxHighlighting` adds colors to code blocks, see <doc:HighlightingCode>.

## Topics

### Essentials

- <doc:UsingUIKitAndAppKit>
- <doc:PlatformDifferences>

### Conversations

- <doc:ShowingConversations>
- <doc:ShowingUntrustedText>

### Appearance

- <doc:StylingDocuments>
- <doc:HighlightingCode>
- <doc:ShowingYourOwnViews>
- <doc:LoadingImages>

### Selection and highlights

- <doc:HighlightingText>
- <doc:ExtendingTheSelectionMenu>

### Targets

The package consists of two targets. Import `MarkdownRenderer`, which also gives you everything from `MarkdownRendererCore`.

- ``/MarkdownRenderer``
- ``/MarkdownRendererCore``
