<!--
{
  "availability" : [
    "iOS: 14.0.0 - 100000.0.0",
    "iPadOS: 14.0.0 - 100000.0.0",
    "macCatalyst: 14.0.0 - 100000.0.0",
    "macOS: 11.0.0 - 100000.0.0",
    "tvOS: -",
    "visionOS: 1.0.0 - 100000.0.0",
    "watchOS: -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:)-2xbxi",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE12fileExporter11isPresented8document11contentType15defaultFilename12onCompletionQrAA7BindingVySbG_qd__Sg07UniformJ11Identifiers6UTTypeVSSSgys6ResultOy10Foundation3URLVs5Error_pGctAA21ReferenceFileDocumentRd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:)"
}
-->

# fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:)

```
nonisolated func fileExporter<D>(isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil, onCompletion: @escaping (Result<URL, any Error>) -> Void) -> some View where D : ReferenceFileDocument
```