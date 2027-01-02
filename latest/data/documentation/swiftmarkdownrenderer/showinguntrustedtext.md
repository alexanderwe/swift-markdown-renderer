<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/ShowingUntrustedText",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Rendering untrusted Markdown"
}
-->

# Rendering untrusted Markdown

Control what images and links can do in text that comes from other people or from a language model, and find out which limits keep your app stable.

## Overview

Markdown can’t run code. Tags that format text, such as `<sub>`, are rendered without their attributes, and all other HTML is only shown as text unless you provide a view for it, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingYourOwnViews>. Images and links need your attention, because the document decides where they lead. That’s why both are off until you allow them.

A few kilobytes of Markdown can also contain thousands of images and formulas. Limits that are always on keep such a text from using up your app’s memory, see [Built-in limits](#Built-in-limits).

### Images

By default, people see the alternative text of an image and not the image itself. To show images, choose where they may come from:

- **Only from the text:** ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownImageLoader/embedded`` shows images that are part of the text, as a `data` URL. It never contacts a server, so it’s a good choice for text you don’t trust.
- **From the internet as well:** ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownImageLoader/remote`` also downloads images from any server, as long as the connection is secure.

```swift
MarkdownView(document)
    .markdownImageLoader(.embedded)
```

Be careful with images from the internet, because they’re loaded without a click. This tells their server that the text was read. The URL can reveal much more than that: a language model can be tricked into writing parts of a conversation into it.

If you need images from the internet in such a text, restrict them to servers you trust:

```swift
struct TrustedImageLoader: MarkdownImageLoader {
    let hosts: Set<String>

    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard let host = url.host(), hosts.contains(host) else { throw .unsupportedURL }
        return try await MarkdownRemoteImageLoader().image(for: url)
    }
}
```

This loader only checks the address in the document. The [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) behind it also follows redirects from a trusted server to any other one, as long as the connection is secure. If you need to prevent that, download the images with a session of your own that follows no redirects, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/LoadingImages>.

Animated images play automatically. To only show their first frame, turn off [`loadsAnimations`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/loadsAnimations):

```swift
var loader = MarkdownRemoteImageLoader()
loader.loadsAnimations = false

MarkdownView(text)
    .markdownImageLoader(loader)
```

Downloaded images stay in a cache of up to 200 MB on the device. To use another cache or none at all, give the loader your own `URLSession`, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/LoadingImages>.

### Links

By default, nothing happens when someone clicks on a link. They can still copy its address, or share it on iOS. To let links open, allow them:

```swift
MarkdownView(document)
    .markdownAllowsOpeningLinks()
```

A link can lead to a website, to another app or to a file, and its text can differ from its destination. If you don’t trust the text, only allow the links you expect:

```swift
MarkdownView(document)
    .markdownAllowsOpeningLinks { url in url.scheme == "https" }
```

Allowed links open with the `openURL` action of the environment. Replace the action to ask for confirmation first:

```swift
struct CarefulView: View {
    @Environment(\.openURL) private var openURL

    @State private var link: URL?
    @State private var asksToOpen = false

    let document: MarkdownDocument

    var body: some View {
        MarkdownView(document)
            .markdownAllowsOpeningLinks()
            .environment(\.openURL, OpenURLAction { url in
                link = url
                asksToOpen = true
                return .handled
            })
            .confirmationDialog("Open this link?", isPresented: $asksToOpen, presenting: link) { url in
                Button("Open") { openURL(url) }
            } message: { url in
                Text(url.absoluteString)
            }
    }
}
```

A link can also stand for something in your app and not for an address, for example an order. Your own action then fits better than `openURL`, because it receives the whole link, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/AddingMenusAndActions>.

Be especially careful with links to files and to file servers, such as `smb` addresses. They can start any app on a Mac or connect it to a stranger’s server.

In UIKit and AppKit, your delegate decides about each link, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/UsingUIKitAndAppKit>.

These rules only apply to links that the library opens. If your app has its own action for a tap on a link or a command in its context menu, you receive the address as it is written in the text, so check it before you open it. This is also important for links with a scheme of your own, such as `myapp:order/42`, because anyone can write them. Look up what such a link refers to, and ask before you do something that can’t be undone.

A preview that loads the page behind a link has the same risk as an image from the internet: the server finds out that someone is reading the text. See <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/AddingMenusAndActions>.

### Built-in limits

Whatever a text contains, the library stops before it gets too expensive and shows something simpler instead. You don’t have to set anything up:

|Content                                             |Limit                                                                  |What appears instead                    |
|----------------------------------------------------|-----------------------------------------------------------------------|----------------------------------------|
|Images and formulas in a paragraph or table cell    |1,000                                                                  |The alternative text or the LaTeX source|
|Quotes, lists and formatting inside each other      |48 levels                                                              |Plain text                              |
|Image files                                         |20 MB, 50 megapixels, and 50 passes for a progressive JPEG             |The alternative text                    |
|Animated images                                     |10,000 frames, and 2,048 pixels on the longest side or 1,024 on watchOS|The first frame                         |
|Formulas with the trait `Math`                      |4,000 bytes, 100 rows, 20 nested levels and 16 megapixels              |The LaTeX source                        |
|Lengths in a formula, such as in `\hspace`          |50 times the font size in total                                        |The LaTeX source                        |
|Highlighted code with the trait `SyntaxHighlighting`|200,000 characters and half a second of work                           |Code in a single color                  |
|A single line of highlighted code, except on watchOS|5,000 characters                                                       |A line in a single color                |

The library also loads at most eight images from the internet at the same time, or three on watchOS. The others wait, and the ones that were requested last go first, because they’re most likely still on screen.

You can change the limits for image files with [`maximumByteCount`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/maximumByteCount) and [`maximumPixelCount`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/maximumPixelCount). All limits for images belong to the [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader), except for the number in a paragraph. If you write your own loader, pass the files on to that one, as shown in <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/LoadingImages>, or check them yourself.

### Limit the length of a text

There is no limit for the length of a text. Long documents are no problem as long as they consist of many paragraphs, because the library only lays out the visible ones right away. A single paragraph or HTML block, however, is always laid out as a whole. From about 50 KB, this can block the main thread for a tenth of a second or more.

If somebody else decides how long a text is, shorten it before you parse it:

```swift
let document = await MarkdownDocument.parse(String(answer.prefix(100_000)))
```