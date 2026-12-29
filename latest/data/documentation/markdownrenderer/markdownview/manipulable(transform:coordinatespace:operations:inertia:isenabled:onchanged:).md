<!--
{
  "availability" : [
    "iOS: -",
    "iPadOS: -",
    "macCatalyst: -",
    "macOS: -",
    "tvOS: -",
    "visionOS: 26.0.0 -",
    "watchOS: -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/manipulable(transform:coordinateSpace:operations:inertia:isEnabled:onChanged:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE11manipulable9transform15coordinateSpace10operations7inertia9isEnabled9onChangedQrAA7BindingVySo19SPAffineTransform3DaG_qd__AA11ManipulableO9OperationV3SetVAQ7InertiaVSbyAQ5EventVcSgtAA010CoordinateG8ProtocolRd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "manipulable(transform:coordinateSpace:operations:inertia:isEnabled:onChanged:)"
}
-->

# manipulable(transform:coordinateSpace:operations:inertia:isEnabled:onChanged:)

```
nonisolated func manipulable(transform: Binding<AffineTransform3D>, coordinateSpace: some CoordinateSpaceProtocol = .local, operations: Manipulable.Operation.Set = .all, inertia: Manipulable.Inertia = .medium, isEnabled: Bool = true, onChanged: ((Manipulable.Event) -> Void)? = nil) -> some View
```