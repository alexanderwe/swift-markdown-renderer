<!--
{
  "availability" : [
    "iOS: 27.0.0 -",
    "iPadOS: 27.0.0 -",
    "macCatalyst: 27.0.0 -",
    "macOS: 27.0.0 -",
    "tvOS: -",
    "visionOS: 27.0.0 -",
    "watchOS: -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:onCancellation:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE12fileExporter11isPresented8document11contentType15defaultFilename12onCompletion0M12CancellationQrAA7BindingVySbG_qd__Sg07UniformJ11Identifiers6UTTypeVSgSSSgys6ResultOy10Foundation3URLVs5Error_pGcyycSgtAA16WritableDocumentRd__AX6Writer_11DestinationRTd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:onCancellation:)"
}
-->

# fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:onCancellation:)

```
nonisolated func fileExporter<D>(isPresented: Binding<Bool>, document: D?, contentType: UTType? = nil, defaultFilename: String? = nil, onCompletion: @escaping (Result<URL, any Error>) -> Void, onCancellation: (() -> Void)? = nil) -> some View where D : WritableDocument, D.Writer.Destination == URL
```