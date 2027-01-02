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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownContextMenu(for:menu:preview:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE19markdownContextMenu3for4menu7previewQrAD0D8ItemTypeVyqd__G_AD0dH7ContentVAD0d4TextL0Vyqd__GYbScMYccqd_0_APYbScMYcctSHRd__s8SendableRd__AaBRd_0_r0_lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownContextMenu(for:menu:preview:)"
}
-->

# markdownContextMenu(for:menu:preview:)

Adds a context menu with a preview to parts of the text, such as links or images, in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownContextMenu<Content>(for type: MarkdownItemType<Content>, @MarkdownMenuBuilder menu: @escaping @MainActor (MarkdownTextItem<Content>) -> MarkdownMenuContent, @ViewBuilder preview: @escaping @MainActor (MarkdownTextItem<Content>) -> some View) -> some View where Content : Hashable, Content : Sendable
```

## Parameters

`type`

The items that have the menu.

`menu`

Creates the commands for an item. It can be called several times before the menu opens. Without any commands,
there is no menu, and the preview does not appear either.

`preview`

Creates the preview. If the result is empty, the item itself lifts off the text.

## Discussion

The preview appears next to the menu on iOS, tvOS and visionOS. Without one, the item itself lifts off the text.

```swift
MarkdownView(message.text)
    .markdownContextMenu(for: .image) { item in
        MarkdownMenuButton("Save", systemImage: "square.and.arrow.down") { save(item.content) }
    } preview: { item in
        if let image = item.loadedImage {
            Image(decorative: image.cgImage, scale: image.scale).resizable().scaledToFit()
        }
    }
```

A tap on the preview does the same as a tap on the item. Like other context menus, those on macOS have no preview.

The preview changes its size together with its content, for example when something has been loaded. Show something from
the start, such as a `ProgressView`, because a preview that is empty at first does not appear at all.

See [`markdownContextMenu(for:menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownContextMenu(for:menu:)-5vemy) for everything else.

> Important: Loading the address of a link for a preview tells its server that somebody is reading the text. Only do that
> if you trust the text.