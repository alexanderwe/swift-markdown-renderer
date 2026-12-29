<!--
{
  "availability" : [
    "iOS: 27.0.0 -",
    "iPadOS: 27.0.0 -",
    "macCatalyst: 27.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: -",
    "visionOS: 27.0.0 -",
    "watchOS: -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/draggable(_:item:containerNamespace:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE9draggable_4item18containerNamespaceQrqd__m_qd__SgyXAAA0G0V2IDVSgt16CoreTransferable0J0Rd__s12IdentifiableRd__s8SendableAJsAOPRpd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "draggable(_:item:containerNamespace:)"
}
-->

# draggable(_:item:containerNamespace:)

```
nonisolated func draggable<Item>(_ itemType: Item.Type = Item.self, item: @autoclosure @escaping () -> Item?, containerNamespace: Namespace.ID? = nil) -> some View where Item : Transferable, Item : Identifiable, Item.ID : Sendable
```