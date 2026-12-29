<!--
{
  "availability" : [
    "iOS: 26.0 -",
    "iPadOS: 26.0 -",
    "macCatalyst: 26.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer",
  "metadataVersion" : "0.1.0",
  "role" : "Framework",
  "symbol" : {
    "kind" : "Framework",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "MarkdownRenderer"
  },
  "title" : "MarkdownRenderer"
}
-->

# MarkdownRenderer

The views that show Markdown, and everything that changes their appearance and behavior.

## Overview

Use a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) in SwiftUI and a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) in UIKit and AppKit. The document they show is a [`MarkdownDocument`](/documentation/MarkdownCore/MarkdownDocument), which comes with `import MarkdownRenderer`.

## Topics

### Essentials

[`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)

Shows Markdown with text that can be selected across all paragraphs, code blocks and tables.

[`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView)

Shows a Markdown document. Its text can be selected across all paragraphs, code blocks and tables.

### Conversations

[`MarkdownStream`](/documentation/MarkdownRenderer/MarkdownStream)

Markdown that is received piece by piece, such as the answer of a language model.

[`MarkdownStreamingAnimation`](/documentation/MarkdownRenderer/MarkdownStreamingAnimation)

Defines how text appears that arrives while a message is streamed.

### Appearance

[`MarkdownTheme`](/documentation/MarkdownRenderer/MarkdownTheme)

The colors, fonts and distances used to render a Markdown document.

[`MarkdownTableStyle`](/documentation/MarkdownRenderer/MarkdownTableStyle)

Defines how tables look.

[`MarkdownTableLayout`](/documentation/MarkdownRenderer/MarkdownTableLayout)

Defines what happens if a table is wider than the available space.

[`MarkdownCodeBlockStyle`](/documentation/MarkdownRenderer/MarkdownCodeBlockStyle)

Defines how code blocks look.

[`MarkdownStroke`](/documentation/MarkdownRenderer/MarkdownStroke)

A line around a table or a code block, or between their parts.

### Code

[`MarkdownSyntaxColors`](/documentation/MarkdownRenderer/MarkdownSyntaxColors)

The colors for the parts of the code in a code block.

[`MarkdownSyntaxHighlighter`](/documentation/MarkdownRenderer/MarkdownSyntaxHighlighter)

Finds the keywords, strings, comments and so on in the code of code blocks.

[`MarkdownSyntaxToken`](/documentation/MarkdownRenderer/MarkdownSyntaxToken)

A part of the code that can have a color of its own.

### Your own views

[`MarkdownBlockType`](/documentation/MarkdownRenderer/MarkdownBlockType)

The blocks that an app can show with a view of its own.

[`MarkdownCustomBlock`](/documentation/MarkdownRenderer/MarkdownCustomBlock)

A block that is shown by a view of the app.

### Images, formulas and links

[`MarkdownImageLoader`](/documentation/MarkdownRenderer/MarkdownImageLoader)

Provides the images of a document.

[`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader)

Downloads images and prepares them for the screen. Views use it if no other loader is set.

[`MarkdownMathRenderer`](/documentation/MarkdownRenderer/MarkdownMathRenderer)

Turns LaTeX formulas into images.

### Selection and highlights

[`MarkdownTextSelectability`](/documentation/MarkdownRenderer/MarkdownTextSelectability)

Whether people can select text.

[`MarkdownTextSelection`](/documentation/MarkdownRenderer/MarkdownTextSelection)

The text that is selected in a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) when somebody opens the menu for it.

[`MarkdownMenuButton`](/documentation/MarkdownRenderer/MarkdownMenuButton)

A command in the menu for selected text, see [`markdownEditMenu(menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenu(menu:)).

[`MarkdownMenu`](/documentation/MarkdownRenderer/MarkdownMenu)

A submenu in the menu for selected text, see [`markdownEditMenu(menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenu(menu:)).

[`MarkdownSystemCommands`](/documentation/MarkdownRenderer/MarkdownSystemCommands)

The commands of the system in the menu for selected text.

[`MarkdownHighlight`](/documentation/MarkdownRenderer/MarkdownHighlight)

A part of the text with a background, such as the match of a search or a quote.

[`MarkdownHighlightAppearance`](/documentation/MarkdownRenderer/MarkdownHighlightAppearance)

How a [`MarkdownHighlight`](/documentation/MarkdownRenderer/MarkdownHighlight) looks.

