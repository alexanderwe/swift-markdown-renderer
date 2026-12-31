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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/setDocument(_:animated:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC11setDocument_8animatedy0aB4Core0aF0V_SbtF"
  },
  "title" : "setDocument(_:animated:)"
}
-->

# setDocument(_:animated:)

Replaces the document.

```
@MainActor func setDocument(_ document: MarkdownDocument, animated: Bool)
```

## Parameters

`document`

The new document. Layouts of the parts that did not change are used again.

`animated`

Whether text that was not part of the previous document appears with the [`streamingAnimation`](/documentation/MarkdownRenderer/MarkdownTextView/streamingAnimation).