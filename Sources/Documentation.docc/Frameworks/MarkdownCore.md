# ``MarkdownCore``

The parser and the document model, without any user interface.

## Overview

You do not have to import this target. `MarkdownRenderer` exports it, so its types are available together with the views.

A ``MarkdownDocument`` is the result of parsing a Markdown source. It contains the blocks, the text on screen, and the connection between this text and the source.

## Topics

### Essentials

- ``MarkdownDocument``
- ``MarkdownParsingOptions``
- ``MarkdownIncrementalParser``

### Structure of a document

- ``MarkdownBlock``
- ``MarkdownInline``

### Contents of blocks

- ``MarkdownCodeBlock``
- ``MarkdownList``
- ``MarkdownTable``
- ``MarkdownFootnote``

### Contents of text

- ``MarkdownLink``
- ``MarkdownImage``
