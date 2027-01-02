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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextItem/converted(to:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextItemVA2A0aD7ContentORszrlE9converted2toACyqd__GSgAA0aD4TypeVyqd__G_tSHRd__s8SendableRd__lF"
  },
  "title" : "converted(to:)"
}
-->

# converted(to:)

Returns the same item with the content for a type, or `nil` if the item does not belong to that type.

```
func converted<Other>(to type: MarkdownItemType<Other>) -> MarkdownTextItem<Other>? where Other : Hashable, Other : Sendable
```

## Discussion

```swift
if let link = item.converted(to: .link(scheme: "mailto")) {
    contacts.add(link.content.destination)
}
```