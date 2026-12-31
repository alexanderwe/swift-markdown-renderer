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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownBlockType/html",
  "metadataVersion" : "0.1.0",
  "role" : "Type Property",
  "symbol" : {
    "kind" : "Type Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A9BlockTypeVAASSRszrlE4htmlACySSGvpZ"
  },
  "title" : "html"
}
-->

# html

All HTML on lines of its own, except for elements with a view of their own. The content is the HTML source.

```
static var html: `Self` { get }
```

## Discussion

Without a view, HTML is shown as text. HTML next to text is not included, such as `<kbd>` in a sentence. Neither are
lines with nothing but `<br>`, which are empty lines.

An empty line ends most blocks of HTML. An element with empty lines consists of several blocks, and the text between them
is Markdown.

> Important: HTML can contain scripts and load content from any server. Do not pass it to a web view unchecked if it
> comes from other people or from a language model.