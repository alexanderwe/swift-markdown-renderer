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

Markdown can’t run code. Tags that format text, such as `<sub>`, are rendered without their attributes, and all other HTML is only shown as text unless you provide a view for it, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingYourOwnViews>. Images and links need your attention, because the document decides where they lead.

A few kilobytes of Markdown can also contain thousands of images and formulas. Limits that are always on keep such a text from using up your app’s memory, see [Built-in limits](#Built-in-limits).

### Images

Loading an image tells its server that the text was read. The URL can reveal much more than that: a language model can be tricked into writing parts of a conversation into it. By default, a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) loads images from any server, as long as the connection is secure. Turn images off to show their alternative text instead:

```swift
MarkdownView(document)
    .markdownImageLoader(nil)
```

Animated images play automatically. To only show their first frame, turn off [`loadsAnimations`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/loadsAnimations):

```swift
var loader = MarkdownRemoteImageLoader()
loader.loadsAnimations = false

MarkdownView(text)
    .markdownImageLoader(loader)
```

You can also restrict images to servers you trust:

```swift
struct TrustedImageLoader: MarkdownImageLoader {
    let hosts: Set<String>

    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard let host = url.host(), hosts.contains(host) else { throw .unsupportedURL }
        return try await MarkdownRemoteImageLoader().image(for: url)
    }
}
```

This loader only checks the address in the document. The default loader behind it also follows redirects from a trusted server to any other one, as long as the connection is secure. If you need to prevent that, download the images with a session of your own that follows no redirects, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/LoadingImages>.

Downloaded images stay in a cache of up to 200 MB on the device. To use another cache or none at all, give the loader your own `URLSession`, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/LoadingImages>.

### Links

Links open with the `openURL` action of the environment. They can open other apps, and their text can differ from their destination. Replace the action to ask for confirmation first:

```swift
struct CarefulView: View {
    let document: MarkdownDocument
    @State private var link: URL?
    @State private var asksToOpen = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        MarkdownView(document)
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

Links to files and to file servers, such as `smb` addresses, do nothing by default, because they could start any app on a Mac or connect it to a stranger’s server. If you trust the text, enable them with [`markdownOpensFileLinks(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownOpensFileLinks(_:)).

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