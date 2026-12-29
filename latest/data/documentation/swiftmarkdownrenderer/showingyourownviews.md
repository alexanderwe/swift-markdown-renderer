<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/ShowingYourOwnViews",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Showing your own views"
}
-->

# Showing your own views

Replace certain blocks, such as diagrams or charts, with a SwiftUI view.

## Overview

Some blocks are more than text. A code block in the language `chart` could be a chart, and a table could be sortable. Use [`markdownBlockView(for:content:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownBlockView(for:content:)) to show such blocks with a view of your own:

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

A [`MarkdownBlockType`](/documentation/MarkdownRenderer/MarkdownBlockType) stands for all code blocks, those in one language, tables, images on a line of their own, formulas, or HTML. The [`MarkdownCustomBlock`](/documentation/MarkdownRenderer/MarkdownCustomBlock) contains the parsed block and its source.

In UIKit and AppKit, call [`setBlockView(for:content:)`](/documentation/MarkdownRenderer/MarkdownTextView/setBlockView(for:content:)).

### Show HTML

HTML is shown as text. Choose the elements your app knows, and all others stay as they are:

```swift
MarkdownView(text)
    .markdownBlockView(for: .html(element: "details")) { block in
        DetailsView(html: block.content)
    }
```

With [`html`](/documentation/MarkdownRenderer/MarkdownBlockType/html), your view gets everything, also comments and closing tags.

- The library does not interpret HTML. The view gets the source and has to read the attributes itself.
- Only HTML on lines of its own is a block, but not `<kbd>` in a sentence.
- An empty line ends most blocks of HTML. If there are some within `<details>`, the element consists of several blocks, with Markdown between them.

> Important: HTML can contain scripts, and load something from any server. Do not simply show it in a web view if it comes from other people or from a language model.

### Choose the right tool

A view of your own costs more than a block the library draws, and its text cannot be selected. If only the look should be different, create a [`MarkdownTableStyle`](/documentation/MarkdownRenderer/MarkdownTableStyle) or a [`MarkdownCodeBlockStyle`](/documentation/MarkdownRenderer/MarkdownCodeBlockStyle) instead, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/StylingDocuments>.

### What to expect

- The view gets the available width and decides about its height. A view without a height of its own, such as a chart, needs a `frame(height:)`.
- Only views near the visible area exist. A view keeps its state while its block is still being received, but loses it after it was far away for some time.
- People can only select the block as a whole. Copying it gives the original text.
- The view handles touches, the keyboard focus and accessibility itself. Give it a label if it does not consist of text.
- Another ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownView`` in the view shows all blocks as usual.