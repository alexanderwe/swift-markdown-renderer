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

Check which features you can use on each platform.

## Overview

You need version 26 or later of each platform.

|                                                                                                    |iOS, iPadOS, visionOS            |macOS                                              |tvOS                                                                   |watchOS                                      |
|----------------------------------------------------------------------------------------------------|---------------------------------|---------------------------------------------------|-----------------------------------------------------------------------|---------------------------------------------|
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownView``    |Yes                              |Yes                                                |Yes                                                                    |Yes                                          |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownTextView``|Yes                              |Yes                                                |Yes                                                                    |No                                           |
|Text selection and copying                                                                          |Yes                              |Yes                                                |No                                                                     |No                                           |
|Custom commands in the selection menu                                                               |Yes                              |Yes                                                |No                                                                     |No                                           |
|Removing system commands from the selection menu                                                    |Yes                              |Yes                                                |No                                                                     |No                                           |
|Context menus for parts of a text, such as links                                                    |Yes, with a preview              |Yes, without a preview                             |With the remote and a preview, but not for images within a line of text|No                                           |
|Your own actions for taps on parts of a text                                                        |Yes                              |Yes                                                |With the remote, but not for images within a line of text              |Yes, but not for images within a line of text|
|Highlights, and scrolling to them                                                                   |Yes                              |Yes                                                |Yes                                                                    |No                                           |
|System find bar                                                                                     |With your own `UIFindInteraction`|If the view is the document view of its scroll view|No                                                                     |No                                           |
|Wide tables scroll sideways                                                                         |Yes                              |Yes                                                |With the remote                                                        |Yes                                          |
|Wide code scrolls sideways                                                                          |Yes                              |Yes                                                |With the remote                                                        |No, lines wrap                               |
|Streaming animations                                                                                |Yes                              |Yes                                                |Yes                                                                    |No                                           |
|Custom views for blocks                                                                             |Yes                              |Yes                                                |Yes                                                                    |Yes                                          |
|Animated images                                                                                     |Yes                              |Yes                                                |Yes                                                                    |Not within a line of text, and no WebP files |
|Button to pause animated images                                                                     |Yes                              |Yes                                                |No                                                                     |No                                           |
|Syntax highlighting with the trait `SyntaxHighlighting`                                             |Yes                              |Yes                                                |Yes                                                                    |Yes                                          |
|Formulas with the trait `Math`                                                                      |Yes                              |Yes                                                |LaTeX source                                                           |LaTeX source                                 |

tvOS and watchOS have no pasteboard, so there is no text selection, and code blocks have no copy button. watchOS also has no text system for custom layouts, so the view is made of SwiftUI `Text` views there.

On all platforms, you can’t highlight text inside your custom block views, because the library doesn’t know where that text is.

### Formulas

SwiftMath draws the formulas. It contains several megabytes of fonts, so it isn’t included by default. To include it, enable the trait `Math` where you declare the dependency:

```
.package(url: "…", .upToNextMinor(from: "…"), traits: ["Math"])
```

To use another font for your formulas, pass a renderer to [`markdownMathRenderer(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownMathRenderer(_:)), for example `SwiftMathRenderer(font: .euler)`. In UIKit and AppKit, set [`mathRenderer`](/documentation/MarkdownRenderer/MarkdownTextView/mathRenderer). You can choose from these fonts:

|Font                                        |Look                                             |
|--------------------------------------------|-------------------------------------------------|
|`latinModern`                               |The font of LaTeX documents, and the default     |
|`xits`, `termes`                            |Similar to Times. `xits` has more symbols        |
|`asana`                                     |Similar to Palatino                              |
|`garamond`                                  |Similar to Garamond                              |
|`libertinus`, `kpLight`                     |Other fonts with serifs. `kpLight` has thin lines|
|`euler`                                     |Upright letters that look like handwriting       |
|`kpSans`, `firaSans`, `leteSans`, `notoSans`|Without serifs, so they match the system font    |

A formula always has the color of the text around it, so commands such as `\color` have no effect. If your app also uses SwiftMath itself, keep in mind that the renderer sets `MTLayoutConventions.current` to `.tex`, which changes the layout of your own formulas as well.

If you don’t want formulas at all, set [`parsesMath`](/documentation/MarkdownRendererCore/MarkdownParsingOptions/parsesMath) to `false`. Dollar signs then always stay text:

```swift
MarkdownView(text)
    .markdownParsingOptions(MarkdownParsingOptions(parsesMath: false))
```

SwiftMath doesn’t support tvOS and watchOS. To show formulas on tvOS, or to draw them differently on another platform, implement your own [`MarkdownMathRenderer`](/documentation/MarkdownRenderer/MarkdownMathRenderer) and set it with the same modifier. On watchOS, formulas always appear as LaTeX source.