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
    "preciseIdentifier" : "s:16MarkdownRenderer0A17RemoteImageLoaderV7sessionAcA0aD7Session_p_tcfc"
  },
  "title" : "init(session:)"
}
-->

# init(session:)

Creates a loader with your own session, which can be a `URLSession` or a type of your app.

```
init(session: any MarkdownImageSession)
```

## Discussion

The session determines the timeouts and the cache. By default, a server that keeps sending data to a `URLSession` can take
seven days, so set `timeoutIntervalForResource` in its configuration.

Addresses with the schemes `data` and `file` need no server, so the session is not asked for them.