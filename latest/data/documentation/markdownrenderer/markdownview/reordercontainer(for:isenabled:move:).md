<!--
{
  "availability" : [
    "iOS: 27.0.0 -",
    "iPadOS: 27.0.0 -",
    "macCatalyst: 27.0.0 -",
    "macOS: 27.0.0 -",
    "tvOS: -",
    "visionOS: 27.0.0 -",
    "watchOS: 27.0.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/reorderContainer(for:isEnabled:move:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE16reorderContainer3for9isEnabled4moveQrqd__m_SbyAA17ReorderDifferenceVy2IDQyd__AA37ReorderableSingleCollectionIdentifierVGcts12IdentifiableRd__s8SendableAKRQlF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "reorderContainer(for:isEnabled:move:)"
}
-->

# reorderContainer(for:isEnabled:move:)

```
nonisolated func reorderContainer<Item>(for item: Item.Type, isEnabled: Bool = true, move: @escaping (ReorderDifference<Item.ID, ReorderableSingleCollectionIdentifier>) -> ()) -> some View where Item : Identifiable, Item.ID : Sendable
```