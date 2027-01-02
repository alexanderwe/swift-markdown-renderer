#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// The way from the modifiers for parts of a text to the view.
@MainActor
struct ItemModifierTests {
    @Observable
    final class Model {
        var count = 0
        @ObservationIgnored var chosen: [String] = []
        @ObservationIgnored var updates = 0
    }

    /// Creates other closures whenever the number changes.
    private struct Content: View {
        // MARK: - Public Properties
        let model: Model

        // MARK: - Subviews
        var body: some View {
            let count = model.count
            Reader(model: model)
                .markdownContextMenu(for: .link) { item in
                    MarkdownMenuButton("Choose \(count)") { model.chosen.append("\(count) \(item.content.destination)") }
                }
                .markdownPrimaryAction(for: .link) { model.chosen.append("\(count) tap \($0.content.destination)") }
        }
    }

    /// Is only updated if its environment changes.
    private struct Reader: View {
        // MARK: - Public Properties
        // This is not the usual order on purpose, see `EditMenuModifierTests`.
        let model: Model

        // MARK: - Environment Properties
        @Environment(\.markdownItemMenus) private var menus
        @Environment(\.markdownItemActions) private var actions

        // MARK: - Subviews
        var body: some View {
            model.updates += 1
            return MarkdownView(MarkdownDocument(parsing: "[a](https://a.com)")).opacity(menus.isEmpty || actions.isEmpty ? 0 : 1)
        }
    }

