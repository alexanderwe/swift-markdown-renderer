<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:shouldOpen:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP08markdowncD0_10shouldOpenSbAA0acD0C_10Foundation3URLVtF"
  },
  "title" : "markdownTextView(_:shouldOpen:)"
}
-->

# markdownTextView(_:shouldOpen:)

Asks whether the system should open a link that the user has clicked. Return `false` to handle or to ignore the link.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool
```

## Discussion

The method is called whenever a link is about to open, no matter whether somebody has tapped it or chosen *Open Link* in a
menu. To do something else for a tap only, implement the method for the primary action, which is asked first. It can be a
better fit for links that stand for something else than an address, because it receives the whole link.

Without an implementation, no link opens, because a text can contain links to anything: to a website, to another app or
to a file. Return `true` if you trust the text, or check the URL first:

```swift
func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool {
    url.scheme == "https"
}
```