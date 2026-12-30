# swift-markdown-renderer

**MarkdownRenderer** shows Markdown natively on all Apple platforms. It is made for chat screens with long messages that are still being written, and works in SwiftUI, UIKit and AppKit.

> The library is under development. Its API can still change.

## Features

- **Text like in the system:** one selection across paragraphs, tables and code, with the handles, menus and shortcuts people know. The selection can also be read and set by the app, and the menu can have commands of the app and leave out those of the system.
- **Highlights:** any range of the text can get a color and a shape, for example the matches of a search, and the views scroll to it.
- **Fast:** layouts are created away from the main thread, and only visible parts are drawn.
- **Streaming:** only new text is parsed and laid out. It can fade in, rise, or use your own animation.
- **Complete:** CommonMark, tables, task lists, strikethrough, automatic links, footnotes, images, simple HTML tags such as `<br>` and `<sub>` and, if you like, LaTeX formulas and colors for code.
- **Accessible:** VoiceOver with headings, links and real tables, Dynamic Type, increased contrast, reduced motion and right-to-left text.
- **Adaptable:** standard modifiers such as `font(_:)`, themes, styles for tables and code blocks, your own views for blocks such as diagrams, and your own code for images, formulas and the colors of code.
- Written for Swift 6 with strict concurrency.

## Usage

```swift
import MarkdownRenderer
import SwiftUI

struct MessageView: View {
    let text: String
    let isComplete: Bool

    var body: some View {
        MarkdownView(text, isComplete: isComplete)
            .font(.callout)
            .markdownTableStyle(.striped)
            .markdownStreamingAnimation(.fade)
    }
}
```

In UIKit and AppKit, use a `MarkdownTextView`:

```swift
let textView = MarkdownTextView(frame: .zero)
textView.document = MarkdownDocument(parsing: "# Title\n\nSome *text*.")
```

The documentation explains [conversations](Sources/Documentation.docc/Articles/ShowingConversations.md), [styles](Sources/Documentation.docc/Articles/StylingDocuments.md), [your own views](Sources/Documentation.docc/Articles/ShowingYourOwnViews.md), [highlights and finding text](Sources/Documentation.docc/Articles/HighlightingText.md), [text you do not trust](Sources/Documentation.docc/Articles/ShowingUntrustedText.md) and [UIKit and AppKit](Sources/Documentation.docc/Articles/UsingUIKitAndAppKit.md). All of it is on the [website](https://alexanderwe.github.io/swift-markdown-renderer/).

> [!IMPORTANT]
> Images are loaded from any server by default. Turn them off with `.markdownImageLoader(nil)` for the output of a language model, because the URL of an image can send parts of a conversation to somebody else.

## Installation

```swift
.package(url: "https://github.com/alexanderwe/swift-markdown-renderer", from: "0.1.0")
```

iOS 26, macOS 26, tvOS 26, watchOS 26 or visionOS 26 is required. Text can be selected on iOS, macOS and visionOS. See [all differences](Sources/Documentation.docc/Articles/PlatformDifferences.md) between the platforms.

### Formulas

LaTeX formulas are optional, because [SwiftMath](https://github.com/mgriebling/SwiftMath) adds several megabytes of fonts. Turn them on with the package trait `Math`:

```swift
.package(url: "https://github.com/alexanderwe/swift-markdown-renderer", from: "0.1.0", traits: ["Math"])
```

SwiftMath supports iOS, macOS and visionOS. On tvOS and watchOS, formulas are shown as LaTeX source.

### Colors for code

The keywords, strings and comments in code blocks can have their own colors. The package contains [Tree-sitter](https://tree-sitter.github.io) and the parsers of 17 languages for this. They add about 14 MB to an app (1.5 MB compressed), so they are optional. Turn them on with the package trait `SyntaxHighlighting`:

```swift
.package(url: "https://github.com/alexanderwe/swift-markdown-renderer", from: "0.1.0", traits: ["SyntaxHighlighting"])
```

It works on all platforms and in the background, so text never waits for its colors. The documentation explains the [languages, colors and limits](Sources/Documentation.docc/Articles/HighlightingCode.md).

## Sample app

`Example/MarkdownDemo.xcodeproj` shows every feature on all platforms. Its Performance Lab measures frames, hitches and the time on the main thread. See its [README](Example/README.md).

## Development

```sh
mise run format   # Format the sources
mise run lint     # Check the code style
swift test        # Run the tests on macOS
swift test --traits Math
swift test --traits SyntaxHighlighting

mise run docs:preview   # Show the documentation at http://localhost:8080/documentation/overview, with the symbols of macOS
mise run docs:build     # Build the website for all platforms. DOCS_VERSION=1.0.0 builds a version, the default is latest
mise run docs:deploy    # Push the website that was built last to the branch gh-pages

python3 -I Scripts/update-parsers.py   # Copy the parsers again after a change in Scripts/parsers.json
```

### How code gets its colors

1. TextKit 2 lays out the code and draws it in one color, like all other text.
2. Tree-sitter parses the code in the background and finds the keywords, strings and comments.
3. Core Text draws the lines again in their colors, at the positions they already have. Nothing is laid out again, and TextKit still handles the selection.

Core Text is only used for code with colors, because TextKit needs two to four times as long for them. The reasons and measurements are in [`ColoredCode.swift`](Sources/MarkdownRenderer/Layout/ColoredCode.swift). On watchOS, which has no TextKit, SwiftUI draws the colors.

## License

MIT, see [LICENSE.md](LICENSE.md), unless a file says otherwise. There are two exceptions:

- [`SpecificationExamples.swift`](Tests/MarkdownCoreTests/Documents/SpecificationExamples.swift) with the examples of the GitHub Flavored Markdown specification ([CC-BY-SA-4.0](LICENSES/CC-BY-SA-4.0.txt)). Only the tests use it, so it never becomes a part of your app.
- [`Sources/MarkdownTreeSitter`](Sources/MarkdownTreeSitter) with copies of Tree-sitter and its parsers (MIT, and the Unicode license for the headers of ICU). The texts are in its folder [`Licenses`](Sources/MarkdownTreeSitter/Licenses).

Your app also contains swift-cmark and, with the traits `Math` and `SyntaxHighlighting`, SwiftMath and Tree-sitter with its parsers. Their licenses ask for a notice in the app, which you can copy from [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
