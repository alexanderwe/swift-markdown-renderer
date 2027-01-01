<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/HighlightingCode",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Highlighting code"
}
-->

# Highlighting code

Show the keywords, strings and comments of your code blocks in color.

## Overview

The library can highlight code in 17 languages. The parsers add about 14 MB to your app, or 1.5 MB compressed, so they aren’t included by default. To include them, enable the trait `SyntaxHighlighting` where you declare the dependency:

```
.package(url: "…", .upToNextMinor(from: "…"), traits: ["SyntaxHighlighting"])
```

In Xcode, select your project, open the *Package Dependencies* tab and enable the trait in the *Traits* column. All views then highlight code in these languages:

Bash, C, CSS, Diff, Go, HTML, Java, JavaScript, JSON, Python, Ruby, Rust, Swift, TOML, TSX, TypeScript, YAML

The first word after the opening fence determines the language. Short forms such as `js`, `py` and `sh` work as well. JSX is part of JavaScript, and XML uses the rules of HTML. Code in other languages, or without a language, keeps a single color.

### Choose the colors

The colors are part of the theme and adapt to dark mode and increased contrast. Change individual colors, or start without any:

```swift
var theme = MarkdownTheme.default
theme.codeBlock.syntaxColors.keyword = .pink
theme.codeBlock.syntaxColors.comment = .secondary

var quietTheme = MarkdownTheme.default
quietTheme.codeBlock.syntaxColors = .plain
quietTheme.codeBlock.syntaxColors.comment = .secondary
```

Your own [`MarkdownCodeBlockStyle`](/documentation/MarkdownRenderer/MarkdownCodeBlockStyle) can bring its own colors. If it only sets the text color, such as green on black, all code uses that color, because the colors of the theme might be unreadable on your background.

### Turn off highlighting for a view

To keep the code of a single view in one color, remove its highlighter:

```swift
MarkdownView(document)
    .markdownSyntaxHighlighter(nil)
```

In UIKit and AppKit, set [`syntaxHighlighter`](/documentation/MarkdownRenderer/MarkdownTextView/syntaxHighlighter) to `nil`.

### Add a language

To support another language, implement a [`MarkdownSyntaxHighlighter`](/documentation/MarkdownRenderer/MarkdownSyntaxHighlighter). This also works without the trait. Return the ranges of the tokens and what they mean, and the theme provides their colors:

```swift
struct AppHighlighter: MarkdownSyntaxHighlighter {
    func tokens(in code: String, language: String) async -> [MarkdownSyntaxToken] {
        guard language == "sql" else {
            // Only exists with the trait.
            return await TreeSitterHighlighter().tokens(in: code, language: language)
        }
        return code.matches(of: /\b(SELECT|FROM|WHERE)\b/).map { match in
            MarkdownSyntaxToken(NSRange(match.range, in: code), kind: .keyword)
        }
    }
}

MarkdownView(document)
    .markdownSyntaxHighlighter(AppHighlighter())
```

### What to expect

- **Text appears immediately.** Code is parsed in the background, starting with the visible blocks. It gets its colors a moment later, without moving. If you want them to be there from the start, call ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRendererCore/MarkdownDocument/prepareLayout(width:in:)`` first.
- **Highlighting works while text is streaming.** Only the block that is growing is parsed again, and parsing continues from the previous result.
- **Very large code stays in one color.** This applies to code with more than 200,000 characters, code that takes longer than half a second to parse, and single lines with more than 5,000 characters. Unusual input can’t slow down your app this way.

### How it works

1. TextKit 2 lays out the code and draws it in a single color, like any other text.
1. Tree-sitter parses the code in the background and finds keywords, strings, comments and so on.
1. Core Text redraws the lines in color at their existing positions. The layout doesn’t change, and TextKit still handles the selection.

Core Text takes over the drawing because TextKit needs two to four times as long for colored code. On watchOS, where TextKit isn’t available, SwiftUI draws the colors.