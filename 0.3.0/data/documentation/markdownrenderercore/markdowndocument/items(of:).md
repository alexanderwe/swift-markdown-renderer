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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownDocument/items(of:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A8DocumentV0aB0E5items2ofSayAD0A8TextItemVyxGGAD0aH4TypeVyxG_tSHRzs8SendableRzlF"
  },
  "title" : "items(of:)"
}
-->

# items(of:)

Returns the links, the images or all items of the document, in reading order.

```
func items<Content>(of type: MarkdownItemType<Content>) -> [MarkdownTextItem<Content>] where Content : Hashable, Content : Sendable
```

## Discussion

```swift
let images = document.items(of: .image)
```

This lets you show all images of a message in a gallery, or try out a view with a real item:

```swift
#Preview {
    let document = MarkdownDocument(parsing: "![A sunset](sunset.jpg)")
    ImageDetails(item: document.items(of: .image)[0])
}
```

Nothing is on screen at this point, so the items have no [`frame`](/documentation/MarkdownRenderer/MarkdownTextItem/frame) and no
[`loadedImage`](/documentation/MarkdownRenderer/MarkdownTextItem/loadedImage). An image that is a link appears in addition to its link.