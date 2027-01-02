<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/AddingMenusAndActions",
  "metadataVersion" : "0.1.0",
  "role" : "collectionGroup",
  "title" : "Adding menus and actions to parts of a text"
}
-->

# Adding menus and actions to parts of a text

Offer your own commands for parts of a text, such as a link or an image, and decide what a tap on them does.

## Overview

Some parts of a text stand for something of their own, such as a link or an image. Your app can offer commands for these *items*, and react when someone taps them.

A long press on an item selects text, just like everywhere else in a document. If you’d rather show a menu, add one with [`markdownContextMenu(for:menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownContextMenu(for:menu:)-5vemy):

```swift
MarkdownView(message.text)
    .markdownContextMenu(for: .link) { item in
        MarkdownMenuButton("Save for Later", systemImage: "bookmark") {
            readingList.add(item.content.destination)
        }
        MarkdownLinkCommands(for: item.content)
    }
    .markdownContextMenu(for: .image) { item in
        if let image = item.loadedImage {
            MarkdownMenuButton("Save to Photos", systemImage: "square.and.arrow.down") {
                photos.save(image.cgImage)
            }
        }
    }
```

On iOS, iPadOS and visionOS, the menu opens after a long press, and on macOS and with a pointer after a secondary click. On an Apple TV, people move the focus to the item and hold down the button of the remote. watchOS has no such menu, but you can [react to a tap](#Decide-what-a-tap-does) on every platform.

Your closure receives a [`MarkdownTextItem`](/documentation/MarkdownRenderer/MarkdownTextItem), which describes the item and contains the document and the position in its text. It runs every time a menu could open, so the commands can depend on the item and on the state of your app.

People can still select the text of an item that has a menu. They only have to start next to it.

### Fill the menu

The menu contains exactly the commands you create, and you can use the same elements in the menu for selected text, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ExtendingTheSelectionMenu>:

|Element                                                                                                  |What it adds                                                                                                                                      |
|---------------------------------------------------------------------------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------|
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownMenuButton``   |A command                                                                                                                                         |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownMenuToggle``   |A command with a checkmark while something is turned on                                                                                           |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownMenuShareLink``|A command that shares a URL, a text or an image. It doesn’t appear on tvOS                                                                        |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownLinkCommands`` |The usual commands for a link, which are *Open Link*, *Copy Link* and *Share Link…*. They’re already translated, and tvOS only shows the first one|
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownMenuSection``  |A group that is separated from the other commands                                                                                                 |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownMenu``         |A submenu                                                                                                                                         |

To leave out one of the commands for a link, for example because your app has its own way to share something, exclude it:

```swift
.markdownContextMenu(for: .link) { item in
    MarkdownMenuButton("Send to a Friend", systemImage: "paperplane") { send(item.content) }
    MarkdownLinkCommands(for: item.content, excluding: .share)
}
```

If you don’t create any commands, there is no menu and no preview either, and the long press selects text again. To turn off a menu for a whole part of your app, pass `nil` to [`markdownContextMenu(for:menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownContextMenu(for:menu:)-3qxdn):

```swift
ConversationView()
    .markdownContextMenu(for: .link) { item in
        MarkdownMenuButton("Save for Later") { readingList.add(item.content.destination) }
    }

// Somewhere inside of ConversationView
MarkdownView(systemMessage)
    .markdownContextMenu(for: .link, menu: nil)
```

A menu replaces the one from further out and doesn’t extend it. If one view needs an additional command, put those they share into a function:

```swift
@MarkdownMenuBuilder
func linkCommands(for item: MarkdownTextItem<MarkdownLink>) -> MarkdownMenuContent {
    MarkdownMenuButton("Save for Later") { readingList.add(item.content.destination) }
    MarkdownLinkCommands(for: item.content)
}

MarkdownView(message.text)
    .markdownContextMenu(for: .link) { item in
        linkCommands(for: item)
        MarkdownMenuButton("Report", role: .destructive) { report(message, item) }
    }
```

This example also shows how a command knows its message. An item describes a part of a text, but not where that text comes from, so set the menu on each message if your commands need to know.

### Choose the items

Apply the modifier once for each type of item that needs a menu. You can choose from these types:

|Type                                                                                                                                                                                                                                   |Items                                                                                        |What a tap does by default                                                                                                                     |
|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|---------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------|
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownItemType/link``                                                                                                                              |All links                                                                                    |Opens the link if you allow it, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingUntrustedText>|
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownItemType/link(scheme:)``, ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownItemType/link(schemes:)``|The links whose address begins with certain schemes                                          |The same as for other links                                                                                                                    |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownItemType/image``                                                                                                                             |All images, whether they’re on a line of their own, within a line of text or animated        |Nothing                                                                                                                                        |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownItemType/image(type:)``                                                                                                                      |The `.standalone` images without text next to them, or the small `.inline` ones between words|The same as for other images                                                                                                                   |
|``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownItemType/any``                                                                                                                               |Everything above                                                                             |Depends on the item                                                                                                                            |

The type also determines the `content` of the item you receive, for example a [`MarkdownLink`](/documentation/MarkdownRendererCore/MarkdownLink).

A sentence can contain small images, such as an icon, and a menu or a tap that opens them in full size is often out of place there. Choose `.image(type: .standalone)` in that case, and the small ones keep behaving like the text around them:

```swift
MarkdownView(message.text)
    .markdownContextMenu(for: .image(type: .standalone)) { item in
        MarkdownMenuButton("Save Image") { save(item.content) }
    }
```

An image is `.inline` if it has text next to it in the same paragraph or table cell, because it’s then only as high as a line. The same goes for every image in a heading. All others are `.standalone`, even if there are several in a row or if they’re links.

If several types match an item, the more specific one wins, wherever you’ve set it. A menu for `.image(type: .inline)` therefore comes before one for `.image`, and email addresses can get a menu of their own:

```swift
MarkdownView(message.text)
    .markdownContextMenu(for: .link) { item in
        MarkdownMenuButton("Save for Later") { readingList.add(item.content.destination) }
    }
    .markdownContextMenu(for: .link(scheme: "mailto")) { item in
        MarkdownMenuButton("Add to Contacts") { contacts.add(item.content.destination) }
    }
```

If you set several menus for the same type, the one closest to the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) wins. Passing `nil` for a type also turns off the more specific ones from further out, so `.link` includes email addresses in that case.

