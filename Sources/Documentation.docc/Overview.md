# Swift Markdown Renderer Documentation

@Metadata {
    @TechnologyRoot
}

Native Markdown for SwiftUI, UIKit and AppKit, made for long conversations and text that is still being written.

## Overview

``/MarkdownRenderer/MarkdownView`` shows a Markdown source like the text of the system: people can select it across paragraphs, tables and code blocks, VoiceOver knows its headings, links and tables, and it follows the text size, the writing direction and the appearance of the device.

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

It supports CommonMark and the extensions of GitHub: tables, task lists, strikethrough, automatic links and footnotes. Tags that only format text, such as `<br>` and `<sub>`, have an effect. All other HTML is shown as text, or by a view of your own. Formulas between `$…$`, `$$…$$`, `\(…\)` and `\[…\]` are drawn if the package trait `Math` is turned on, see <doc:PlatformDifferences>. With the trait `SyntaxHighlighting`, code blocks have colors, see <doc:HighlightingCode>.

In UIKit and AppKit, use a ``/MarkdownRenderer/MarkdownTextView``.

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

### Selection and highlights

- <doc:HighlightingText>
- <doc:ExtendingTheSelectionMenu>

### Targets

The package consists of two targets. Apps import `MarkdownRenderer`, which also contains everything from `MarkdownCore`.

- ``/MarkdownRenderer``
- ``/MarkdownCore``
