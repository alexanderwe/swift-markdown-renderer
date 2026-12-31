# Working on swift-markdown-renderer

This file tells coding agents what they need to know before they change something here, and what isn't obvious from the code. The library renders Markdown natively in SwiftUI, UIKit and AppKit, on all Apple platforms and without a web view. The [README](README.md) describes its features from the outside.

## Where to find what

| Location | Content |
|---|---|
| `Sources/MarkdownRendererCore` | Parser, document model, streaming and copying. Contains no user interface code |
| `Sources/MarkdownRenderer` | Layout, drawing, views, styles, images and formulas. The only product, and it exports `MarkdownRendererCore` |
| `Sources/MarkdownRendererSyntax` | Finds keywords, strings and so on in code. The queries in `Queries/` are our own files |
| `Sources/MarkdownRendererTreeSitter` | Copies of Tree-sitter and its parsers. Never edit them by hand |
| `Sources/Documentation.docc` | Guides and the start page of the documentation website |
| `Tests` | One test target for each of the first three modules |
| `Example` | Sample app for all platforms, with UI tests and the Performance Lab. See its [README](Example/README.md) |
| `Benchmarks` | A package of its own that measures the parser. See its [README](Benchmarks/README.md) |

The benchmarks use the test documents and the report format in `Example/Shared` through symbolic links, so a change there affects both.

## How a text gets on screen

1. `MarkdownDocument` parses the source with swift-cmark. While text is still arriving, `MarkdownIncrementalParser` only parses the end again.
2. `LayoutEngine` turns the document into a `DocumentLayout`. It lays out the visible part first and estimates the rest, which then follows in the background.
3. `DocumentController` holds the state of a view and contains the logic that UIKit and AppKit share.
4. `MarkdownTextView` draws the layout. There are two classes with this name, one in `TextView/UIKit` and one in `TextView/AppKit`. `MarkdownView` wraps them for SwiftUI.

watchOS has no TextKit, so it takes another path: `StackedDocument` in `Watch/` builds the document from SwiftUI views. Debug builds for the other platforms contain these views too, which lets you test them on a Mac.

Some properties of this design are easy to break:

- **Streaming gives the same result as parsing.** After every piece, `document` equals the document you get by parsing the whole text at once. Only `provisionalDocument` may differ, because it closes unfinished markup.
- **Visible text is never an estimate,** not even after a jump. The text on screen also stays in place when the heights above it become known.
- **The main thread has a budget** of 4 ms for layout. Everything else belongs in the background.
- **Styles are part of the cache key.** Whatever influences the layout has to be `Hashable` and end up in `RenderStyle` or `UnitKey`. Otherwise the cache returns outdated layouts.
- **Text ranges count UTF-16 code units,** like `NSString`.

## Build and test

