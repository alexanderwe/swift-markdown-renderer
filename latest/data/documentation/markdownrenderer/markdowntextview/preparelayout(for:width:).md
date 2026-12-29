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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/prepareLayout(for:width:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC13prepareLayout3for5widthy0A4Core0A8DocumentV_0I10Foundation7CGFloatVtYaF"
  },
  "title" : "prepareLayout(for:width:)"
}
-->

# prepareLayout(for:width:)

Lays out another document in the background with the settings of this view, so that a view with the same settings can show
it without any work on the main thread for that.

```
@MainActor func prepareLayout(for document: MarkdownDocument, width: CGFloat) async
```

## Parameters

`document`

The document that will be shown.

`width`

The width that will be available for the view. Text has to be laid out again for another one.

## Discussion

Use this if you know which messages will appear soon, for example in `collectionView(_:prefetchItemsAt:)`. The view itself
does not change and does not have to be visible:

```swift
await prototype.prepareLayout(for: document, width: 320)
```

The result is kept in memory for a while, but it is not guaranteed to be there when a view needs it. Cancelling the task
stops the work and keeps what is finished.