Items can also contain each other, such as an image that is a link. The inner one then shows its menu, or the one of the outer item if it has none. With [`link`](/documentation/MarkdownRenderer/MarkdownTextItem/link), the menu of an image can offer the commands for its link as well:

```swift
.markdownContextMenu(for: .image) { item in
    MarkdownMenuButton("Save Image") { save(item.content) }
    if let link = item.link {
        MarkdownMenuSection("Link") { MarkdownLinkCommands(for: link) }
    }
}
```

### Show a preview

On iOS, iPadOS, tvOS and visionOS, the item lifts off the text while its menu is open. To show something else, such as more details, add a preview with [`markdownContextMenu(for:menu:preview:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownContextMenu(for:menu:preview:)):

```swift
MarkdownView(message.text)
    .markdownContextMenu(for: .link) { item in
        MarkdownMenuButton("Save for Later") { readingList.add(item.content.destination) }
    } preview: { item in
        Text(item.content.destination)
            .padding()
            .frame(width: 280)
    }
```

A tap on the preview does the same as a tap on the item. Context menus on macOS have no preview, so the same code only shows your commands there.

The preview grows and shrinks together with its content, for example when your app has looked something up. Show a `ProgressView` or a placeholder until then, because the item itself lifts off the text if the preview is empty when the menu opens.

> Important: Be careful with a preview that loads something from an address in the text, such as the page behind a link. Its server finds out that someone is reading the text, although nobody has opened the link. Only do that if you trust the text, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingUntrustedText>.

### Decide what a tap does

What a tap on an item does is its *primary action*. Replace it with [`markdownPrimaryAction(for:perform:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownPrimaryAction(for:perform:)-624q2), for example to show an image in full size:

```swift
struct MessageView: View {
    @State private var presentedImage: MarkdownTextItem<MarkdownImage>?

    let text: String

    var body: some View {
        MarkdownView(text)
            .markdownPrimaryAction(for: .image) { presentedImage = $0 }
            .sheet(item: $presentedImage) { item in
                if let image = item.loadedImage {
                    Image(image.cgImage, scale: image.scale, label: Text(item.plainText))
                        .resizable()
                        .scaledToFit()
                } else {
                    ContentUnavailableView(item.plainText, systemImage: "photo")
                }
            }
    }
}
```

You choose the items in the same way as for a menu, and `perform: nil` restores the default in a part of your app. The action also runs for a click, with the remote of an Apple TV, with VoiceOver, and for links with the keyboard.

To react to some of the items only, return a [`MarkdownPrimaryActionResult`](/documentation/MarkdownRenderer/MarkdownPrimaryActionResult) from your closure. With [`systemAction`](/documentation/MarkdownRenderer/MarkdownPrimaryActionResult/systemAction), the view does what it would do without your action, so a link still needs your permission to open:

```swift
MarkdownView(message.text)
    .markdownPrimaryAction(for: .link) { item in
        guard let order = orders[item.content.destination] else { return .systemAction }
        presentedOrder = order
        return .handled
    }
    .markdownAllowsOpeningLinks { $0.scheme == "https" }
```

### Show a popover next to an item

[`frame`](/documentation/MarkdownRenderer/MarkdownTextItem/frame) is the area of the item in the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView), so you can attach a popover to it. SwiftUI has popovers on iOS, iPadOS, macOS and visionOS:

