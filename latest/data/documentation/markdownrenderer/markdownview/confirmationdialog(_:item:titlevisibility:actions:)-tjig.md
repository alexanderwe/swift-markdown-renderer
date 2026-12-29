<!--
{
  "availability" : [
    "iOS: 15.0.0 -",
    "iPadOS: 15.0.0 -",
    "macCatalyst: 15.0.0 -",
    "macOS: 12.0.0 -",
    "tvOS: 15.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 8.0.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/confirmationDialog(_:item:titleVisibility:actions:)-tjig",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE18confirmationDialog_4item15titleVisibility7actionsQrqd___AA7BindingVyqd_1_SgGAA0H0Oqd_0_qd_1_XEtSyRd__AaBRd_0_r1_lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "confirmationDialog(_:item:titleVisibility:actions:)"
}
-->

# confirmationDialog(_:item:titleVisibility:actions:)

```
@export(implementation) nonisolated func confirmationDialog<S, A, T>(_ title: S, item data: Binding<T?>, titleVisibility: Visibility = .automatic, @ContentBuilder actions: (T) -> A) -> some View where S : StringProtocol, A : View
```