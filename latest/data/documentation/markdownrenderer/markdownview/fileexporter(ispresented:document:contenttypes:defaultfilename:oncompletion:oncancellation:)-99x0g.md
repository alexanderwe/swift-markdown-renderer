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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/fileExporter(isPresented:document:contentTypes:defaultFilename:onCompletion:onCancellation:)-99x0g",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE12fileExporter11isPresented8document12contentTypes15defaultFilename12onCompletion0M12CancellationQrAA7BindingVySbG_qd__SgSay22UniformTypeIdentifiers6UTTypeVGSSSgys6ResultOy10Foundation3URLVs5Error_pGcyyctAA21ReferenceFileDocumentRd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "fileExporter(isPresented:document:contentTypes:defaultFilename:onCompletion:onCancellation:)"
}
-->

# fileExporter(isPresented:document:contentTypes:defaultFilename:onCompletion:onCancellation:)

```
nonisolated func fileExporter<D>(isPresented: Binding<Bool>, document: D?, contentTypes: [UTType] = [], defaultFilename: String? = nil, onCompletion: @escaping (Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void = {}) -> some View where D : ReferenceFileDocument
```