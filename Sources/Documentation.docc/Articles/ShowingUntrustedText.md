# Rendering untrusted Markdown

Control what images and links can do in text that comes from other people or from a language model.

## Overview

Markdown can't run code. Tags that format text, such as `<sub>`, are rendered without their attributes, and all other HTML is only shown as text unless you provide a view for it, see <doc:ShowingYourOwnViews>. Images and links need your attention, because the document decides where they lead.

A text can't use up your app's memory either: the library only loads a few images at the same time, refuses images that would need too much memory, and shows at most 1,000 images and formulas in a paragraph. After that, their alternative text or source appears instead.

### Images

Loading an image tells its server that the text was read. The URL can reveal much more than that: a language model can be tricked into writing parts of a conversation into it. By default, a ``/MarkdownRenderer/MarkdownRemoteImageLoader`` loads images from any server, as long as the connection is secure. Turn images off to show their alternative text instead:

```swift
MarkdownView(document)
    .markdownImageLoader(nil)
```

Animated images play automatically. To only show their first frame, turn off ``/MarkdownRenderer/MarkdownRemoteImageLoader/loadsAnimations``:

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

This loader only checks the address in the document. The default loader behind it also follows redirects from a trusted server to any other one, as long as the connection is secure. If you need to prevent that, download the images with a session of your own that follows no redirects, see <doc:LoadingImages>.

Downloaded images stay in a cache of up to 200 MB on the device. To use another cache or none at all, give the loader your own `URLSession`, see <doc:LoadingImages>.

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

Links to files and to file servers, such as `smb` addresses, do nothing by default, because they could start any app on a Mac or connect it to a stranger's server. If you trust the text, enable them with ``/MarkdownRenderer/SwiftUICore/View/markdownOpensFileLinks(_:)``.
