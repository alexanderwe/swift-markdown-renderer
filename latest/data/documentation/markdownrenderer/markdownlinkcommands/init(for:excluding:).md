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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownLinkCommands/init(for:excluding:)",
  "metadataVersion" : "0.1.0",
  "role" : "Initializer",
  "symbol" : {
    "kind" : "Initializer",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A12LinkCommandsV3for9excludingAC0aB4Core0aC0V_AC0D0Vtcfc"
  },
  "title" : "init(for:excluding:)"
}
-->

# init(for:excluding:)

Creates the commands for a link.

```
init(for link: MarkdownLink, excluding excludedCommands: Commands = [])
```

## Parameters

`link`

The link. For an image that belongs to one, use [`link`](/documentation/MarkdownRenderer/MarkdownTextItem/link).

`excludedCommands`

The commands to leave out. By default, the menu contains all of them.

## Discussion

Exclude those that do not fit your app, or that you replace with your own:

```swift
MarkdownLinkCommands(for: item.content, excluding: .share)
MarkdownLinkCommands(for: item.content, excluding: [.copy, .share])
```