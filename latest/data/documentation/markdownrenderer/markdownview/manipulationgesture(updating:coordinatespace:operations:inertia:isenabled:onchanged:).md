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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/manipulationGesture(updating:coordinateSpace:operations:inertia:isEnabled:onChanged:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE19manipulationGesture8updating15coordinateSpace10operations7inertia9isEnabled9onChangedQrAA7BindingVyAA11ManipulableO0E5StateVG_qd__AN9OperationV3SetVAN7InertiaVSbyAN5EventVcSgtAA010CoordinateH8ProtocolRd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "manipulationGesture(updating:coordinateSpace:operations:inertia:isEnabled:onChanged:)"
}
-->

# manipulationGesture(updating:coordinateSpace:operations:inertia:isEnabled:onChanged:)

```
@export(implementation) nonisolated func manipulationGesture(updating gestureState: Binding<Manipulable.GestureState>, coordinateSpace: some CoordinateSpaceProtocol = .local, operations: Manipulable.Operation.Set = .all, inertia: Manipulable.Inertia = .medium, isEnabled: Bool = true, onChanged: ((Manipulable.Event) -> Void)? = nil) -> some View
```