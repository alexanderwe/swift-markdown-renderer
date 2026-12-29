<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/ShowingUntrustedText",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Showing text you do not trust"
}
-->

# Showing text you do not trust

Decide what images and links may do in text that comes from other people or from a language model.

## Overview

Markdown cannot run code, and HTML is only shown as text, unless your app has a view for it, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingYourOwnViews>. Images and links still deserve attention, because a document decides where they lead.

### Images

Loading an image tells its server that the text was read. The URL can contain more than that: a language model can be tricked into writing parts of a conversation into it. The standard [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) only uses secure connections, but it loads images from everywhere. Turn images off to show their alternative text instead:

```swift
MarkdownView(document)
    .markdownImageLoader(nil)
```

You can also restrict them to servers you know:

```swift
struct TrustedImageLoader: MarkdownImageLoader {
    let hosts: Set<String>

    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard let host = url.host(), hosts.contains(host) else { throw .unsupportedURL }
        return try await MarkdownRemoteImageLoader().image(for: url)
    }
}
```

This only checks the address in the document. The standard loader also follows a redirect from a server you trust to another one, as long as the connection is secure. If that matters to you, download the data in your own loader.

### Links

Links are opened with the `openURL` action of the environment. They can open other apps, and their text can differ from their destination. Replace the action to ask first:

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

Links to files do nothing, because they could start any app on a Mac. Turn them on with [`markdownOpensFileLinks(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownOpensFileLinks(_:)).