[mise](https://mise.jdx.dev) installs the formatter, the linter and xcbeautify. Run these commands in the root of the repository:

```sh
mise install                                    # Install the tools
mise run format                                 # Format the code
mise run lint                                   # Check the code style, with the same rules as the CI

swift test                                      # All tests on macOS, without the optional features
swift test --filter MarkdownRendererCoreTests   # Only one test target
swift test --traits Math,SyntaxHighlighting     # With both optional features
swift test --package-path Benchmarks            # The tests of the benchmarks
```

`swift test` on a Mac doesn't compile the code for UIKit and watchOS. After a change to it, run the tests in a simulator as well:

```sh
xcodebuild test -scheme swift-markdown-renderer -destination "platform=iOS Simulator,name=<device>" | xcbeautify
```

The CI tests all five platforms without the traits, and every combination of the traits on macOS. It also builds the sample app, and builds the package with Xcode 26.1, the oldest supported version. An API from a newer SDK therefore needs a compiler check in addition to `#available`.

Keep the following in mind when you test:

- **Gestures and timing:** If a test in `MarkdownRendererTests` fails while other builds or tests are running, repeat it alone before you treat it as a bug.
- **Appearance:** Passing tests don't prove that a document looks right. After a visual change, write snapshots and look at them: `MARKDOWN_SNAPSHOTS=/tmp/snapshots swift test --filter LayoutSnapshots`. Tables, code blocks, images, formulas and views have suites of their own, whose names also end in `Snapshots`.
- **Speed:** `LayoutMeasurements` and the other suites in `Measurements/` only run with `MARKDOWN_MEASURE=1`, and only mean something in a release build. The comment above each suite contains the command. A simulator uses the processor of the Mac, so never report its numbers as those of a device.
- **Baselines:** Replace a file in `Benchmarks/Baselines` when the parser has really changed, not to make a failed comparison pass.
- **Clipboard:** Simulators share theirs with the Mac, so copying in one overwrites what the developer has copied. Test with a pasteboard of your own by setting `pasteboard` of the text view to `.withUniqueName()`.
- **Devices:** Use macOS and simulators. Don't build for a physical device, or install anything on one, unless you're asked to.

## Code style

SwiftFormat and SwiftLint take care of the formatting. They don't check these conventions:

- **Typed throws:** Write `throws(SomeError)` instead of `throws`, also in `async` code, and don't return a `Result` from a function that can throw. Each area has its own error type, which wraps errors from elsewhere in a case. Test functions with `#require` are the exception, because it throws `any Error`.
- **Imports:** Imports are internal by default. Use `public import` only if the public API of a file needs the module, and import every module whose members you use.
- **Concurrency:** `async` functions that belong to no actor run on the actor of their caller. Mark work for the background with `@concurrent`.
- **Conditions for platforms:** Use `#if canImport(AppKit) && !targetEnvironment(macCatalyst)` for AppKit, and look at a neighboring file for the others. Code that needs SwiftMath is inside `#if Math && (os(iOS) || os(macOS) || os(visionOS))`.
- **Tests:** Use Swift Testing, and give every `@Test` a description of the behavior, such as "Text that becomes visible is laid out at once." Only the UI tests of the sample app use XCTest.
- **Comments:** Explain what something is good for and why it is the way it is, in complete sentences that talk to the reader. Comments don't use contractions, but articles do.

### Order of members

If a type or extension has members from at least two of these sections, put them in this order, each below a heading such as `// MARK: - Public Properties`:

1. Environment Properties
2. State Properties, including `@Binding` and `@FocusState`
3. Public Properties, which are all that aren't `private` or `fileprivate`
4. Private Properties
5. Initializers, including `deinit`
6. Subviews, which are `body` and everything else that returns a view. Only for SwiftUI types
7. Methods

Nested types, cases and type aliases come first, without a heading. Stored properties come before computed ones. To group methods by topic, use headings without a dash, such as `// MARK: Layout`.

## Untrusted text

Much of the Markdown that apps show comes from strangers or from a language model. Assume the worst about every text:

- **Effort and memory:** No input may crash the app, freeze it or use up its memory. New syntax needs a limit and must not take quadratic time. Add it to `HostileInputTests`, `HostileCodeTests` or `HostileFormulaTests`.
- **Images and links:** Never load or open an address that the app hasn't allowed.
- **Log:** Addresses, formulas and error descriptions can contain parts of a private conversation. Log them with `privacy: .private`, and use the loggers in `Logger+Categories.swift` instead of `print`.

## What belongs together

Some changes are only complete with a second one:

- **Text for people,** such as a button or a VoiceOver label: Use `String(localized:)`, and add a translation for every language in `Localizable.xcstrings`. `LocalizationTests` finds missing ones.
- **Parsers:** Change the version in `Scripts/parsers.json` and run `python3 -I Scripts/update-parsers.py --accept <name>`. Then run the tests with the trait `SyntaxHighlighting`, because our queries have to match the new parser.
- **Dependencies:** Compare the licenses with `THIRD_PARTY_NOTICES.md`.
- **Documentation:** New features, public types and limits also appear in the guides or the README. The [documentation guide](.agents/skills/docs-writer/references/project.md) lists what to update, and how to write and build it.

## Skills

`.agents/skills` contains instructions for SwiftUI, Swift concurrency, Swift Testing and documentation. Read the matching `SKILL.md` before you start on one of these topics. If a skill contradicts this file, this file wins. `.claude/skills` only contains links to the same folders.

## Commits and releases

- **Commits:** Commits are following conventional commits guidelines.
- **Branches:** Develop a feature on a branch of its own, and only suggest merging it once you've verified it on every platform it affects.
- **Website:** Every push to `main` publishes the documentation. Never run `mise run docs:deploy` yourself, because it does the same right away.
- **API:** Until version 1.0.0, minor versions can contain breaking changes. Mention every one, so that it doesn't happen by accident.
