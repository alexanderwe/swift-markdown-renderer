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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownImageSession",
  "metadataVersion" : "0.1.0",
  "role" : "Protocol",
  "symbol" : {
    "kind" : "Protocol",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A12ImageSessionP"
  },
  "title" : "MarkdownImageSession"
}
-->

# MarkdownImageSession

Downloads the files for a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader).

```
protocol MarkdownImageSession : Hashable, Sendable
```

## Overview

`URLSession` is one. If your app has its own type for requests, conform it to this protocol to load images with it:

```swift
extension APIClient: MarkdownImageSession {
    func data(for request: MarkdownImageRequest) async throws(MarkdownImageError) -> Data {
        do {
            return try await download(request.url)
        } catch {
            throw .loadingFailed(error)
        }
    }
}

MarkdownView(text)
    .markdownImageLoader(MarkdownRemoteImageLoader(session: client))
```

The loader still checks the address, the size and the contents of every file.

> Important: The text decides which servers receive a request. If you add a token or cookies, do it only for your own servers.

Images are kept and shared by all views whose loaders are equal, and equal loaders have equal sessions. Structures get the
`Hashable` conformance for free if all their properties are hashable. Classes and actors are compared by their identity.