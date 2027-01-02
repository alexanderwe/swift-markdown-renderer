<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/images/logo-dark.png">
  <img src=".github/images/logo-light.png" width="128" height="128" alt="The logo, a number sign made of glass whose lower line is still being written.">
</picture>

# swift-markdown-renderer

[![Swift 6.2](https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white)](Package.swift)
[![iOS, macOS, tvOS, watchOS and visionOS 26](https://img.shields.io/badge/iOS%20%7C%20macOS%20%7C%20tvOS%20%7C%20watchOS%20%7C%20visionOS-26%2B-0A84FF)](#platform-support)
[![MIT License](https://img.shields.io/badge/License-MIT-lightgrey)](LICENSE.md)
[![Documentation](https://img.shields.io/badge/Documentation-DocC-6E56CF)](https://alexanderwe.github.io/swift-markdown-renderer/)

</div>

A Markdown rendering library for SwiftUI, UIKit and AppKit. It runs on every Apple platform and draws everything natively, without a web view.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/images/screenshots-dark.png">
  <img src=".github/images/screenshots-light.png" alt="Four iPhone screens of the sample app showing a long article, tables, syntax-highlighted code blocks and math formulas.">
</picture>

## Features

- **Markdown:** CommonMark with images, including animated GIFs, and GitHub's tables, task lists, strikethrough, footnotes and automatic links.
- **HTML:** formatting tags such as `<br>`, `<sub>` and `<kbd>` are rendered, and you can show other HTML with your own views.
- **Math:** inline and block formulas written in LaTeX, including matrices and chemical equations.
- **Syntax highlighting:** code blocks in 17 languages, with colors you can customize.
- **Native text selection:** select across paragraphs, tables and code blocks with the system's handles, menus and keyboard shortcuts, and add your own commands to the menu.
- **Menus and actions:** add a context menu with your own commands and a preview to parts of a text, such as links and images, or decide what a tap on them does.
- **Streaming:** render Markdown while it is still arriving, for example from a language model. Only the new text is parsed and laid out, and it can fade in or use an animation of your own.
- **Performance:** text is laid out off the main thread, and only the visible part of a document is drawn.
- **Customization:** adjust fonts, colors and spacing, restyle tables and code blocks, or replace them with your own SwiftUI views.
- **Highlights:** mark any range of text and scroll to it, with an animation if you like, for example to show search results.
- **Accessibility:** VoiceOver navigation for headings, links and tables, Dynamic Type, increased contrast, reduced motion and right-to-left text.
- **Localization:** buttons, menu commands and VoiceOver texts are translated into 33 languages. They appear in the languages your app supports.

### Platform support

| | iOS / iPadOS | macOS | visionOS | tvOS | watchOS |
|---|:---:|:---:|:---:|:---:|:---:|
| Minimum version | 26 | 26 | 26 | 26 | 26 |
| SwiftUI | ✅ | ✅ | ✅ | ✅ | ✅ |
| UIKit / AppKit | ✅ | ✅ | ✅ | ✅ | – |
| Math¹ | ✅ | ✅ | ✅ | –² | –² |
| Syntax highlighting¹ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Text selection and copying | ✅ | ✅ | ✅ | – | – |
| Custom selection menu | ✅ | ✅ | ✅ | – | – |
| Custom context menus | ✅ | ✅ | ✅ | ✅ | – |
| Custom tap actions | ✅ | ✅ | ✅ | ✅ | ✅ |
| Streaming | ✅ | ✅ | ✅ | ✅ | ✅ |
| Streaming animations | ✅ | ✅ | ✅ | ✅ | – |
| Highlights | ✅ | ✅ | ✅ | ✅ | – |
| Custom block views | ✅ | ✅ | ✅ | ✅ | ✅ |
| Animated images | ✅ | ✅ | ✅ | ✅ | ✅³ |

¹ Off by default, see [Optional features](#optional-features).<br>
² Formulas appear as LaTeX source.<br>
³ Not within a line of text, and no WebP files.

The documentation covers the [platform differences](Sources/Documentation.docc/Articles/PlatformDifferences.md) in more detail.

## Installation

Add the package to your `Package.swift`. It requires Xcode 26.1 or later.

```swift
dependencies: [
    .package(url: "https://github.com/alexanderwe/swift-markdown-renderer", .upToNextMinor(from: "0.3.0")),
],
targets: [
    .target(
        name: "MyApp",
        dependencies: [
            .product(name: "MarkdownRenderer", package: "swift-markdown-renderer"),
        ]
    ),
]
```

In Xcode, choose *File › Add Package Dependencies…* and paste the URL of this repository.

Until version 1.0.0, minor versions can contain breaking API changes. Use `.upToNextMinor`, or *Up to Next Minor Version* in Xcode, to only receive compatible updates.

### Optional features

Additional features that pull in more dependencies or increase the binary size are off by default. You can turn them on with [package traits](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0450-swiftpm-package-traits.md):

| Trait | Feature | Powered by | Added size |
|---|---|---|---|
| `Math` | LaTeX formulas | [SwiftMath](https://github.com/mgriebling/SwiftMath) | Several megabytes of fonts |
| `SyntaxHighlighting` | Syntax highlighting for [17 languages](Sources/Documentation.docc/Articles/HighlightingCode.md) | [Tree-sitter](https://tree-sitter.github.io) | About 14 MB (1.5 MB compressed) |

```swift
.package(
    url: "https://github.com/alexanderwe/swift-markdown-renderer",
    .upToNextMinor(from: "0.3.0"),
    traits: ["Math", "SyntaxHighlighting"]
),
```

In Xcode, you can enable traits in the *Package Dependencies* tab of your project.

## Usage

### SwiftUI

Pass your Markdown to a `MarkdownView`:

```swift
import MarkdownRenderer
import SwiftUI

struct ContentView: View {
    var body: some View {
        MarkdownView("Hello, **world**!")
            .markdownImageLoader(.remote) // Loads images from the internet
            .markdownAllowsOpeningLinks() // Opens links when someone clicks on them
    }
}
```

Images and links are off until you allow them, because a text can come from anyone. You can set both modifiers once for your whole app.

### UIKit and AppKit

Use a `MarkdownTextView`, which is a `UIView` or an `NSView` depending on the platform:

```swift
let textView = MarkdownTextView(frame: .zero)
textView.document = MarkdownDocument(parsing: "Hello, **world**!")
```

### Styling

`MarkdownView` respects standard SwiftUI modifiers such as `font(_:)` and `lineSpacing(_:)`. Use a theme to change colors, headings and spacing, and pick one of the built-in table styles or write your own:

```swift
var theme = MarkdownTheme.default
theme.text.color = .indigo
theme.headings.design = .serif

MarkdownView(text)
    .font(.callout)
    .markdownTheme(theme)
    .markdownTableStyle(.striped)
```

### Streaming

When text arrives in pieces, append them to a `MarkdownStream`. Unfinished markup such as `**bold` is already rendered as bold, so the text doesn't jump once the closing characters arrive.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/images/streaming-dark.gif">
    <img src=".github/images/streaming-light.gif" width="402" height="480" alt="An answer about the color of the sky fades in word by word, with bold text, a formula, a table and a Swift code block.">
  </picture>
</p>

The formula and the colors of the code in this answer need the [optional features](#optional-features).

```swift
struct AnswerView: View {
    @State private var stream = MarkdownStream()

    let tokens: AsyncStream<String>

    var body: some View {
        MarkdownView(stream)
            .markdownStreamingAnimation(.fade)
            .task {
                for await token in tokens {
                    stream.append(token)
                }
                stream.finish()
            }
    }
}
```

### Custom views

You can replace code blocks, tables, images, formulas and HTML with your own SwiftUI views. This example turns every code block in the language `chart` into a chart:

```swift
MarkdownView(text)
    .markdownBlockView(for: .codeBlock(language: "chart")) { block in
        ChartView(source: block.content.code)
    }
```

### Sample app

The sample app in `Example/MarkdownDemo.xcodeproj` runs on all platforms and has a screen for every feature. It also includes a performance lab that measures frame times and hitches. Its [README](Example/README.md) explains how to run it.

## Performance

See the [benchmarks](Benchmarks/README.md) for measurements of parsing, displaying and scrolling, and for how to run them yourself.

## Documentation

The [documentation](https://alexanderwe.github.io/swift-markdown-renderer/) contains the full API reference and guides on topics such as styling, streaming and custom views.

## Security considerations

Take extra care when you render Markdown from other people or from a language model.

- **Images** are off by default, and their alternative text is shown instead. If you turn them on with `.remote`, they're loaded from any server without a click, as long as the connection is secure. An image URL can leak data: a language model can be tricked into putting parts of a conversation into it, and loading the image sends them to a stranger's server. For untrusted text, use `.embedded` or a loader that only allows servers you know.
- **Links** do nothing by default. If you turn them on, they can open websites, files and other apps, and their text doesn't have to match their destination. For untrusted text, only allow the links you expect, or ask for confirmation first.
- **HTML** is never executed. Formatting tags such as `<sub>` are rendered without their attributes, and all other HTML is shown as plain text. If you render it with a view of your own, avoid passing it to a web view unchecked.
- **Size** is limited where it matters: a text with thousands of images, formulas or nested lists can't use up your app's memory. The length of a text has no limit, so set your own if somebody else decides about it.

This only shows images that are part of the text itself, and only opens links to websites with a secure connection:

```swift
MarkdownView(text)
    .markdownImageLoader(.embedded)
    .markdownAllowsOpeningLinks { url in url.scheme == "https" }
```

The guide [Rendering untrusted Markdown](Sources/Documentation.docc/Articles/ShowingUntrustedText.md) has examples for restricting images and confirming links, and lists the built-in limits.

## Contributing

Bug reports, ideas and pull requests are welcome. If something renders incorrectly, please include the Markdown source and the platform in your [issue](https://github.com/alexanderwe/swift-markdown-renderer/issues).

The project uses [mise](https://mise.jdx.dev) to manage its tools. Before you open a pull request, format the code and run the tests:

```sh
mise install      # Install the tools
mise run format   # Format the code
mise run lint     # Check the code style

swift test        # Run the tests on macOS
swift test --traits Math
swift test --traits SyntaxHighlighting
```

<details>
<summary>Working on the documentation</summary>

```sh
mise run docs:preview   # Preview at http://localhost:8080/documentation/overview, with the macOS symbols
mise run docs:build     # Build for all platforms. Set DOCS_VERSION=1.0.0 to build a specific version
mise run docs:deploy    # Push the last build to the gh-pages branch
```

</details>

<details>
<summary>Updating the Tree-sitter parsers</summary>

The parsers are copied into this repository. After changing `Scripts/parsers.json`, copy them again:

```sh
python3 -I Scripts/update-parsers.py
```

</details>

## License

This library is available under the [MIT License](LICENSE.md), with two exceptions:

- [`Sources/MarkdownRendererTreeSitter`](Sources/MarkdownRendererTreeSitter) contains copies of Tree-sitter and its parsers. They use the MIT License, and the ICU headers use the Unicode License. All license texts are in the [`Licenses`](Sources/MarkdownRendererTreeSitter/Licenses) folder.
- [`SpecificationExamples.swift`](Tests/MarkdownRendererCoreTests/Documents/SpecificationExamples.swift) contains examples from the GitHub Flavored Markdown specification under [CC-BY-SA-4.0](LICENSES/CC-BY-SA-4.0.txt). Only the tests use this file, so it never ends up in your app.

The library builds on [swift-cmark](https://github.com/swiftlang/swift-cmark), and on SwiftMath and Tree-sitter if you enable their traits. Their licenses require a notice in your app, which you can copy from [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
