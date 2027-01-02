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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownAllowsOpeningLinks(where:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE26markdownAllowsOpeningLinks5whereQrSb10Foundation3URLVYbScMYcc_tF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownAllowsOpeningLinks(where:)"
}
-->

# markdownAllowsOpeningLinks(where:)

Allows links in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view to open.

```
nonisolated func markdownAllowsOpeningLinks(where isAllowed: @escaping @MainActor (URL) -> Bool = { _ in true }) -> some View
```

## Parameters

`isAllowed`

Returns whether a link may open. It is called each time the user clicks on one. By default, all
links are allowed.

## Discussion

Without this modifier, nothing happens when the user clicks on a link, because a text can contain links to anything: to a
website, to another app or to a file. Users can still copy a link, or share it on iOS.

```swift
MarkdownView(article)
    .markdownAllowsOpeningLinks()
```

To only allow some links, decide about each of them:

```swift
MarkdownView(message.text)
    .markdownAllowsOpeningLinks { url in url.scheme == "https" }
```

Allowed links go to the `openURL` action of the environment. Replace it to handle links in your app, or to ask for
confirmation first, because the text of a link can claim to lead somewhere else.

If links stand for something in your app and not for an address, use
[`markdownPrimaryAction(for:perform:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownPrimaryAction(for:perform:)-624q2) instead. Your action then runs without this
permission.

Apply this modifier to a single view or to your whole app. The innermost one wins if there are several. Links in your own
views, such as those of [`markdownBlockView(for:content:)`](/documentation/MarkdownRenderer/MarkdownView/markdownBlockView(for:content:)), always work.