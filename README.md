# swift-markdown-renderer

**MarkdownRenderer** renders Markdown natively on all Apple platforms. It is made for chat screens with long, streaming messages, and works in SwiftUI, UIKit and AppKit.

> The library is under development and not ready to use yet.

## Requirements

iOS 26, macOS 26, tvOS 26, watchOS 26 or visionOS 26.

## Formulas

LaTeX formulas are optional, because the engine adds several megabytes of fonts. Enable them with the `Math` package trait:

```swift
.package(url: "https://github.com/alexanderwe/swift-markdown-renderer", from: "0.1.0", traits: ["Math"])
```

The engine supports iOS, macOS and visionOS. On tvOS and watchOS formulas are shown as LaTeX source.

## Development

```sh
mise run format   # Format the sources
mise run lint     # Check the code style
swift test        # Run the tests on macOS
```

## License

MIT, see [LICENSE.md](LICENSE.md).
