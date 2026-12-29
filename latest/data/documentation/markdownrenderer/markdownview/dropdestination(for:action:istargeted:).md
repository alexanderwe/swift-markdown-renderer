<!--
{
  "availability" : [
    "iOS: 16.0.0 - 100000.0.0",
    "iPadOS: 16.0.0 - 100000.0.0",
    "macCatalyst: 16.0.0 - 100000.0.0",
    "macOS: 13.0.0 - 100000.0.0",
    "tvOS: -",
    "visionOS: 26.0.0 -",
    "watchOS: -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/dropDestination(for:action:isTargeted:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE15dropDestination3for6action10isTargetedQrqd__m_SbSayqd__G_So7CGPointVtcySbct16CoreTransferable0L0Rd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "dropDestination(for:action:isTargeted:)"
}
-->

# dropDestination(for:action:isTargeted:)

```
nonisolated func dropDestination<T>(for payloadType: T.Type = T.self, action: @escaping ([T], CGPoint) -> Bool, isTargeted: @escaping (Bool) -> Void = { _ in }) -> some View where T : Transferable
```