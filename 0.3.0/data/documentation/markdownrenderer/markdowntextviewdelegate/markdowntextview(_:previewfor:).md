<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:previewFor:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP08markdowncD0_10previewForSo16UIViewControllerCSgAA0acD0C_AA0aC4ItemVyAA0aK7ContentOGtF"
  },
  "title" : "markdownTextView(_:previewFor:)"
}
-->

# markdownTextView(_:previewFor:)

Asks for the preview that appears next to the context menu of an item.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, previewFor item: AnyMarkdownTextItem) -> UIViewController?
```

## Return Value

The preview, or `nil` to lift the item itself off the text.

## Discussion

Set the `preferredContentSize` of the view controller to determine the size of the preview. You can change it while the
menu is open. A tap on the preview does the same as a tap on the item.

> Important: Loading the address of a link for a preview tells its server that somebody is reading the text. Only do that
> if you trust the text.