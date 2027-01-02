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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMenuShareLink",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A13MenuShareLinkV"
  },
  "title" : "MarkdownMenuShareLink"
}
-->

# MarkdownMenuShareLink

A command that shares something, in the menu for selected text or for a part of the text, such as an image.

```
struct MarkdownMenuShareLink
```

## Overview

It is created in the same way as a `ShareLink`, which cannot be a part of these menus:

```swift
.markdownContextMenu(for: .image) { item in
    if let image = item.loadedImage {
        MarkdownMenuShareLink(item: image)
    }
}
```

On iOS, people can only save an image to their photo library from there if the `Info.plist` of your app explains why, with the
key `NSPhotoLibraryAddUsageDescription`. On an Apple TV, nothing can be shared, so the command does not appear there.