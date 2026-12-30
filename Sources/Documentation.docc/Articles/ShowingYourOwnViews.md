# Showing your own views

Replace certain blocks, such as diagrams or charts, with a SwiftUI view.

## Overview

Some blocks are more than text. A code block in the language `chart` could be a chart, and a table could be sortable. Use ``/MarkdownRenderer/SwiftUICore/View/markdownBlockView(for:content:)`` to show such blocks with a view of your own:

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

A ``/MarkdownRenderer/MarkdownBlockType`` stands for all code blocks, those in one language, tables, images on a line of their own, formulas, or HTML. The ``/MarkdownRenderer/MarkdownCustomBlock`` contains the parsed block and its source.

In UIKit and AppKit, call ``/MarkdownRenderer/MarkdownTextView/setBlockView(for:content:)``.

### Show HTML

Tags that only format text have an effect: `<br>`, `<sub>`, `<sup>`, `<kbd>`, `<u>`, `<ins>`, and those for bold, italic and deleted text. ``/MarkdownCore/MarkdownParsingOptions/parsesInlineHTML`` turns this off.

All other HTML is shown as text. Choose the elements your app knows, and the rest stays as it is:

```swift
MarkdownView(text)
    .markdownBlockView(for: .html(element: "details")) { block in
        DetailsView(html: block.content)
    }
```

With ``/MarkdownRenderer/MarkdownBlockType/html``, your view gets everything, also comments and closing tags.

- The library does not interpret HTML. The view gets the source and has to read the attributes itself.
- Only HTML on lines of its own is a block, but not `<kbd>` in a sentence.
- An empty line ends most blocks of HTML. If there are some within `<details>`, the element consists of several blocks, with Markdown between them.

> Important: HTML can contain scripts, and load something from any server. Do not simply show it in a web view if it comes from other people or from a language model.

### Choose the right tool

A view of your own costs more than a block the library draws, and its text cannot be selected. If only the look should be different, create a ``/MarkdownRenderer/MarkdownTableStyle`` or a ``/MarkdownRenderer/MarkdownCodeBlockStyle`` instead, see <doc:StylingDocuments>.

### What to expect

- The view gets the available width and decides about its height. A view without a height of its own, such as a chart, needs a `frame(height:)`.
- Only views near the visible area exist. A view keeps its state while its block is still being received, but loses it after it was far away for some time.
- People can only select the block as a whole. Copying it gives the original text.
- The view handles touches, the keyboard focus and accessibility itself. Give it a label if it does not consist of text.
- Another ``/MarkdownRenderer/MarkdownView`` in the view shows all blocks as usual.
