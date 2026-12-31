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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownOpensFileLinks(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE22markdownOpensFileLinksyQrSbF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownOpensFileLinks(_:)"
}
-->

# markdownOpensFileLinks(_:)

Controls whether links to files and file servers are passed to the `openURL` action of the environment.

```
nonisolated func markdownOpensFileLinks(_ opensFileLinks: Bool = true) -> some View
```

## Discussion

By default they do nothing, because the standard action would start any app on a Mac that the text links to, or connect to
the server. Turn them on if you trust the text or handle these links in the app:

```swift
MarkdownView(answer)
    .markdownOpensFileLinks()
    .environment(\.openURL, OpenURLAction { url in
        guard url.isFileURL else { return .systemAction }
        editor.show(url)
        return .handled
    })
```