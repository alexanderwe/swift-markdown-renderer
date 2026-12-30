# Showing your own views

Replace blocks such as diagrams, charts or tables with your own SwiftUI views.

## Overview

Some blocks work better as a view than as text. For example, you can turn a code block in the language `chart` into a chart, or make a table sortable. Provide your view with ``/MarkdownRenderer/SwiftUICore/View/markdownBlockView(for:content:)``:

```swift
struct ReportView: View {
    let text: String
    let isComplete: Bool

    var body: some View {
        MarkdownView(text, isComplete: isComplete)
            .markdownBlockView(for: .codeBlock(language: "chart")) { block in
                if block.isComplete {
                    ChartView(source: block.content.code)
                } else {
                    ProgressView()
                }
            }
    }
}

struct ChartView: View {
    let source: String

    var body: some View {
        Text(source).frame(height: 200)
    }
}
```

Use a ``/MarkdownRenderer/MarkdownBlockType`` to choose which blocks to replace: all code blocks or only those in one language, tables, images on a line of their own, formulas, or HTML. Your closure receives a ``/MarkdownRenderer/MarkdownCustomBlock`` with the parsed block and its source.

In UIKit and AppKit, call ``/MarkdownRenderer/MarkdownTextView/setBlockView(for:content:)``.

### Show HTML

Tags that format text work without a view of your own:

| Tags | Effect |
|---|---|
| `<br>` | Starts a new line, also in a table cell |
| `<sub>`, `<sup>` | Subscript and superscript |
| `<kbd>` | Shows a key or a shortcut in the style of inline code |
| `<u>`, `<ins>` | Underlined text |
| `<b>`, `<strong>` | Bold text |
| `<i>`, `<em>` | Italic text |
| `<s>`, `<strike>`, `<del>` | Strikethrough |

Attributes are ignored, and a tag that is never closed stays text. If you want to show these tags as text, set ``/MarkdownRendererCore/MarkdownParsingOptions/parsesInlineHTML`` to `false`. Pass the options to ``/MarkdownRenderer/SwiftUICore/View/markdownParsingOptions(_:)``, or to ``/MarkdownRendererCore/MarkdownDocument/parse(_:options:)`` if you parse the text yourself.

All other HTML is shown as text. Provide a view for each element you want to support, and the rest stays as it is:

```swift
MarkdownView(text)
    .markdownBlockView(for: .html(element: "details")) { block in
        DetailsView(html: block.content)
    }
```

To handle all HTML yourself, including comments and closing tags, use ``/MarkdownRenderer/MarkdownBlockType/html``.

- The library doesn't interpret HTML. You receive the source and have to read the attributes yourself.
- Only HTML on lines of its own is a block. You can't replace HTML within a sentence, such as `<span>`, and lines with nothing but `<br>` become empty lines.
- An empty line ends most HTML blocks. If a `<details>` element contains empty lines, you receive several blocks, with Markdown between them.

> Important: HTML can contain scripts and load content from any server. Don't pass it to a web view unchecked if it comes from other users or from a language model.

### Choose between a view and a style

A custom view costs more than a block the library draws, and users can't select the text in it. If you only want to change the appearance, create a ``/MarkdownRenderer/MarkdownTableStyle`` or a ``/MarkdownRenderer/MarkdownCodeBlockStyle`` instead, see <doc:StylingDocuments>.

### What to expect

- Your view gets the available width and decides its own height. If it has no height of its own, like a chart, add a `frame(height:)`.
- Only views near the visible area exist. Your view keeps its state while its block is still streaming, but loses it after being far away for some time.
- Users can only select the block as a whole. Copying it gives them the original text.
- Your view handles touches, keyboard focus and accessibility itself. If it doesn't consist of text, give it an accessibility label.
- If you use another ``/MarkdownRenderer/MarkdownView`` inside your view, it doesn't inherit your custom block views.