    /// Only knows a single image, which has two pixels per point.
    private struct BadgeLoader: MarkdownImageLoader {
        func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
            let context = CGContext(
                data: nil, width: 180, height: 40, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            )
            guard url.lastPathComponent == "badge.png", let image = context?.makeImage() else { throw .unsupportedURL }
            return MarkdownLoadedImage(cgImage: image, scale: 2)
        }
    }

    private static let source = "[a](https://a.com) [b](mailto:b@b.com) ![c](badge.png) [![d](badge.png)](https://d.com)"

    /// Taps the link or the image at a position in the text.
    private func tap(_ offset: Int, in view: MarkdownTextView) throws {
        // The innermost item is the last one.
        try view.activate(#require(view.textItems(at: offset).last))
    }

    // MARK: Primary action
    @Test("The actions know the current state, although new closures update no views")
    func actionsKnowTheCurrentState() async throws {
        let model = Model()
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        try tap(0, in: view)
        #expect(model.chosen == ["0 tap https://a.com"])
        // At the start of a process, SwiftUI can take equal values in the environment for different ones, so the first changes
        // can update the view. If the holders did not stay the same, every change would.
        var (count, isCurrent, isUpdated) = (0, false, true)
        await host.wait {
            let updates = model.updates
            count += 1
            model.count = count
            host.layOut()
            try? tap(0, in: view)
            isCurrent = model.chosen.last == "\(count) tap https://a.com"
            isUpdated = model.updates != updates
            return !isCurrent || !isUpdated
        }
        #expect(isCurrent && !isUpdated)
    }

    @Test("A scheme comes before all links, the innermost modifier wins, and a linked image counts as a link")
    func theMostSpecificActionWins() throws {
        var taps: [String] = []
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: Self.source))
                .markdownPrimaryAction(for: .link) { taps.append("link \($0.content.destination)") }
                .markdownPrimaryAction(for: .link) { _ in taps.append("outer") }
                .markdownPrimaryAction(for: .link(scheme: "mailto")) { taps.append("mail \($0.content.destination)") }
                .markdownPrimaryAction(for: .image) { taps.append("image \($0.content.source)") },
        )
        let view = try #require(host.textView)
        for offset in [0, 2, 4, 6] { try tap(offset, in: view) }
        #expect(taps == ["link https://a.com", "mail mailto:b@b.com", "image badge.png", "link https://d.com"])
    }

    @Test("An action can leave a link to the permission and the action of the environment")
    func actionsCanContinue() throws {
        var (opened, taps): ([URL], [String]) = ([], [])
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: "[a](https://a.com) [b](smb://b.com) [c](https://c.com) ![d](d.png)"))
                .markdownPrimaryAction(for: .any) { item in
                    taps.append(item.plainText)
                    return item.link?.url?.host() == "c.com" ? .handled : .systemAction
                }
                .markdownAllowsOpeningLinks { $0.scheme == "https" }
                .environment(\.openURL, OpenURLAction { opened.append($0); return .handled }),
        )
        let view = try #require(host.textView)
        for offset in [0, 2, 4, 6] { try tap(offset, in: view) }
        #expect(taps == ["a", "b", "c", "d"])
        #expect(opened.map(\.absoluteString) == ["https://a.com"])
        // Nothing has happened, so a click on the image still belongs to the views around it.
        #expect(!view.activateImage(at: 6))
    }

    @Test("Without an action, an inner view does what it usually does, although the view around it has one")
    func innerViewsWithoutAction() throws {
        var (opened, taps): (Int, [String]) = (0, [])
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: Self.source))
                .markdownPrimaryAction(for: .link, perform: nil)
                .markdownPrimaryAction(for: .link) { _ in taps.append("link") }
                .markdownPrimaryAction(for: .link(schemes: ["https", "mailto"])) { _ in taps.append("scheme") }
                .markdownPrimaryAction(for: .image) { _ in taps.append("image") }
                .markdownAllowsOpeningLinks()
                .environment(\.openURL, OpenURLAction { _ in opened += 1; return .handled }),
        )
        let view = try #require(host.textView)
        for offset in [0, 2, 4] { try tap(offset, in: view) }
        #expect(opened == 2 && taps == ["image"])
    }

    @Test("An action replaces opening the link, but a command that opens it still works")
    func anActionReplacesOpening() throws {
        var (opened, taps): ([URL], Int) = ([], 0)
        let view = MarkdownView(MarkdownDocument(parsing: Self.source))
            .markdownAllowsOpeningLinks()
            .environment(\.openURL, OpenURLAction { opened.append($0); return .handled })
        let plain = try #require(HostedView(view).textView)
        try tap(0, in: plain)
        #expect(opened.map(\.absoluteString) == ["https://a.com"])

        let other = try #require(HostedView(view.markdownPrimaryAction(for: .link) { _ in taps += 1 }).textView)
        try tap(0, in: other)
        #expect(opened.count == 1 && taps == 1)
        other.open(UnitLink(destination: "https://a.com", range: NSRange(location: 0, length: 1)))
        #expect(opened.count == 2 && taps == 1)
    }

    @Test("An action for a scheme also runs if the link is not allowed, and other links still follow the permission")
    func actionsNeedNoPermission() throws {
        var (opened, taps): ([URL], Int) = ([], 0)
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: Self.source))
                .markdownPrimaryAction(for: .link(scheme: "mailto")) { _ in taps += 1 }
                .markdownAllowsOpeningLinks { $0.scheme == "https" }
                .environment(\.openURL, OpenURLAction { opened.append($0); return .handled }),
        )
        let view = try #require(host.textView)
        for offset in [0, 2] { try tap(offset, in: view) }
        #expect(taps == 1)
        #expect(opened.map(\.absoluteString) == ["https://a.com"])
    }

    @Test("A disabled view has no actions and no menus")
    func disabledViews() throws {
        var taps = 0
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: Self.source))
                .markdownPrimaryAction(for: .image) { _ in taps += 1 }
                .markdownContextMenu(for: .image) { _ in MarkdownMenuButton("Menu") {} }
                .disabled(true),
        )
        let view = try #require(host.textView)
        try tap(4, in: view)
        #expect(taps == 0)
        #expect(!view.hasPrimaryAction(forImageAt: 4))
        #expect(view.contextMenu(for: view.textItems(at: 4)) == nil)
    }

    // MARK: Images
    @Test("An item has the image in its original size once it is loaded, and a linked one as well")
    func itemsContainLoadedImage() async throws {
        let document = MarkdownDocument(parsing: "![c](badge.png) ![e](missing.png)")
        let host = HostedView(MarkdownView(document).markdownImageLoader(BadgeLoader()))
        let view = try #require(host.textView)
        await host.wait { view.imageItem(at: 0)?.loadedImage != nil }
        let image = try #require(view.imageItem(at: 0)?.converted(to: .image)?.loadedImage)
        #expect(image.size == CGSize(width: 90, height: 20))
        #expect(image.scale == 2)
        #expect(!image.isAnimated)
        #expect(view.imageItem(at: 2)?.loadedImage == nil)
    }

    // MARK: Position
    @Test("An item knows its area, and of a link in several lines the one that was touched")
    func frames() throws {
        let document =
            MarkdownDocument(parsing: "Text [" + String(repeating: "word ", count: 30) + "end](https://a.com)\n\n![d](d.png)")
        let host = HostedView(MarkdownView(document).frame(width: 200))
        let view = try #require(host.textView)
        let link = try #require(view.textItems(at: 6).first)
        let lines = view.rects(for: link.range)
        #expect(lines.count > 2)
        #expect(link.frame == lines[0])
        let touched = try #require(view.textItems(at: CGPoint(x: lines[1].midX, y: lines[1].midY)).first)
        #expect(touched.frame == lines[1] && touched.id == link.id)
        let image = try #require(view.textItems(at: (document.text as NSString).length - 1).first?.frame)
        #expect(image.minY > lines[lines.count - 1].maxY && image.width > 0)
        #expect(document.items(of: .link).first?.frame == nil)
    }

    @Test("The areas in a wide table follow it while it scrolls, and are missing for what is out of sight")
    func framesInWideTables() throws {
        let columns = String(repeating: "| Column ", count: 10)
        let source = "\(columns)|\n\(String(repeating: "|---", count: 10))|\n\(columns)| [link](https://a.com) |"
        let document = MarkdownDocument(parsing: source.replacing("| Column | [link]", with: "| [link]"))
        let host = HostedView(MarkdownView(document).markdownTableLayout(.scrolls).frame(width: 200))
        let view = try #require(host.textView)
        let range = try #require(document.items(of: .link).first?.range)
        #expect(view.rects(for: range).isEmpty)
        #expect(view.textItems(at: range.location).first?.frame == nil)

        let layout = view.controller.layout
        let index = try #require(layout.unitIndex(forTextOffset: range.location))
        let content = try #require(layout.wideContent(ofUnitAt: index))
        view.controller.scroll(content.id, to: content.maximumOffset)
        let frame = try #require(view.textItems(at: range.location).first?.frame)
        #expect(view.rects(for: range) == [frame])
        #expect(view.bounds.contains(frame) && frame.width > 10)
        view.controller.scroll(content.id, to: content.maximumOffset - 5)
        #expect(view.rects(for: range).first?.minX == frame.minX + 5)
    }

    @Test("Ranges outside of the text have no areas", arguments: [
        NSRange(location: -1, length: 3), NSRange(location: 0, length: 0), NSRange(location: 4, length: 1),
        NSRange(location: NSNotFound, length: 1), NSRange(location: .max, length: .max),
    ])
    func invalidRanges(range: NSRange) throws {
        let view = try #require(HostedView(MarkdownView(MarkdownDocument(parsing: "Text"))).textView)
        #expect(view.rects(for: range).isEmpty)
        #expect(view.rects(for: NSRange(location: 2, length: .max)).count == 1)
    }

    // MARK: Menus
    private func titles(at offset: Int, in view: MarkdownTextView) -> [String]? {
        #if canImport(UIKit)
        view.contextMenu(for: view.textItems(at: offset))?.menu.children.map(\.title)
        #else
        view.contextMenu(for: view.textItems(at: offset))?.items.map(\.title)
        #endif
    }

    @Test("The menu knows the current state")
    func menusKnowTheCurrentState() async throws {
        let model = Model()
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        #expect(titles(at: 0, in: view) == ["Choose 0"])
        model.count = 1
        await host.wait { titles(at: 0, in: view) == ["Choose 1"] }
        #expect(titles(at: 0, in: view) == ["Choose 1"])
    }

    @Test("Without commands there is no menu, and a linked image shows the one of its link instead")
    func emptyMenus() throws {
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: Self.source))
                .markdownContextMenu(for: .image) { item in
                    if item.range.location == 4 { MarkdownMenuButton("Image") {} }
                }
                .markdownContextMenu(for: .link(scheme: "mailto")) { _ in }
                .markdownContextMenu(for: .link) { _ in MarkdownMenuButton("Link") {} },
        )
        let view = try #require(host.textView)
        #expect(titles(at: 0, in: view) == ["Link"])
        #expect(titles(at: 2, in: view) == nil)
        #expect(titles(at: 4, in: view) == ["Image"])
        #expect(titles(at: 6, in: view) == ["Link"])
        let plain = try #require(HostedView(MarkdownView(MarkdownDocument(parsing: Self.source))).textView)
        #expect(titles(at: 0, in: plain) == nil)
    }

    @Test("An inner view can turn off the menus of the views around it, also those for a scheme")
    func innerViewsWithoutMenu() throws {
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: Self.source))
                .markdownContextMenu(for: .link, menu: nil)
                .markdownContextMenu(for: .link(scheme: "mailto")) { _ in MarkdownMenuButton("Mail") {} }
                .markdownContextMenu(for: .any) { _ in MarkdownMenuButton("Any") {} },
        )
        let view = try #require(host.textView)
        #expect([0, 2, 4].map { titles(at: $0, in: view) } == [nil, nil, ["Any"]])
    }

    /// The titles and the state of all commands. Groups are in brackets, or between separators on macOS.
    private func outline(of view: MarkdownTextView) throws -> [String] {
        #if canImport(UIKit)
        func outline(_ elements: [UIMenuElement]) -> [String] {
            elements.map { element in
                guard let menu = element as? UIMenu else {
                    return element.title + ((element as? UIAction)?.state == .on ? " ✓" : "")
                }
                return menu.title + "[" + outline(menu.children).joined(separator: ", ") + "]"
            }
        }
        return try outline(#require(view.contextMenu(for: view.textItems(at: 0))).menu.children)
        #else
        return try #require(view.contextMenu(for: view.textItems(at: 0))).items.map { item in
            item.isSeparatorItem ? "-" : (item.isSectionHeader ? "# " : "") + item.title + (item.state == .on ? " ✓" : "")
        }
        #endif
    }

    @Test("A menu can contain toggles, sections, sharing and the usual commands for a link")
    func otherMenuItems() throws {
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: "[a](https://a.com)"))
                .markdownContextMenu(for: .link) { item in
                    MarkdownMenuToggle("On", isOn: .constant(true))
                    MarkdownMenuToggle("Off", isOn: .constant(false))
                    MarkdownMenuSection("Link") { MarkdownLinkCommands(for: item.content) }
                    MarkdownMenuShareLink("Send", item: item.plainText)
                }
                .markdownAllowsOpeningLinks(),
        )
        let outline = try outline(of: #require(host.textView))
        #if os(tvOS)
        #expect(outline == ["On ✓", "Off", "Link[Open Link]"])
        #elseif canImport(UIKit)
        #expect(outline == ["On ✓", "Off", "Link[Open Link, Copy Link, Share Link…]", "Send"])
        #else
        #expect(outline == ["On ✓", "Off", "-", "# Link", "Open Link", "Copy Link", "Share…", "-", "Send"])
        #endif
    }

    @Test("The commands for a link contain no Open Link if the app allows no links")
    func linkCommandsNeedPermission() throws {
        let view = MarkdownView(MarkdownDocument(parsing: "[a](https://a.com)"))
            .markdownContextMenu(for: .link) { item in
                MarkdownMenuButton("Mine") {}
                MarkdownLinkCommands(for: item.content)
            }
        #if os(tvOS)
        let commands: [String] = []
        #elseif canImport(UIKit)
        let commands = ["Copy Link", "Share Link…"]
        #else
        let commands = ["Copy Link", "Share…"]
        #endif
        #expect(try outline(of: #require(HostedView(view).textView)) == ["Mine"] + commands)
    }

    @Test("A menu and an action for images without text next to them leave the small images in a sentence alone")
    func standaloneImages() throws {
        var taps: [String] = []
        let document = MarkdownDocument(parsing: "![a](a.png)\n\nText ![b](b.png)")
        let offsets = document.items(of: .image).map(\.range.location)
        let host = HostedView(
            MarkdownView(document)
                .markdownContextMenu(for: .image(type: .standalone)) { _ in MarkdownMenuButton("Save") {} }
                .markdownPrimaryAction(for: .image(type: .standalone)) { taps.append($0.plainText) },
        )
        let view = try #require(host.textView)
        #expect(offsets.map { titles(at: $0, in: view) } == [["Save"], nil])
        #expect(offsets.map(view.hasPrimaryAction) == [true, false])
        for offset in offsets { try tap(offset, in: view) }
        #expect(taps == ["a"])
    }

    @Test("An app can leave out some of the commands for a link", arguments: [
        (.open, ["Copy", "Share"]), (.copy, ["Open", "Share"]), (.share, ["Open", "Copy"]), ([.copy, .share], ["Open"]),
        ([], ["Open", "Copy", "Share"]),
    ] as [(MarkdownLinkCommands.Commands, [String])])
    func excludedLinkCommands(excludedCommands: MarkdownLinkCommands.Commands, remaining: [String]) throws {
        let view = MarkdownView(MarkdownDocument(parsing: "[a](https://a.com)"))
            .markdownContextMenu(for: .link) { item in
                MarkdownMenuButton("Mine") {}
                MarkdownLinkCommands(for: item.content, excluding: excludedCommands)
            }
            .markdownAllowsOpeningLinks()
        #if os(tvOS)
        let remaining = remaining.filter { $0 == "Open" }
        #endif
        let commands = try outline(of: #require(HostedView(view).textView)).dropFirst()
        #expect(commands.compactMap { $0.split(whereSeparator: { " …".contains($0) }).first.map(String.init) } == remaining)
    }

    @Test("Without any commands in its sections and submenus, a menu does not appear", arguments: [
        ("[a](https://a.com)", [.open, .copy, .share]), ("[a](https://[)", []),
    ] as [(String, MarkdownLinkCommands.Commands)])
    func emptySections(source: String, excludedCommands: MarkdownLinkCommands.Commands) throws {
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: source))
                .markdownContextMenu(for: .link) { item in
                    MarkdownMenuSection("Link") { MarkdownLinkCommands(for: item.content, excluding: excludedCommands) }
                    MarkdownMenu("More") { MarkdownLinkCommands(for: item.content, excluding: excludedCommands) }
                }
                .markdownAllowsOpeningLinks(),
        )
        let view = try #require(host.textView)
        #expect(!view.textItems(at: 0).isEmpty)
        #expect(view.contextMenu(for: view.textItems(at: 0)) == nil)
    }

    @Test("A toggle changes the state of the app")
    func togglesChangeState() throws {
        var isOn = false
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: "[a](https://a.com)"))
                .markdownContextMenu(for: .link) { _ in
                    MarkdownMenuToggle("Toggle", isOn: Binding { isOn } set: { isOn = $0 })
                },
        )
        let view = try #require(host.textView)
        for state in [true, false] {
            #if canImport(UIKit)
            (view.contextMenu(for: view.textItems(at: 0))?.menu.children.first as? UIAction)?.performWithSender(nil, target: nil)
            #else
            try #require(view.contextMenu(for: view.textItems(at: 0))).performActionForItem(at: 0)
            #endif
            #expect(isOn == state)
            #expect(try outline(of: view) == [state ? "Toggle ✓" : "Toggle"])
        }
    }
}
#endif
