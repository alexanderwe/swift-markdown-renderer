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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownImageLoader/image(for:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11ImageLoaderP5image3forAA0a6LoadedC0V10Foundation3URLV_tYaAA0aC5ErrorOYKF"
  },
  "title" : "image(for:)"
}
-->

# image(for:)

Returns the image for a URL. Throwing an error shows the alternative text instead.

```
func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage
```

## Discussion

The function can only throw a [`MarkdownImageError`](/documentation/MarkdownRenderer/MarkdownImageError). Wrap the errors of other functions in
[`MarkdownImageError.loadingFailed(_:)`](/documentation/MarkdownRenderer/MarkdownImageError/loadingFailed(_:)).