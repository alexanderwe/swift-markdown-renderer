# Loading images from your own sources

Show images that are part of your app or come from a place the default loader can't reach, and keep animated ones moving.

## Overview

By default, a ``/MarkdownRenderer/MarkdownRemoteImageLoader`` downloads images through secure connections. To download them with the networking code of your app, give that loader your own session. To get them from somewhere else, implement a ``/MarkdownRenderer/MarkdownImageLoader``.

### Use the networking code of your app

``/MarkdownRenderer/MarkdownRemoteImageLoader/init(session:)`` accepts a `URLSession`, for example one with other timeouts. If your app has its own type for requests, conform it to ``/MarkdownRenderer/MarkdownImageSession``:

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

- **Status codes:** Throw an error if the server reports a failure. Otherwise the page with the error counts as a damaged image, and isn't requested again.
- **Redirects:** If your code follows them, check each address with ``/MarkdownRenderer/MarkdownImageRequest/allowsRedirect(to:)``.
- **Size:** The loader refuses files that are larger than ``/MarkdownRenderer/MarkdownImageRequest/maximumByteCount``, but only when they have arrived. Stop the download earlier if you can.

### Load images from other places

A ``/MarkdownRenderer/MarkdownImageLoader`` receives the URL from the document and returns the image, or throws an error to show the alternative text instead.

This loader shows files from the bundle of your app for URLs such as `app:ball.gif`:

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

Set it for all views within a view:

```swift
MarkdownView("![A ball](app:ball.gif)")
    .markdownImageLoader(AppImageLoader())
```

In UIKit and AppKit, set ``/MarkdownRenderer/MarkdownTextView/imageLoader``.

### Support animated images

GIF, PNG, WebP, HEIC and AVIF files can contain several frames. The library only finds them if a ``/MarkdownRenderer/MarkdownRemoteImageLoader`` reads the file, so your loader should find the file and pass it on, as in the example above:

- **Don't decode the file yourself.** A `CGImage` is a single frame. An image you create with ``/MarkdownRenderer/MarkdownLoadedImage/init(cgImage:scale:)`` never moves.
- **Return the result unchanged.** If you create a new image from its ``/MarkdownRenderer/MarkdownLoadedImage/cgImage``, only the first frame is left.
- **Don't play anything yourself.** The views show the frames at the right time, pause when nobody can see them, and respect the accessibility settings of the device.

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

Create a loader or a session that is a class only once, and not in the `body` of a view. Views share their images if their loaders are equal, and two objects never are.

The limits of the inner loader also apply to your files. An image that is larger than ``/MarkdownRenderer/MarkdownRemoteImageLoader/maximumPixelLength`` shows only its first frame. To keep all images still, set ``/MarkdownRenderer/MarkdownRemoteImageLoader/loadsAnimations`` to `false`.

### Let people pause animated images

Movement next to a text can make it hard to read. That's why animated images that stand on their own come with a button in the corner, so people can pause them and play them again. If an image is also a link, the button only takes up its corner, and the rest of the image still opens the link.

You don't have to set anything up. The button uses Liquid Glass where it's available, and VoiceOver offers the same as an action of the image. On a Mac, the button stays out of the way until you move the pointer over the image. Images within a line of text or a table don't get a button, and neither do images with a side shorter than 88 points, because it would cover too much of them.

The library also follows the accessibility settings of the device. If someone turns on *Reduce Motion* or turns off *Auto-Play Animated Images*, images don't start on their own anymore. People can still use the button to play the ones they want to see.

When someone pauses an image, it stays paused while they scroll and while more text arrives. This lasts until your app closes, or until they turn automatic playback on or off in the settings.

If the button doesn't fit your design, hide it with the theme:

```swift
var theme = MarkdownTheme.default
theme.image.showsPlaybackButton = false

MarkdownView(text)
    .markdownTheme(theme)
```
