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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/allowedSchemes",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A17RemoteImageLoaderV14allowedSchemesShySSGvp"
  },
  "title" : "allowedSchemes"
}
-->

# allowedSchemes

The kinds of URLs to load, in lowercase letters.

```
var allowedSchemes: Set
```

## Discussion

By default, these are `https` and `data`. A `data` URL contains the image itself, so loading it reveals nothing. Add
`http` only for servers you know, because everybody in the same network can see and replace such images. Add `file` only
if you know the text.