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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/draggable(_:id:containerNamespace:_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE9draggable_2id18containerNamespace_Qrqd__m_s7KeyPathCyqd__qd_0_GAA0G0V2IDVSgqd__Sgyct16CoreTransferable0L0Rd__SHRd_0_s8SendableRd_0_r0_lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "draggable(_:id:containerNamespace:_:)"
}
-->

# draggable(_:id:containerNamespace:_:)

```
nonisolated func draggable<Item, ItemID>(_ itemType: Item.Type = Item.self, id: KeyPath<Item, ItemID>, containerNamespace: Namespace.ID? = nil, _ payload: @escaping () -> Item?) -> some View where Item : Transferable, ItemID : Hashable, ItemID : Sendable
```