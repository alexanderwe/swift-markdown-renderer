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

Give the keywords, strings and comments in code blocks their own colors.

## Overview

The library contains the parsers of 17 languages. They take up about 14 MB in an app, or 1.5 MB compressed, so they are not part of the package by default. Turn on the trait `SyntaxHighlighting` where you declare the dependency:

```
.package(url: "…", from: "…", traits: ["SyntaxHighlighting"])
```

In Xcode, select the project, then the tab *Package Dependencies*, and turn on the trait in the column *Traits*. Nothing else is necessary. Every view then highlights the code in these languages:

Bash, C, CSS, Diff, Go, HTML, Java, JavaScript, JSON, Python, Ruby, Rust, Swift, TOML, TSX, TypeScript, YAML

The language is the first word after the opening fence, also in a short form such as `js`, `py` or `sh`. JSX is a part of JavaScript, and XML uses the rules of HTML. Code in other languages, or without a language, stays as it is.

### Choose the colors

The colors are a part of the theme. They adapt to the dark appearance and to increased contrast. Change some of them, or start without any:

```swift
var theme = MarkdownTheme.default
theme.codeBlock.syntaxColors.keyword = .pink
theme.codeBlock.syntaxColors.comment = .secondary

var quietTheme = MarkdownTheme.default
quietTheme.codeBlock.syntaxColors = .plain
quietTheme.codeBlock.syntaxColors.comment = .secondary
```

A [`MarkdownCodeBlockStyle`](/documentation/MarkdownRenderer/MarkdownCodeBlockStyle) can have colors of its own. If it only sets the color of the text, such as green on black, all of the code gets this color, because those of the theme could be unreadable on its background.

### Turn it off for a view

```swift
MarkdownView(document)
    .markdownSyntaxHighlighter(nil)
```

A [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) has the property `syntaxHighlighter` for this.

### Add a language

Implement a [`MarkdownSyntaxHighlighter`](/documentation/MarkdownRenderer/MarkdownSyntaxHighlighter), which also works without the trait. It returns the ranges of the parts that have a meaning, and the theme decides about their colors:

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

- **The text comes first.** Code is parsed in the background, starting with the visible blocks. It appears at once and gets its colors a moment later, without moving. After ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownCore/MarkdownDocument/prepareLayout(width:in:)``, it has them from the beginning.
- **Text that is still being written** has colors, too. Only the block that grows is parsed again, and it continues from the previous result.
- **There are limits.** Code with more than 200,000 characters, and code that takes longer than half a second, stays as it is. A single line with more than 5,000 characters has one color. A model or another person can therefore not slow down the app with unusual code.