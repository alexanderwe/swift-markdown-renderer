# ``MarkdownRendererCore``

Parse Markdown and work with its structure, without any user interface.

## Overview

You don't have to import this target yourself. `MarkdownRenderer` exports it, so you get its types together with the views.

When you parse Markdown, you get a ``MarkdownDocument``. It contains the blocks and the text on screen, and it can map ranges of this text to the source and back.

## Topics

### Essentials

- ``MarkdownDocument``
- ``MarkdownParsingOptions``
- ``MarkdownIncrementalParser``

### Structure of a document

- ``MarkdownBlock``
- ``MarkdownInline``

### Contents of blocks

- ``MarkdownHeading``
- ``MarkdownCodeBlock``
- ``MarkdownList``
- ``MarkdownTable``
- ``MarkdownFootnote``

### Contents of text

- ``MarkdownLink``
- ``MarkdownImage``
