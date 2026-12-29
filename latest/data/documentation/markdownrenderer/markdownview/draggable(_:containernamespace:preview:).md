<!--
{
  "availability" : [
    "iOS: 27.3.0 -",
    "iPadOS: 27.3.0 -",
    "macCatalyst: 27.3.0 -",
    "macOS: 27.3.0 -",
    "tvOS: -",
    "visionOS: 27.3.0 -",
    "watchOS: -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/draggable(_:containerNamespace:preview:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE9draggable_18containerNamespace7previewQrqd__yXA_AA0F0V2IDVqd_0_yXEt16CoreTransferable0J0Rd__s12IdentifiableRd__AaBRd_0_s8SendableAIsAMPRpd__r0_lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "draggable(_:containerNamespace:preview:)"
}
-->

# draggable(_:containerNamespace:preview:)

```
nonisolated func draggable<Item, Preview>(_ item: @autoclosure @escaping () -> Item, containerNamespace: Namespace.ID, @ContentBuilder preview: () -> Preview) -> some View where Item : Transferable, Item : Identifiable, Preview : View, Item.ID : Sendable
```