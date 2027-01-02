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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownContextMenu(for:menu:)-5cvmb",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE19markdownContextMenu3for4menuQrAD0D8ItemTypeVyqd__G_s5NeverOSgtSHRd__s8SendableRd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownContextMenu(for:menu:)"
}
-->

# markdownContextMenu(for:menu:)

Turns off the context menu for parts of the text, such as links or images, in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownContextMenu(for type: MarkdownItemType<some Any>, menu _: Never?) -> some View
```

## Parameters

`type`

The items that have no menu.

`menu`

Always `nil`.

## Discussion

Use it for a part of your app that should not have the menu of the views around it:

```swift
MarkdownView(systemMessage)
    .markdownContextMenu(for: .link, menu: nil)
```

This also removes menus for a part of these items, so the one for `.link(scheme: "mailto")` is gone as well. Use `.any` to
turn off all menus.