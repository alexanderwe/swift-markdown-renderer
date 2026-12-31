<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextViewDelegate/markdownTextView(_:editMenuForTextIn:suggestedActions:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A16TextViewDelegateP08markdowncD0_011editMenuForC2In16suggestedActionsSo6UIMenuCSgAA0acD0C_So8_NSRangeVSaySo0M7ElementCGtF"
  },
  "title" : "markdownTextView(_:editMenuForTextIn:suggestedActions:)"
}
-->

# markdownTextView(_:editMenuForTextIn:suggestedActions:)

Asks for the menu that appears when the user selects text.

```
@MainActor func markdownTextView(_ textView: MarkdownTextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu?
```

## Parameters

`textView`

The view that shows the menu.

`range`

The position of the text in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), in UTF-16 code units.

`suggestedActions`

The commands of the system, after those for a link if the text belongs to one. Those in
[`removedMenuCommands`](/documentation/MarkdownRenderer/MarkdownTextView/removedMenuCommands) are missing.

## Return Value

The menu to show, or `nil` for the one with the suggested actions.

## Discussion

The method works like `textView(_:editMenuForTextIn:suggestedActions:)` of a `UITextViewDelegate`:

```swift
func markdownTextView(
    _ textView: MarkdownTextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement],
) -> UIMenu? {
    let quote = UIAction(title: "Quote", image: UIImage(systemName: "text.quote")) { [weak self] _ in
        self?.quote(textView.document.plainText(in: range))
    }
    return UIMenu(children: suggestedActions + [quote])
}
```

VoiceOver does not select text. It offers the actions of your menu for each paragraph instead, and asks for them with
the range of the whole paragraph and without suggested actions. Always use the range you receive, and not
[`selectedRange`](/documentation/MarkdownRenderer/MarkdownTextView/selectedRange).