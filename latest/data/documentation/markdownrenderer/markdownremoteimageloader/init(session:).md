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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/init(session:)",
  "metadataVersion" : "0.1.0",
  "role" : "Initializer",
  "symbol" : {
    "kind" : "Initializer",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A17RemoteImageLoaderV7sessionACSo12NSURLSessionC_tcfc"
  },
  "title" : "init(session:)"
}
-->

# init(session:)

Creates a loader with your own session, for example to send a header with every request.

```
init(session: URLSession)
```

## Discussion

The configuration of the session determines the timeouts and the cache. By default, a server that keeps sending data can
take seven days, so set `timeoutIntervalForResource`.