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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTableStyle",
  "metadataVersion" : "0.1.0",
  "role" : "Protocol",
  "symbol" : {
    "kind" : "Protocol",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A10TableStyleP"
  },
  "title" : "MarkdownTableStyle"
}
-->

# MarkdownTableStyle

Defines how tables look.

```
protocol MarkdownTableStyle : Hashable, Sendable
```

## Overview

A style describes the appearance of a table and its cells with values instead of views. The table is therefore still
drawn natively: its text takes part in the selection of the document and assistive technologies see a real table.

```swift
struct InvoiceTableStyle: MarkdownTableStyle {
    func tableAppearance(configuration: TableConfiguration) -> MarkdownTableAppearance {
        .init(border: .separator, cornerRadius: 12, rowSeparator: .separator)
    }

    func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        .init(background: configuration.isHeader ? .blue.opacity(0.15) : nil)
    }
}
```

Styles are evaluated on background threads and are part of the layout cache key, hence `Sendable` and `Hashable`.
Structures get the `Hashable` conformance for free if all their properties are hashable.