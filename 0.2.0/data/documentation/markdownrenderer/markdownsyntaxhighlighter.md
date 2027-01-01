<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownSyntaxHighlighter",
  "metadataVersion" : "0.1.0",
  "role" : "Protocol",
  "symbol" : {
    "kind" : "Protocol",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A17SyntaxHighlighterP"
  },
  "title" : "MarkdownSyntaxHighlighter"
}
-->

# MarkdownSyntaxHighlighter

Finds the keywords, strings, comments and other parts of a code block that get their own color.

```
protocol MarkdownSyntaxHighlighter : Hashable, Sendable
```

## Overview

The highlighter is called on a background thread, so the code is visible before it has its colors. The colors themselves are
a part of the theme, see [`MarkdownSyntaxColors`](/documentation/MarkdownRenderer/MarkdownSyntaxColors).

Implement this protocol for a language that `TreeSitterHighlighter` does not know, and leave the others to it:

```swift
struct AppHighlighter: MarkdownSyntaxHighlighter {
    func tokens(in code: String, language: String) async -> [MarkdownSyntaxToken] {
        guard language == "sql" else {
            return await TreeSitterHighlighter().tokens(in: code, language: language)
        }
        return code.matches(of: /\b(SELECT|FROM|WHERE)\b/).map { match in
            MarkdownSyntaxToken(NSRange(match.range, in: code), kind: .keyword)
        }
    }
}
```

Results are kept and shared by all views whose highlighters are equal. Structures get the `Hashable` conformance for free if
all their properties are hashable. Classes and actors are compared by their identity.