<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/LoadingImages",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Loading images"
}
-->

# Loading images

Show images from the internet, from the text itself or from your app, and keep animated ones moving.

## Overview

A text doesn’t load any images until you allow it. People see the alternative text instead. To turn images on, choose a loader:

```swift
MarkdownView(text)
    .markdownImageLoader(.remote)
```

[`remote`](/documentation/MarkdownRenderer/MarkdownImageLoader/remote) downloads images through secure connections, and also shows images that are embedded in the text as a `data` URL. If you only want the embedded ones, use [`embedded`](/documentation/MarkdownRenderer/MarkdownImageLoader/embedded). Before you load images in a text from other people or from a language model, read <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingUntrustedText>.

The modifier applies to every [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) inside a view, so you can set it once for your whole app. Pass `nil` to turn images off again for a part of it.

Both are a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) with different settings. To download images with your app’s networking code, create one with your own session. To get images from somewhere else, implement a [`MarkdownImageLoader`](/documentation/MarkdownRenderer/MarkdownImageLoader).

### Use your app’s networking code

[`init(session:)`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/init(session:)) accepts a `URLSession`, for example one with other timeouts. If your app has its own type for requests, conform it to [`MarkdownImageSession`](/documentation/MarkdownRenderer/MarkdownImageSession):

```swift
extension APIClient: MarkdownImageSession {
    func data(for request: MarkdownImageRequest) async throws(MarkdownImageError) -> Data {
        do {
            return try await download(request.url)
        } catch {
            throw .loadingFailed(error)
        }
    }
}
```

Then create the loader with it:

```swift
MarkdownView(text)
    .markdownImageLoader(MarkdownRemoteImageLoader(session: client))
```

The loader still checks the address, the size and the contents of every file, and animated images work without any changes.

> Important: The text decides which servers receive a request. Whichever session you use, only add tokens and cookies for your own servers. Otherwise a stranger could receive them.

A `URLSession` handles the following points for you. In your own type, take care of them yourself:

- **Status codes:** Throw an error if the server reports a failure. Otherwise the library takes the error page for a damaged image and doesn’t request it again.
- **Redirects:** If your code follows them, check each address with ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownImageRequest/allowsRedirect(to:)``.
- **Size:** The loader refuses files that are larger than ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownImageRequest/maximumByteCount``, but only once they’ve arrived. If you can, stop the download before that.

### Load images from other places

A [`MarkdownImageLoader`](/documentation/MarkdownRenderer/MarkdownImageLoader) receives the URL from the document and returns the image, or throws an error to show the alternative text instead.

This loader shows files from your app bundle for URLs such as `app:ball.gif`:

```swift
struct AppImageLoader: MarkdownImageLoader {
    private let loader = {
        var loader = MarkdownRemoteImageLoader()
        loader.allowedSchemes = ["file"]
        return loader
    }()

    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard url.scheme == "app",
              let file = Bundle.main.url(forResource: url.lastPathComponent, withExtension: nil)
        else { throw .unsupportedURL }
        return try await loader.image(for: file)
    }
}
```

Set it on any view, and every [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) inside uses it:

```swift
MarkdownView("![A ball](app:ball.gif)")
    .markdownImageLoader(AppImageLoader())
```

In UIKit and AppKit, set [`imageLoader`](/documentation/MarkdownRenderer/MarkdownTextView/imageLoader), which also starts without a loader.

If an image from a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) doesn’t show up, the log tells you why. In Xcode or the Console app, search for the subsystem `MarkdownRenderer`.

### Support animated images

GIF, PNG, WebP, HEIC and AVIF files can contain several frames. The library finds them when a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) reads the file, so let your loader find the file and pass it on, as in the example above. If you decode it into a `CGImage` yourself, you only get a single frame, and an image you create with [`init(cgImage:scale:)`](/documentation/MarkdownRenderer/MarkdownLoadedImage/init(cgImage:scale:)) never moves.

Playing the frames is up to the views: they show each one at the right time, pause when nobody can see them, and respect the device’s accessibility settings.

If you only have the data of a file, for example from a database or after decrypting it, pass it on as a `data` URL. The type `application/octet-stream` works for all formats, because the library recognizes them by their content:

```swift
final class StoredImageLoader: MarkdownImageLoader {
    private let store: ImageStore
    private let loader = MarkdownRemoteImageLoader()

    init(store: ImageStore) {
        self.store = store
    }

    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard let data = await store.data(for: url),
              let file = URL(string: "data:application/octet-stream;base64,\(data.base64EncodedString())")
        else { throw .unsupportedURL }
        return try await loader.image(for: file)
    }
}
```

If your loader or session is a class, create it once and keep it outside the `body` of your view. Views share their images when their loaders are equal, and two separate objects never are.

The limits of the inner loader also apply to your files. An image that is larger than [`maximumPixelLength`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/maximumPixelLength) shows only its first frame. To keep all images still, set [`loadsAnimations`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/loadsAnimations) to `false`.

### Offer commands for images

To let people save an image or open it in full size, add a context menu or an action for a tap. You can also limit both to images that stand on their own, so that small ones in a sentence still behave like text. <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/AddingMenusAndActions> shows how.

### Let people pause animated images

Movement next to a text can make it hard to read. That’s why animated images that stand on their own come with a button in the corner, so people can pause them and play them again. If an image is also a link, the button only takes up its corner, and the rest of the image still opens the link.

You don’t have to set anything up. The button uses Liquid Glass where it’s available, and VoiceOver offers pausing and playing as an action of the image. On a Mac, the button of a playing image stays out of the way until the pointer is over the image, and a paused image always shows it. tvOS and watchOS have no button.

Images within a line of text or a table don’t get a button, and neither do images with a side shorter than 88 points, because it would cover too much of them.

The library also follows the device’s accessibility settings. If someone turns on *Reduce Motion* or turns off *Auto-Play Animated Images*, images don’t start on their own anymore. People can still use the button to play the ones they want to see.

When someone pauses an image, it stays paused while they scroll and while more text arrives. This lasts until your app closes, or until they turn automatic playback on or off in the settings.

If the button doesn’t fit your design, hide it with the theme:

```swift
var theme = MarkdownTheme.default
theme.image.showsPlaybackButton = false

MarkdownView(text)
    .markdownTheme(theme)
```