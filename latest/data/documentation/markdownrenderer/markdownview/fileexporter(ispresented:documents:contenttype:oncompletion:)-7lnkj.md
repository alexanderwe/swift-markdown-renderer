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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/fileExporter(isPresented:documents:contentType:onCompletion:)-7lnkj",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewPAAE12fileExporter11isPresented9documents11contentType12onCompletionQrAA7BindingVySbG_qd__07UniformJ11Identifiers6UTTypeVys6ResultOySay10Foundation3URLVGs5Error_pGctSlRd__AA21ReferenceFileDocument7ElementRpd__lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "fileExporter(isPresented:documents:contentType:onCompletion:)"
}
-->

# fileExporter(isPresented:documents:contentType:onCompletion:)

```
nonisolated func fileExporter<C>(isPresented: Binding<Bool>, documents: C, contentType: UTType, onCompletion: @escaping (Result<[URL], any Error>) -> Void) -> some View where C : Collection, C.Element : ReferenceFileDocument
```