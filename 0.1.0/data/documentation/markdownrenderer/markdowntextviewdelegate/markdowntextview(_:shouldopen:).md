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

Asks whether the system should open a link. Return `false` to handle or to ignore the link.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool
```

## Discussion

Without an implementation, all links are opened except those to files and file servers, which could start any app on a
Mac or connect it to a stranger’s server. Documents from untrusted sources can still contain links to any app that has
registered a URL scheme.