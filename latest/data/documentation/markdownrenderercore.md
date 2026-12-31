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
  "identifier" : "/documentation/MarkdownRendererCore",
  "metadataVersion" : "0.1.0",
  "role" : "Framework",
  "symbol" : {
    "kind" : "Framework",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "MarkdownRendererCore"
  },
  "title" : "MarkdownRendererCore"
}
-->

# MarkdownRendererCore

Parse Markdown and work with its structure, without any user interface.

## Overview

You don’t have to import this target yourself. `MarkdownRenderer` exports it, so you get its types together with the views.

When you parse Markdown, you get a [`MarkdownDocument`](/documentation/MarkdownRendererCore/MarkdownDocument). It contains the blocks and the text on screen, and it can map ranges of this text to the source and back.

## Topics

### Essentials

[`MarkdownDocument`](/documentation/MarkdownRendererCore/MarkdownDocument)

A parsed Markdown document.

[`MarkdownParsingOptions`](/documentation/MarkdownRendererCore/MarkdownParsingOptions)

The syntax extensions that are recognized while parsing.

[`MarkdownIncrementalParser`](/documentation/MarkdownRendererCore/MarkdownIncrementalParser)

Parses a Markdown source that arrives piece by piece.

### Structure of a document

[`MarkdownBlock`](/documentation/MarkdownRendererCore/MarkdownBlock)

A structural element of a Markdown document, such as a paragraph or a table.

[`MarkdownInline`](/documentation/MarkdownRendererCore/MarkdownInline)

A piece of text inside a block.

### Contents of blocks

[`MarkdownHeading`](/documentation/MarkdownRendererCore/MarkdownHeading)

The title of a section.

[`MarkdownCodeBlock`](/documentation/MarkdownRendererCore/MarkdownCodeBlock)

A fenced or indented block of code.

[`MarkdownList`](/documentation/MarkdownRendererCore/MarkdownList)

An ordered, unordered or task list.

[`MarkdownTable`](/documentation/MarkdownRendererCore/MarkdownTable)

A table with one header row.

[`MarkdownFootnote`](/documentation/MarkdownRendererCore/MarkdownFootnote)

The content a footnote reference points to.

### Contents of text

[`MarkdownLink`](/documentation/MarkdownRendererCore/MarkdownLink)

A link and the text that opens it.

[`MarkdownImage`](/documentation/MarkdownRendererCore/MarkdownImage)

An image as it is written in the source. A view loads it when it is needed.

