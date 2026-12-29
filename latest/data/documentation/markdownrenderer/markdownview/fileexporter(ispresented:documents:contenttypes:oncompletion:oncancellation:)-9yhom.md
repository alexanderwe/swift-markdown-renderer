<!--
{
  "availability" : [
    "iOS: 17.0.0 - 100000.0.0",
    "iPadOS: 17.0.0 - 100000.0.0",
    "macCatalyst: 17.0.0 - 100000.0.0",
    "macOS: 14.0.0 - 100000.0.0",
    "tvOS: -",
    "visionOS: 1.0.0 - 100000.0.0",
    "watchOS: -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/fileExporter(isPresented:documents:contentTypes:onCompletion:onCancellation:)-9yhom",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE12fileExporter11isPresented9documents12contentTypes12onCompletion0K12CancellationQrAA7BindingVySbG_qd__Say22UniformTypeIdentifiers6UTTypeVGys6ResultOySay10Foundation3URLVGs5Error_pGcyyctSlRd__AA21ReferenceFileDocument7ElementRpd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "fileExporter(isPresented:documents:contentTypes:onCompletion:onCancellation:)"
}
-->

# fileExporter(isPresented:documents:contentTypes:onCompletion:onCancellation:)

```
nonisolated func fileExporter<C>(isPresented: Binding<Bool>, documents: C, contentTypes: [UTType] = [], onCompletion: @escaping (Result<[URL], any Error>) -> Void, onCancellation: @escaping () -> Void = {}) -> some View where C : Collection, C.Element : ReferenceFileDocument
```