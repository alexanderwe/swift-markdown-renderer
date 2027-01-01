# Documentation of this project

`swift-markdown-renderer` is a Swift package that renders Markdown in SwiftUI,
UIKit, and AppKit. Its readers are app developers. This file contains everything
about its documentation that the general standards don't cover.

## Where to find what

| Location | Content | Readers |
|---|---|---|
| `Sources/Documentation.docc/Overview.md` | Start page of the website. Its "Topics" list all articles | Developers who use the library |
| `Sources/Documentation.docc/Articles/` | One guide per topic | Developers who use the library |
| `Sources/Documentation.docc/Frameworks/` | One page per public module. Their "Topics" sort the public types | Developers who use the library |
| `///` comments in `Sources/MarkdownRenderer` and `Sources/MarkdownRendererCore` | API reference | Developers who use the library |
| `README.md` | Features, platforms, installation, and first steps | Developers who are choosing a library |
| `SECURITY.md` | How to report a vulnerability | Security researchers |
| `Example/README.md` | Sample app, launch arguments, and Performance Lab | Contributors |
| `Benchmarks/README.md` | Results, and how to measure them | Contributors |
| `Example/Shared/TestDocuments/Gallery/` | Pages that the sample app shows | People who try the sample app |

Don't apply the documentation standards to these files:

- `Example/Shared/TestDocuments/Documents/` contains input for tests and
  measurements. Its odd Markdown is there on purpose, and tests check the size
  and the structure of some files.
- `LICENSE.md`, `LICENSES/`, and the license texts in `THIRD_PARTY_NOTICES.md`
  have to stay as they are.
- `.agents/skills/` contains instructions for coding agents. Most of them are
  copies of other projects.

## Style

These rules describe the existing texts and take precedence over the general
standards. `ShowingConversations.md` and `StylingDocuments.md` are good examples
of the tone.

- **Line length:** Write each paragraph and list item on a single line, without
  wrapping it. Comments in Swift files wrap at 130 characters.
- **Commas:** Don't use a serial comma in a plain list: "SwiftUI, UIKit and
  AppKit." Add one only if the sentence is hard to read without it.
- **User interface:** Use *italics* for labels and menus, such as *File › Add
  Package Dependencies…*. Use bold for the lead-in of a list item.
- **Contractions:** Use them in Markdown files, but not in the comments of Swift
  files ("does not" instead of "doesn't").
- **People:** "You" is the developer. Call those who use the finished app
  "people" or "someone," or "the user" in comments. In the gallery of the sample
  app, "you" is the person who uses it.
- **Names:** The package is `swift-markdown-renderer`, and the module to import
  is `MarkdownRenderer`. In running text, write "the library."
- **Traits:** `Math` and `SyntaxHighlighting` are off by default. Mention the
  trait whenever a feature needs one.
- **Platforms:** If something isn't available everywhere, say where. The library
  runs on iOS, iPadOS, macOS, tvOS, visionOS, and watchOS.
- **Order of members in samples:** Use the order from `AGENTS.md` in code samples
  too, so `@Environment` comes first, then `@State`, and then the other
  properties. Separate the groups with a blank line, and leave out the `// MARK:`
  headings to keep samples short.

## DocC

The website is built with DocC, whose syntax differs from GitHub's in a few
places.

- **Structure of an article:** a title, one sentence as the abstract, and
  `## Overview`. The sections below it use `###`. A `## Topics` section at the
  end is optional.
- **Links to articles:** `<doc:StylingDocuments>`. For a section on the same
  page, use `[Built-in limits](#Built-in-limits)`.
- **Links to symbols in `Overview.md` and `Articles/`:** Start with the module,
  because the articles don't belong to one:
  ``` ``/MarkdownRenderer/MarkdownView`` ``` or
  ``` ``/MarkdownRendererCore/MarkdownDocument`` ```.
- **Links to symbols in comments and `Frameworks/`:** Leave out the module if
  the symbol belongs to the same one: ``` ``MarkdownTheme/Text/linkColor`` ```.
  Add it for the other one: ``` ``MarkdownRendererCore/MarkdownTable`` ```.
- **Links to view modifiers:** They extend a type of SwiftUI, so their path
  contains `SwiftUICore/View`. In articles, that is
  ``` ``/MarkdownRenderer/SwiftUICore/View/markdownTheme(_:)`` ```, and in
  comments ``` ``SwiftUICore/View/markdownTheme(_:)`` ```.
- **Symbols of Apple's frameworks:** Use `code font` without a link.
- **Callouts:** `> Important: …` in articles and `/// - Important: …` in
  comments. Don't use GitHub's `> [!NOTE]` in the catalog.
- **File names:** The name of an article is part of its URL and of links in
  `README.md` and `SECURITY.md`. Keep it if only the title changes.

## Keep these in sync

A change to the library often affects more than one place:

- **New article:** Add it to the "Topics" in `Overview.md`.
- **New public type:** Add it to the "Topics" of its module in `Frameworks/`.
- **New feature, or support for another platform:** Update the feature list and
  the platform table in `README.md`, and the table in `PlatformDifferences.md`.
- **New or changed limit:** Update the table in `ShowingUntrustedText.md`.
- **New screen, launch argument, or scenario in the sample app:** Update
  `Example/README.md`.
- **New dependency or license:** Update `THIRD_PARTY_NOTICES.md` and the license
  section in `README.md`.

## Checks

The tools are managed with [mise](https://mise.jdx.dev).

| Command | When to use it |
|---|---|
| `mise run docs:build` | After every change to the catalog or to `///` comments. It builds all platforms, so it takes a while |
| `mise run docs:preview` | To look at pages in the browser. It keeps running until you stop it, and only knows the macOS symbols |
| `mise run lint` | After changes to comments in Swift files. `mise run format` fixes most problems |

`docs:build` reports links that lead nowhere, so read its warnings. Two
`MultipleRootPages` warnings are normal. It doesn't compile the code samples in
articles, so compare them with the API yourself.

Never run `mise run docs:deploy` on your own. It publishes the website, and the
CI already does that for every push to `main`.
