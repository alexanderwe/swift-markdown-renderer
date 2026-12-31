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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownSelection(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE17markdownSelectionyQrAA7BindingVySo8_NSRangeVSgGF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownSelection(_:)"
}
-->

# markdownSelection(_:)

Reads and changes the selection of the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) within this view.

```
nonisolated func markdownSelection(_ range: Binding<NSRange?>) -> some View
```

## Discussion

The range counts UTF-16 code units in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), which is the text on screen and
not its source. It is `nil` if nothing is selected. A range that ends behind the text only selects the part that exists.
On tvOS, only the app can select text. The modifier has no effect on watchOS.

Apply this modifier to a single [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView), because a range means something different in every document.

```swift
@State private var selection: NSRange?

var body: some View {
    MarkdownView(document)
        .markdownSelection($selection)
}
```