```swift
struct MessageView: View {
    @State private var selectedLink: MarkdownTextItem<MarkdownLink>?

    let text: String

    var body: some View {
        MarkdownView(text)
            .markdownPrimaryAction(for: .link(scheme: "myapp")) { selectedLink = $0 }
            .popover(item: $selectedLink, attachmentAnchor: .rect(.rect(selectedLink?.frame ?? .zero))) { item in
                LinkDetails(link: item.content)
                    .presentationCompactAdaptation(.popover)
            }
    }
}
```

The area is the one at the moment of the tap. In UIKit and AppKit, [`rects(for:)`](/documentation/MarkdownRenderer/MarkdownTextView/rects(for:)) returns the current areas of any part of the text.

### Use a delegate in UIKit and AppKit

In UIKit and AppKit, [`MarkdownTextViewDelegate`](/documentation/MarkdownRenderer/MarkdownTextViewDelegate) has methods for the same purpose. They’re called for all types of items, and [`converted(to:)`](/documentation/MarkdownRenderer/MarkdownTextItem/converted(to:)) returns the item if it has the type you’re looking for. In addition, you receive the commands that the library has for an item, so you can keep them next to your own. At the moment, only links have some. This is how it works in UIKit:

```swift
extension MessageViewController: MarkdownTextViewDelegate {
    func markdownTextView(
        _ textView: MarkdownTextView,
        menuFor item: AnyMarkdownTextItem,
        suggestedActions: [UIMenuElement],
    ) -> UIMenu? {
        guard let link = item.converted(to: .link) else { return nil }
        let save = UIAction(title: "Save for Later", image: UIImage(systemName: "bookmark")) { [weak self] _ in
            self?.readingList.add(link.content.destination)
        }
        return UIMenu(children: suggestedActions + [save])
    }
}
```

Implement `markdownTextView(_:previewFor:)` as well to provide a view controller as the preview. In AppKit, you receive menu items instead:

```swift
extension MessageViewController: MarkdownTextViewDelegate {
    func markdownTextView(
        _ textView: MarkdownTextView,
        menuFor item: AnyMarkdownTextItem,
        suggestedItems: [NSMenuItem],
    ) -> NSMenu? {
        guard let link = item.converted(to: .link) else { return nil }
        let save = NSMenuItem(title: "Save for Later", action: #selector(saveLink), keyEquivalent: "")
        save.target = self
        save.representedObject = link.content.destination
        let menu = NSMenu()
        menu.items = suggestedItems + [save]
        return menu
    }
}
```

The suggested commands have identifiers, such as `markdownCopyLink`, so you can leave out some of them here as well. Return `nil` if an item has no menu. People then get the menu for selected text, as they do without these methods. To skip the small images in sentences, convert the item to `.image(type: .standalone)`, which returns `nil` for them.

To change the primary action, return one of your own. The method works like the one in `UITextViewDelegate`, and has a closure in place of the `UIAction` in AppKit:

```swift
func markdownTextView(
    _ textView: MarkdownTextView,
    primaryActionFor item: AnyMarkdownTextItem,
    defaultAction: UIAction?,
) -> UIAction? {
    guard let image = item.converted(to: .image) else { return defaultAction }
    return UIAction(title: "Show Image") { [weak self] _ in self?.showFullScreen(image) }
}
```

The view also calls it to find out whether an item reacts at all, for example to change the pointer. Only do something in the action, and not in the method itself.

