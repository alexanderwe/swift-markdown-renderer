<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/PlatformDifferences",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Platform differences"
}
-->

# Platform differences

Find out what works on which platform.

## Overview

All platforms need version 26 or later.

|                                                                                                    |iOS, iPadOS, visionOS                |macOS                                              |tvOS           |watchOS       |
|----------------------------------------------------------------------------------------------------|-------------------------------------|---------------------------------------------------|---------------|--------------|
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownView``    |Yes                                  |Yes                                                |Yes            |Yes           |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownTextView``|Yes                                  |Yes                                                |Yes            |No            |
|Text selection and copying                                                                          |Yes                                  |Yes                                                |No             |No            |
|Your own commands in the menu for selected text                                                     |Yes                                  |Yes                                                |No             |No            |
|Removing commands of the system from this menu                                                      |Yes                                  |Yes                                                |No             |No            |
|Highlights, and scrolling to them                                                                   |Yes                                  |Yes                                                |Yes            |No            |
|Find bar of the system                                                                              |With a `UIFindInteraction` of the app|If the view is the document view of its scroll view|No             |No            |
|Wide tables scroll sideways                                                                         |Yes                                  |Yes                                                |With the remote|Yes           |
|Wide code scrolls sideways                                                                          |Yes                                  |Yes                                                |With the remote|No, lines wrap|
|Streaming animations                                                                                |Yes                                  |Yes                                                |Yes            |No            |
|Your own views for blocks                                                                           |Yes                                  |Yes                                                |Yes            |Yes           |
|Code colors with the trait `SyntaxHighlighting`                                                     |Yes                                  |Yes                                                |Yes            |Yes           |
|Formulas with the trait `Math`                                                                      |Yes                                  |Yes                                                |LaTeX source   |LaTeX source  |

tvOS and watchOS have no pasteboard, so there is no text selection and no button that copies code. watchOS has no text system for custom layouts. The view consists of SwiftUI texts there. The library cannot highlight text inside of your own views for blocks, because it does not know where that text is.

### Formulas

SwiftMath draws the formulas. It is not part of the package by default, because it contains several megabytes of fonts. Turn on the trait `Math` where you declare the dependency:

```
.package(url: "…", from: "…", traits: ["Math"])
```

SwiftMath does not support tvOS and watchOS. You can show formulas there, or draw them differently on all platforms, with your own [`MarkdownMathRenderer`](/documentation/MarkdownRenderer/MarkdownMathRenderer).