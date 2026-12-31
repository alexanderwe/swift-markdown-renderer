<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/StylingDocuments",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Styling documents"
}
-->

# Styling documents

Match the look of your app with standard modifiers, a theme, and styles for tables and code blocks.

## Overview

Start with the modifiers you know from `Text`. The font, its design and weight, the line spacing, the alignment and the tint all affect a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView), and Dynamic Type keeps working:

```swift
MarkdownView(document)
    .font(.callout)
    .fontDesign(.serif)
    .lineSpacing(3)
    .tint(.purple)
```

SwiftUI keeps the values of some modifiers to itself, so a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) can’t read them. Use these instead:

- Instead of `foregroundStyle(_:)`, set ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownTheme/Text-swift.struct/color``.
- Instead of `textSelection(_:)`, use ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/SwiftUICore/View/markdownTextSelection(_:)``.
- Instead of `tint(_:)` on macOS, set ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownTheme/Text-swift.struct/linkColor``.

### Change colors, sizes and spacing

A [`MarkdownTheme`](/documentation/MarkdownRenderer/MarkdownTheme) controls everything the standard modifiers don’t. Start with the default theme and change what you need:

```swift
var theme = MarkdownTheme.default
theme.text.color = .indigo
theme.headings.design = .serif
theme.blockQuote.barColor = .indigo
theme.blockSpacing = 16
```

Apply the theme with [`markdownTheme(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownTheme(_:)), either to a single view or to a whole screen. Choose colors that adapt to dark mode and increased contrast, like those in the default theme.

### Style tables

Choose one of the four built-in styles: [`automatic`](/documentation/MarkdownRenderer/MarkdownTableStyle/automatic), [`grid`](/documentation/MarkdownRenderer/MarkdownTableStyle/grid), [`striped`](/documentation/MarkdownRenderer/MarkdownTableStyle/striped) or [`plain`](/documentation/MarkdownRenderer/MarkdownTableStyle/plain). To create your own, return the appearance of the table and of its cells:

```swift
struct InvoiceTableStyle: MarkdownTableStyle {
    func tableAppearance(configuration: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(border: .separator, cornerRadius: 12, rowSeparator: .separator)
    }

    func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(
            background: configuration.isHeader ? .blue.opacity(0.15) : nil,
            fontWeight: configuration.isHeader ? .semibold : nil
        )
    }
}
```

A style describes the table with values instead of views. The text therefore stays part of the selection, VoiceOver still finds rows and columns, and long tables scroll as fast as text.

To decide what happens to a table that is too wide, set a [`MarkdownTableLayout`](/documentation/MarkdownRenderer/MarkdownTableLayout). The table can scroll, extend beyond the view, or wrap its text.

### Style code blocks

A [`MarkdownCodeBlockStyle`](/documentation/MarkdownRenderer/MarkdownCodeBlockStyle) works the same way. You also use it to add a header with the language and a copy button:

```swift
struct TerminalStyle: MarkdownCodeBlockStyle {
    func codeBlockAppearance(configuration: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
        MarkdownCodeBlockAppearance(
            background: .black,
            textColor: .green,
            header: MarkdownCodeBlockAppearance.Header(color: .gray, separator: .separator)
        )
    }
}
```

Apply your styles to a single view or to a whole screen:

```swift
MarkdownView(document)
    .markdownTableStyle(InvoiceTableStyle())
    .markdownTableLayout(.wraps)
    .markdownCodeBlockStyle(TerminalStyle())
```

To change the colors of keywords, strings and comments, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingCode>.