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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/embedded",
  "metadataVersion" : "0.1.0",
  "role" : "Type Property",
  "symbol" : {
    "kind" : "Type Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11ImageLoaderPA2A0a6RemotecD0VRszrlE8embeddedAEvpZ::SYNTHESIZED::s:16MarkdownRenderer0A17RemoteImageLoaderV"
  },
  "title" : "embedded"
}
-->

# embedded

Only shows images that are a part of the text, as a `data` URL. No server ever finds out that somebody reads it.

```
static var embedded: Self { get }
```

## Discussion

This is a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) too, but one that never downloads anything. That way, embedded images have the
same limits and can be animated as well.