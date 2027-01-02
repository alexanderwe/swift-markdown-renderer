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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownLink/url",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A4LinkV3url10Foundation3URLVSgvp"
  },
  "title" : "url"
}
-->

# url

The [`destination`](/documentation/MarkdownRendererCore/MarkdownLink/destination) as a URL, or `nil` if it is not a valid one.

```
var url: URL? { get }
```

## Discussion

The address comes from the text and can lead anywhere, so check it before you open it. Without a scheme, such as in
`page.html`, only you know what it refers to.