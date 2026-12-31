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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownImageSession/data(for:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A12ImageSessionP4data3for10Foundation4DataVAA0aC7RequestV_tYaAA0aC5ErrorOYKF"
  },
  "title" : "data(for:)"
}
-->

# data(for:)

Returns the contents of a file.

```
func data(for request: MarkdownImageRequest) async throws(MarkdownImageError) -> Data
```

## Discussion

Throw an error if the server answers with a status code that stands for a failure. Otherwise the loader takes the error
page for a damaged image and does not request it again.

If the task is cancelled, the image is requested again when it is needed the next time, whatever error you throw.