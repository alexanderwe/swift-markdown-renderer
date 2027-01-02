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

Show Markdown in your app, and customize its appearance and behavior.

## Overview

Use a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) in SwiftUI and a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) in UIKit and AppKit. Both show a [`MarkdownDocument`](/documentation/MarkdownRendererCore/MarkdownDocument), which you also get with `import MarkdownRenderer`.

## Topics

### Essentials

[`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)

Shows Markdown with text that can be selected across all paragraphs, code blocks and tables.

[`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView)

Shows a Markdown document. Its text can be selected across all paragraphs, code blocks and tables.

[`MarkdownTextViewDelegate`](/documentation/MarkdownRenderer/MarkdownTextViewDelegate)

Receives events of a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView).

### Streaming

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

Finds the keywords, strings, comments and other parts of a code block that get their own color.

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

Downloads images and prepares them for the screen.

[`MarkdownImageSession`](/documentation/MarkdownRenderer/MarkdownImageSession)

Downloads the files for a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader).

[`MarkdownImageRequest`](/documentation/MarkdownRenderer/MarkdownImageRequest)

A file that a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) needs.

[`MarkdownLoadedImage`](/documentation/MarkdownRenderer/MarkdownLoadedImage)

An image together with its scale. The images of a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) can also be animated.

[`MarkdownImageError`](/documentation/MarkdownRenderer/MarkdownImageError)

The reasons why an image cannot be shown.

[`MarkdownMathRenderer`](/documentation/MarkdownRenderer/MarkdownMathRenderer)

Turns LaTeX formulas into images.

### Menus and actions

[`MarkdownItemType`](/documentation/MarkdownRenderer/MarkdownItemType)

The parts of a text that an app can add a context menu or an action to.

[`MarkdownImageType`](/documentation/MarkdownRenderer/MarkdownImageType)

Tells the large images of a text from the small ones in its sentences, see [`image(type:)`](/documentation/MarkdownRenderer/MarkdownItemType/image(type:)).

[`MarkdownTextItem`](/documentation/MarkdownRenderer/MarkdownTextItem)

A part of the text that the user interacts with, such as a link or an image.

[`AnyMarkdownTextItem`](/documentation/MarkdownRenderer/AnyMarkdownTextItem)

An item of any type, as the delegate of a text view receives it.

[`MarkdownItemContent`](/documentation/MarkdownRenderer/MarkdownItemContent)

What a [`MarkdownTextItem`](/documentation/MarkdownRenderer/MarkdownTextItem) is, for the delegate of a text view and for [`any`](/documentation/MarkdownRenderer/MarkdownItemType/any).

[`MarkdownPrimaryActionResult`](/documentation/MarkdownRenderer/MarkdownPrimaryActionResult)

Tells a view what to do after your action for an item has run, see
[`markdownPrimaryAction(for:perform:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownPrimaryAction(for:perform:)-4y04i).

### Selection and highlights

[`MarkdownTextSelectability`](/documentation/MarkdownRenderer/MarkdownTextSelectability)

Whether text can be selected.

[`MarkdownTextSelection`](/documentation/MarkdownRenderer/MarkdownTextSelection)

The text that is selected in a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) when the user opens the menu for it.

[`MarkdownMenuButton`](/documentation/MarkdownRenderer/MarkdownMenuButton)

A command in the menu for selected text or in the context menu of a part of the text, such as a link.

[`MarkdownMenuToggle`](/documentation/MarkdownRenderer/MarkdownMenuToggle)

A command that turns something on and off, in the menu for selected text or for a part of the text, such as a link.

[`MarkdownMenuShareLink`](/documentation/MarkdownRenderer/MarkdownMenuShareLink)

A command that shares something, in the menu for selected text or for a part of the text, such as an image.

[`MarkdownLinkCommands`](/documentation/MarkdownRenderer/MarkdownLinkCommands)

The usual commands for a link, which open, copy and share it.

[`MarkdownMenuSection`](/documentation/MarkdownRenderer/MarkdownMenuSection)

A group of commands that is separated from the others, in the menu for selected text or for a part of the text.

[`MarkdownMenu`](/documentation/MarkdownRenderer/MarkdownMenu)

A submenu in the menu for selected text or in the context menu of a part of the text, such as a link.

[`MarkdownSystemCommands`](/documentation/MarkdownRenderer/MarkdownSystemCommands)

The commands of the system in the menu for selected text.

[`MarkdownHighlight`](/documentation/MarkdownRenderer/MarkdownHighlight)

A part of the text with a background, such as the match of a search or a quote.

[`MarkdownHighlightAppearance`](/documentation/MarkdownRenderer/MarkdownHighlightAppearance)

How a [`MarkdownHighlight`](/documentation/MarkdownRenderer/MarkdownHighlight) looks.

