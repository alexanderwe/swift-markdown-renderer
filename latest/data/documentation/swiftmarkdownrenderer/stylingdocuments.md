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

Match your app with standard modifiers, a theme, and styles for tables and code blocks.

## Overview

Start with the modifiers you know from `Text`. The font, its design and weight, the line spacing, the alignment and the tint all have an effect on a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView), and Dynamic Type keeps working:

```swift
MarkdownView(document)
    .font(.callout)
    .fontDesign(.serif)
    .lineSpacing(3)
    .tint(.purple)
```

SwiftUI does not tell other views about some modifiers. Instead of `foregroundStyle(_:)`, use the theme. Instead of `textSelection(_:)`, use [`markdownTextSelection(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownTextSelection(_:)). On macOS, the tint has no effect on links, so set [`linkColor`](/documentation/MarkdownRenderer/MarkdownTheme/Text-swift.struct/linkColor).

### Change colors, sizes and distances

A [`MarkdownTheme`](/documentation/MarkdownRenderer/MarkdownTheme) contains everything that is not a matter of the font. Change a copy of the standard theme:

```swift
var theme = MarkdownTheme.default
theme.text.color = .indigo
theme.headings.design = .serif
theme.blockQuote.barColor = .indigo
theme.blockSpacing = 16
```

Apply it with [`markdownTheme(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownTheme(_:)), to a single view or to the whole screen. Use colors that adapt to the dark appearance and to increased contrast, as the standard theme does.

### Style tables

There are four styles: [`automatic`](/documentation/MarkdownRenderer/MarkdownTableStyle/automatic), [`grid`](/documentation/MarkdownRenderer/MarkdownTableStyle/grid), [`striped`](/documentation/MarkdownRenderer/MarkdownTableStyle/striped) and [`plain`](/documentation/MarkdownRenderer/MarkdownTableStyle/plain). Create your own one by returning the appearance of the table and of its cells:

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

A style describes a table with values and not with views. Its text therefore stays a part of the selection, VoiceOver still finds rows and columns, and long tables scroll as fast as text.

The [`MarkdownTableLayout`](/documentation/MarkdownRenderer/MarkdownTableLayout) decides what happens to a table that is too wide: it scrolls, extends beyond the view, or wraps its text.

### Style code blocks

A [`MarkdownCodeBlockStyle`](/documentation/MarkdownRenderer/MarkdownCodeBlockStyle) works in the same way. It also decides whether there is a header with the language and a button that copies the code:

```swift
struct TerminalStyle: MarkdownCodeBlockStyle {
    func codeBlockAppearance(configuration: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
        MarkdownCodeBlockAppearance(
            background: .black,
            color: .green,
            header: MarkdownCodeBlockAppearance.Header(color: .gray, separator: .separator)
        )
    }
}
```

Keywords, strings and comments can have their own colors. See <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingCode>.