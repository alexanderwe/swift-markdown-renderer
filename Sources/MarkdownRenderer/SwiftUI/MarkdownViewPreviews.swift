#if DEBUG
import SwiftUI

private let typicalDocument = """
# Sorting an array

Swift offers **two** ways, and *both* are stable. Call `sorted()` for a new array or `sort()` to change an existing one:

```swift
let names = ["Kim", "Alex", "Robin"]
let sorted = names.sorted()
```

1. The elements have to be `Comparable`
2. Otherwise, pass a closure
   - It gets two elements
   - It returns whether the first one comes first

| Function | Result |
|:---------|-------:|
| `sorted()` | A new array |
| `sort()` | None |

> The algorithm is an implementation detail and can change.

Read [the documentation](https://developer.apple.com/documentation/swift/array) for more.
"""

private let rightToLeftDocument = """
# ترتيب مصفوفة

توفر لغة Swift **طريقتين**. استخدم `sorted()` للحصول على مصفوفة جديدة:

```swift
let sorted = names.sorted()
```

1. العنصر الأول
2. العنصر الثاني
   - عنصر فرعي مع [رابط](https://example.com)

> هذا اقتباس قصير.
"""

/// Receives a text word by word, and starts again when it is complete.
private struct StreamingPreview: View {
    // MARK: - State Properties
    @State private var source = ""
    @State private var isComplete = false

    // MARK: - Subviews
    var body: some View {
        ScrollView {
            MarkdownView(source, isComplete: isComplete)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .task {
            while !Task.isCancelled {
                source = ""
                isComplete = false
                for word in typicalDocument.split(separator: " ", omittingEmptySubsequences: false) {
                    source += source.isEmpty ? word : " " + word
                    try? await Task.sleep(for: .milliseconds(80))
                }
                isComplete = true
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}

#Preview("Document") {
    ScrollView {
        MarkdownView(typicalDocument)
            .padding()
    }
}

#Preview("Streaming") {
    StreamingPreview()
        .markdownStreamingAnimation(.rise)
}

#Preview("Right-to-Left") {
    ScrollView {
        MarkdownView(rightToLeftDocument)
            .padding()
    }
    .environment(\.layoutDirection, .rightToLeft)
}

#Preview("Theme") {
    var theme = MarkdownTheme.default
    theme.headings.color = .indigo
    theme.headings.design = .serif
    theme.codeBlock.background = .indigo.opacity(0.1)
    theme.blockQuote.barColor = .orange
    return ScrollView {
        MarkdownView(typicalDocument)
            .padding()
    }
    .markdownTheme(theme)
    .markdownTableStyle(.striped)
    .tint(.pink)
}
#endif
