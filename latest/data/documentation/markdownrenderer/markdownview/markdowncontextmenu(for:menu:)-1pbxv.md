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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownContextMenu(for:menu:)-1pbxv",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE19markdownContextMenu3for4menuQrAD0D8ItemTypeVyqd__G_AD0dH7ContentVAD0d4TextK0Vyqd__GYbScMYcctSHRd__s8SendableRd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownContextMenu(for:menu:)"
}
-->

# markdownContextMenu(for:menu:)

Adds a context menu to parts of the text, such as links or images, in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownContextMenu<Content>(for type: MarkdownItemType<Content>, @MarkdownMenuBuilder menu: @escaping @MainActor (MarkdownTextItem<Content>) -> MarkdownMenuContent) -> some View where Content : Hashable, Content : Sendable
```

## Parameters

`type`

The items that have the menu.

`menu`

Creates the commands for an item. It can be called several times before the menu opens.

## Discussion

On iOS and visionOS, the menu appears after a long press, and on macOS and with a pointer after a secondary click. On an
Apple TV, people hold down the button of the remote. The menu contains exactly your commands:

```swift
MarkdownView(message.text)
    .markdownContextMenu(for: .link) { item in
        MarkdownMenuButton("Save for Later", systemImage: "bookmark") {
            readingList.add(item.content.destination)
        }
        MarkdownLinkCommands(for: item.content)
    }
    .markdownContextMenu(for: .image) { item in
        if let image = item.loadedImage {
            MarkdownMenuButton("Save to Photos", systemImage: "square.and.arrow.down") {
                photos.save(image.cgImage)
            }
        }
    }
```

The commands that open, copy and share a link only appear if you add them with [`MarkdownLinkCommands`](/documentation/MarkdownRenderer/MarkdownLinkCommands). Without any
commands, there is no menu, and the item behaves as if you had not used this modifier. An item with a menu can still be
selected, but the long press has to start next to it.

Apply the modifier several times for different items. A link with its own scheme uses the menu for that scheme, and the
innermost modifier wins if there are several for the same type. To turn off a menu that was set further out, use
[`markdownContextMenu(for:menu:)`](/documentation/MarkdownRenderer/MarkdownView/markdownContextMenu(for:menu:)-5cvmb). An image that is a link shows the menu for images, or the one for links if
there is none.

On iOS, VoiceOver offers the commands as actions. There are no menus on watchOS, and none in views that are disabled.