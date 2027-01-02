<!--
{
  "availability" : [
    "iOS: 26.0 -",
    "iPadOS: 26.0 -",
    "macCatalyst: 26.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/SwiftUICore/View/markdownTableStyle(_:)-9pldy",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE18markdownTableStyleyQrAD0dgH0_pF"
  },
  "title" : "markdownTableStyle(_:)"
}
-->

# markdownTableStyle(_:)

Sets how the tables of [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view look.

```
nonisolated func markdownTableStyle(_ style: any MarkdownTableStyle) -> some View
```

## Discussion

Use this variant to choose between styles of different types. An `if` statement around the view would create it again.

```swift
let style: any MarkdownTableStyle = showsGrid ? GridMarkdownTableStyle() : PlainMarkdownTableStyle()
```