Later versions can add other types of items. Handle the ones you know, and return `nil` or the default action for everything else, as in these examples. It also helps to implement the methods in an extension, because the compiler then warns you about a method with a small mistake in its name, which would never be called.

### Choose between openURL and your own action

You can handle links in two ways. Which one fits depends on what a tap means in your app:

- **The link leads to its address:** Allow links and replace the `openURL` action of the environment, for example to open websites within your app or to ask for confirmation first. <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingUntrustedText> shows how.
- **The link stands for something else:** Set a primary action, for example to show an order or a source. It receives the whole link with its text and its position, and not only the address.

A primary action for links replaces opening them. It runs for every link of its type, even if you haven’t allowed links with [`markdownAllowsOpeningLinks(where:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownAllowsOpeningLinks(where:)). That modifier and the `openURL` action of the environment are only used if you return [`systemAction`](/documentation/MarkdownRenderer/MarkdownPrimaryActionResult/systemAction). *Open Link* in a menu always follows your permission, and never runs your action.

With an action for a certain scheme, you can use links of your own in a text, such as `myapp:order/42`, while all other links behave as before. Keep two things in mind when you do:

- **Anyone can write such a link:** If the text comes from someone else or from a language model, it can contain a `myapp` link that you haven’t created. Look up what it refers to, ignore what you can’t find, and don’t delete, send or buy anything without asking first.
- **People can see the address:** *Copy Link* and *Share Link…* pass on `myapp:order/42` as it is. Without a menu of your own, both are in the menu for selected text on iOS, and *Copy Link* also is on macOS. Set a menu for the scheme to offer something more useful.

### Work with images

[`loadedImage`](/documentation/MarkdownRenderer/MarkdownTextItem/loadedImage) contains the image that is on screen, so you don’t have to load it again to share it or to show it in another view. It’s `nil` while the image is loading, if it couldn’t be loaded, and it can be `nil` after the system was low on memory.

To share the image, pass it to a [`MarkdownMenuShareLink`](/documentation/MarkdownRenderer/MarkdownMenuShareLink). On iOS, people can only save it to their photo library from there if the `Info.plist` of your app explains why, with the key `NSPhotoLibraryAddUsageDescription`.

The image isn’t always the original, because the library makes large ones smaller. Of an animated image, you get the frame that was visible at that moment. Check [`isAnimated`](/documentation/MarkdownRenderer/MarkdownLoadedImage/isAnimated) if a command doesn’t make sense for a single frame:

```swift
.markdownContextMenu(for: .image) { item in
    if let image = item.loadedImage, !image.isAnimated {
        MarkdownMenuButton("Use as Background") { background = image.cgImage }
    }
    MarkdownMenuButton("Save Original") { save(item.content) }
}
```

To get the original file, load the address in [`source`](/documentation/MarkdownRendererCore/MarkdownImage/source) yourself:

```swift
func originalFile(of image: MarkdownImage) async throws -> Data {
    guard let url = URL(string: image.source), url.scheme == "https" else { throw URLError(.unsupportedURL) }
    let (data, _) = try await session.data(from: url)
    return data
}
```

This is a second download that can fail, and the limits of [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) don’t apply to it. If you pass the same `session` to [`init(session:)`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/init(session:)), the file often still is in its cache. Images that are embedded in the text have a `data` URL as their address, which already contains the file.

If people can swipe through all images of a message, get them from the document with [`items(of:)`](/documentation/MarkdownRendererCore/MarkdownDocument/items(of:)). With `.image(type: .standalone)`, you leave out icons and other small images in sentences. These items aren’t on screen, so they have no `loadedImage`.

A few more things are special about images:

- **Images that are links:** A tap always belongs to the link, even if you’ve set an action for images.
- **Your own views:** ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownBlockType`` has an `image` as well, which replaces images on a line of their own with a view you provide, see <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/ShowingYourOwnViews>. The library doesn’t know what is inside of your view, so give it a `contextMenu(menuItems:)` or a gesture of its own.
- **watchOS:** Images within a line of text appear as text, so only those on a line of their own react to a tap.

### Work with text that is still arriving

While a text is streaming, its items change with every piece that arrives. A link at the end can already be visible although its address isn’t complete, and an item you’ve kept belongs to an older document than the one on screen. To find out whether two items are the same part of a message, compare their `content` and `range` instead of the items themselves.

Before you do something that lasts with a link, such as adding it to a list, look at [`isFinished`](/documentation/MarkdownRenderer/MarkdownStream/isFinished) if the message could still be arriving.

### Combine the menu with others

In a chat, the whole message often has a `contextMenu(menuItems:)` too. The more specific menu comes first, so a link shows its own one and not that of the message. What happens next to it depends on the platform:

- **iOS, iPadOS and visionOS:** A long press on the rest of the text opens the menu of the message and doesn’t select text.
- **macOS:** A secondary click on the text opens the menu for selected text. The menu of the message opens next to the text, or everywhere if you turn off the selection with ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/SwiftUICore/View/markdownTextSelection(_:)``.

With `disabled(_:)`, the items in a view have neither a menu nor a primary action, just like other controls.

### Support VoiceOver and the keyboard

You don’t have to do anything for VoiceOver. On iOS, it offers the commands of your menu as actions of the item, and on macOS, it opens the same menu as a click. An image with a primary action is also announced as a button.

An image between words isn’t an element of its own, so its commands and its primary action belong to the text around it, as long as it’s the only image there. The same goes for a link in a table cell.

Some items can’t be reached without touching or clicking them, so offer what is important in another place as well:

- **macOS:** The keyboard reaches links, but not images.
- **tvOS:** The remote reaches links, and images that are on a line of their own.

## Topics

### Adding menus

[`markdownContextMenu(for:menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownContextMenu(for:menu:)-5vemy)

Adds a context menu to parts of the text, such as links or images, in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

[`markdownContextMenu(for:menu:preview:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownContextMenu(for:menu:preview:))

Adds a context menu with a preview to parts of the text, such as links or images, in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

[`markdownContextMenu(for:menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownContextMenu(for:menu:)-3qxdn)

Turns off the context menu for parts of the text, such as links or images, in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

### Creating commands

[`MarkdownMenuButton`](/documentation/MarkdownRenderer/MarkdownMenuButton)

A command in the menu for selected text or in the context menu of a part of the text, such as a link.

[`MarkdownMenuToggle`](/documentation/MarkdownRenderer/MarkdownMenuToggle)

A command that turns something on and off, in the menu for selected text or for a part of the text, such as a link.

[`MarkdownMenuShareLink`](/documentation/MarkdownRenderer/MarkdownMenuShareLink)

A command that shares something, in the menu for selected text or for a part of the text, such as an image.

[`MarkdownLinkCommands`](/documentation/MarkdownRenderer/MarkdownLinkCommands)

The usual commands for a link, which open, copy and share it.

[`MarkdownMenuSection`](/documentation/MarkdownRenderer/MarkdownMenuSection)

A group of commands that is separated from the others, in the menu for selected text or for a part of the text.

[`MarkdownMenu`](/documentation/MarkdownRenderer/MarkdownMenu)

A submenu in the menu for selected text or in the context menu of a part of the text, such as a link.

### Reacting to a tap

[`markdownPrimaryAction(for:perform:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownPrimaryAction(for:perform:)-624q2)

Performs an action when the user taps parts of the text, such as links or images, in [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

[`markdownPrimaryAction(for:perform:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownPrimaryAction(for:perform:)-4y04i)

Performs an action when the user taps parts of the text, and decides whether the view does what it usually does.

[`MarkdownPrimaryActionResult`](/documentation/MarkdownRenderer/MarkdownPrimaryActionResult)

Tells a view what to do after your action for an item has run, see
[`markdownPrimaryAction(for:perform:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownPrimaryAction(for:perform:)-4y04i).

### Describing items

[`MarkdownItemType`](/documentation/MarkdownRenderer/MarkdownItemType)

The parts of a text that an app can add a context menu or an action to.

[`MarkdownImageType`](/documentation/MarkdownRenderer/MarkdownImageType)

Tells the large images of a text from the small ones in its sentences, see [`image(type:)`](/documentation/MarkdownRenderer/MarkdownItemType/image(type:)).

[`MarkdownTextItem`](/documentation/MarkdownRenderer/MarkdownTextItem)

A part of the text that the user interacts with, such as a link or an image.

[`AnyMarkdownTextItem`](/documentation/MarkdownRenderer/AnyMarkdownTextItem)

An item of any type, as the delegate of a text view receives it.

[`MarkdownItemContent`](/documentation/MarkdownRenderer/MarkdownItemContent)

What a [`MarkdownTextItem`](/documentation/MarkdownRenderer/MarkdownTextItem) is, for the delegate of a text view and for [`any`](/documentation/MarkdownRenderer/MarkdownItemType/any).

