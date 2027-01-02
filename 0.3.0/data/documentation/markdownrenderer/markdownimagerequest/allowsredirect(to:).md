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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownImageRequest/allowsRedirect(to:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A12ImageRequestV14allowsRedirect2toSb10Foundation3URLV_tF"
  },
  "title" : "allowsRedirect(to:)"
}
-->

# allowsRedirect(to:)

Whether a server can redirect the request to another address.

```
func allowsRedirect(to url: URL) -> Bool
```

## Discussion

The loader does not see redirects. If you follow them, check every address with this method, and throw
[`MarkdownImageError.unsupportedURL`](/documentation/MarkdownRenderer/MarkdownImageError/unsupportedURL) if it returns `false`.