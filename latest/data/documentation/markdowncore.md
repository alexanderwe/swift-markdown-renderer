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
  "identifier" : "/documentation/MarkdownCore",
  "metadataVersion" : "0.1.0",
  "role" : "Framework",
  "symbol" : {
    "kind" : "Framework",
    "modules" : [
      "MarkdownCore"
    ],
    "preciseIdentifier" : "MarkdownCore"
  },
  "title" : "MarkdownCore"
}
-->

# MarkdownCore

The parser and the document model, without any user interface.

## Overview

You do not have to import this target. `MarkdownRenderer` exports it, so its types are available together with the views.

A [`MarkdownDocument`](/documentation/MarkdownCore/MarkdownDocument) is the result of parsing a Markdown source. It contains the blocks, the text on screen, and the connection between this text and the source.

## Topics

### Essentials

[`MarkdownDocument`](/documentation/MarkdownCore/MarkdownDocument)

A parsed Markdown document.

[`MarkdownParsingOptions`](/documentation/MarkdownCore/MarkdownParsingOptions)

The syntax extensions that are recognized while parsing.

[`MarkdownIncrementalParser`](/documentation/MarkdownCore/MarkdownIncrementalParser)

Parses a Markdown source that arrives piece by piece.

### Structure of a document

[`MarkdownBlock`](/documentation/MarkdownCore/MarkdownBlock)

A structural element of a Markdown document, such as a paragraph or a table.

[`MarkdownInline`](/documentation/MarkdownCore/MarkdownInline)

A piece of text inside a block.

### Contents of blocks

[`MarkdownCodeBlock`](/documentation/MarkdownCore/MarkdownCodeBlock)

A fenced or indented block of code.

[`MarkdownList`](/documentation/MarkdownCore/MarkdownList)

An ordered, unordered or task list.

[`MarkdownTable`](/documentation/MarkdownCore/MarkdownTable)

A table with one header row.

[`MarkdownFootnote`](/documentation/MarkdownCore/MarkdownFootnote)

The content a footnote reference points to.

### Contents of text

[`MarkdownLink`](/documentation/MarkdownCore/MarkdownLink)

[`MarkdownImage`](/documentation/MarkdownCore/MarkdownImage)

