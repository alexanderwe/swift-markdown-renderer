<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMathRenderer/render(_:configuration:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0a4MathB0P6render_13configurationAA0aC5ImageVSS_AA0aC13ConfigurationVtYaAA0aC5ErrorOYKF"
  },
  "title" : "render(_:configuration:)"
}
-->

# render(_:configuration:)

Returns the image of a formula. Throwing an error shows the LaTeX source instead.

```
func render(_ latex: String, configuration: MarkdownMathConfiguration) async throws(MarkdownMathError) -> MarkdownMathImage
```