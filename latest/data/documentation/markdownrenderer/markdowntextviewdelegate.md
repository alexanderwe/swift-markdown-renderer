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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate",
  "metadataVersion" : "0.1.0",
  "role" : "Protocol",
  "symbol" : {
    "kind" : "Protocol",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP"
  },
  "title" : "MarkdownTextViewDelegate"
}
-->

# MarkdownTextViewDelegate

Receives events of a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView).

```
@MainActor protocol MarkdownTextViewDelegate : AnyObject
```

## Overview

All methods are optional. Implement them in an extension of your class, because the compiler then warns you about a method
that is nearly the same as one of these and would never be called.