#if !os(watchOS)
import CoreText
import MarkdownRendererCore
import SwiftUI
import Testing
@testable @_spi(Diagnostics) import MarkdownRenderer

@MainActor
struct EnvironmentTests {
    private struct SilentRenderer: MarkdownMathRenderer {
        func render(
            _: String,
            configuration _: MarkdownMathConfiguration,
        ) async throws(MarkdownMathError) -> MarkdownMathImage {
            throw .invalidFormula(reason: "This renderer knows no formulas.")
        }
    }

    /// Returns the style a ``MarkdownView`` gets from the modifiers around it.
    private func style(_ modify: (MarkdownView) -> some View) throws -> RenderStyle {
        try #require(HostedView(modify(MarkdownView("Hello"))).textView).controller.style
    }

    private func name(of font: ResolvedFont) -> String {
        CTFontCopyPostScriptName(font.ctFont) as String
    }

    @Test("Without any modifier, the standard style is used")
    func withoutAnyModifierTheStandardStyleIsUsed() throws {
        #expect(RenderStyle(EnvironmentValues()) == RenderStyle())
        #expect(try style { $0 } == RenderStyle(font: .body))
    }

    @Test("Font modifiers of SwiftUI change the font")
    func fontModifiersOfSwiftUIChangeTheFont() throws {
        let standard = try style { $0 }.bodyFont
        #expect(try style { $0.font(.system(size: 31)) }.bodyFont.pointSize == 31)
        #expect(try name(of: style { $0.font(.custom("Georgia", size: 20)) }.bodyFont) == "Georgia")
        #expect(try name(of: style { $0.font(.custom("Georgia", size: 20)).bold() }.bodyFont) == "Georgia-Bold")
        #expect(try name(of: style { $0.font(.custom("Georgia", size: 20)).italic() }.bodyFont) == "Georgia-Italic")
        for changed in try [
            style { $0.bold() }, style { $0.italic() }, style { $0.fontWeight(.light) }, style { $0.fontDesign(.serif) },
            style { $0.monospaced() }, style { $0.fontWidth(.condensed) },
        ] {
            #expect(changed.bodyFont != standard && changed.bodyFont.pointSize == standard.pointSize)
        }
    }

    @Test("Code stays monospaced and headings keep the design of the theme", arguments: [Font.Design.default, .serif, .rounded])
    func codeStaysMonospaced(design: Font.Design) throws {
        var theme = MarkdownTheme()
        theme.headings.design = .monospaced
        let resolved = try ResolvedStyle(
            style { $0.fontDesign(design).bold().markdownTheme(theme) },
            id: ResolvedStyle.ID(text: 0, table: 0),
        )
        for traits in [TextTraits(role: .codeBlock), TextTraits(isCode: true), TextTraits(role: .heading(1))] {
            let symbolicTraits = CTFontGetSymbolicTraits(resolved.font(for: traits).font.ctFont)
            #expect(symbolicTraits.contains(.traitMonoSpace) && symbolicTraits.contains(.traitBold), "\(traits)")
        }
    }

    #if !os(macOS)
    @Test("The text size of the environment changes the font")
    func theTextSizeOfTheEnvironmentChangesTheFont() throws {
        let small = try style { $0.dynamicTypeSize(.small) }.bodyFont.pointSize
        let large = try style { $0.dynamicTypeSize(.accessibility3) }.bodyFont.pointSize
        #expect(small < large)
        #expect(try style { $0.dynamicTypeSize(...DynamicTypeSize.small).dynamicTypeSize(.accessibility3) }.bodyFont
            .pointSize == small)
    }
    #endif

    @Test("Paragraph modifiers and the writing direction reach the layout")
    func paragraphModifiersReachTheLayout() throws {
        let style = try style {
            $0.lineSpacing(7).multilineTextAlignment(.trailing).environment(\.layoutDirection, .rightToLeft)
        }
        #expect(style.lineSpacing == 7 && style.alignment == .trailing && style.layoutDirection == .rightToLeft)
    }

    @Test("The modifiers of the library work for everything within a view")
    func theModifiersWorkForEverythingWithinAView() {
        var theme = MarkdownTheme()
        theme.text.color = .red
        let host = HostedView(
            VStack {
                MarkdownView("One")
                MarkdownView("Two").markdownTableStyle(.plain)
            }
            .markdownTheme(theme)
            .markdownTableStyle(.grid)
            .markdownTableLayout(.wraps)
            .markdownTextSelection(.disabled)
            .markdownStreamingAnimation(.fade(duration: 3)),
        )
        let views = host.textViews
        #expect(views.count == 2)
        #expect(views.map { $0.theme.text.color } == [.red, .red])
        #expect(views.map(\.tableLayout) == [.wraps, .wraps])
        #expect(views.map(\.isSelectable) == [false, false])
        #expect(views.map(\.streamingAnimation.duration) == [3, 3])
        #expect(views[0].tableStyle is GridMarkdownTableStyle && views[1].tableStyle is PlainMarkdownTableStyle)
    }

    @Test("Images come from the loader of the environment, which an update does not start again", .timeLimit(.minutes(1)))
    func imagesComeFromTheLoaderOfTheEnvironment() async throws {
        let loader = StubImageLoader(size: CGSize(width: 100, height: 300))
        func content(_ loader: StubImageLoader?, text: String = "Text") -> some View {
            MarkdownView("![A cat](cat.png)\n\n\(text)").markdownImageLoader(loader)
        }
        let host = HostedView(content(loader))
        while try #require(host.textView).frame.height < 300 {
            try await Task.sleep(for: .milliseconds(2))
            host.layOut()
        }
        host.content = content(loader, text: "Other text")
        try await Task.sleep(for: .milliseconds(20))
        #expect(loader.requests == ["cat.png"])
        host.content = content(nil)
        #expect(try #require(host.textView).frame.height < 100)
    }

    @Test("Changing a modifier keeps the platform view and its layout")
    func changingAModifierKeepsThePlatformView() throws {
        struct Settings {
            var theme = MarkdownTheme()
            var font = Font.body
            var animation = FadeMarkdownStreamingAnimation()
            var isSelectable = true
        }
        func content(_ settings: Settings) -> some View {
            MarkdownView("Hello")
                .markdownTheme(settings.theme)
                .markdownStreamingAnimation(settings.animation)
                .markdownTextSelection(settings.isSelectable ? .enabled : .disabled)
                .font(settings.font)
        }
        var settings = Settings()
        let host = HostedView(content(settings))
        let view = try #require(host.textView)
        var changes = 0
        view.controller.didFinishLayoutChange = { changes += 1 }

        settings.animation = .fade(duration: 2)
        settings.isSelectable = false
        host.content = content(settings)
        #expect(host.textView === view && !view.isSelectable && view.streamingAnimation.duration == 2 && changes == 0)

        settings.theme.text.color = .green
        settings.font = .system(size: 40)
        host.content = content(settings)
        #expect(host.textView === view && view.theme.text.color == .green && view.controller.style.bodyFont.pointSize == 40)
        #expect(changes > 0 && view.bounds.height > 30)
    }

    @Test("Changing to a style or an animation of another type keeps the platform view as well")
    func changingToAStyleOfAnotherTypeKeepsThePlatformView() throws {
        func content(_ style: any MarkdownTableStyle, _ animation: any MarkdownStreamingAnimation) -> some View {
            MarkdownView("Hello").markdownTableStyle(style).markdownStreamingAnimation(animation)
        }
        let host = HostedView(content(.grid, .fade))
        let view = try #require(host.textView)
        #expect(view.tableStyle is GridMarkdownTableStyle && view.streamingAnimation is FadeMarkdownStreamingAnimation)
        host.content = content(.plain, .rise)
        #expect(host.textView === view)
        #expect(view.tableStyle is PlainMarkdownTableStyle && view.streamingAnimation is RiseMarkdownStreamingAnimation)
    }

    @Test("The parsing options change what is recognized")
    func theParsingOptionsChangeWhatIsRecognized() throws {
        let host = HostedView(MarkdownView("Costs $1 or $2").markdownParsingOptions(MarkdownParsingOptions(parsesMath: false)))
        #expect(try #require(host.textView).document.text == "Costs $1 or $2")
    }

    @Test("Renderers can be replaced and turned off")
    func renderersCanBeReplacedAndTurnedOff() {
        var environment = EnvironmentValues()
        guard case .standard = environment.markdownMathRenderer else { return #expect(Bool(false), "Not the standard one") }
        environment.markdownMathRenderer = MarkdownExtension(SilentRenderer())
        guard case .custom = environment.markdownMathRenderer else { return #expect(Bool(false), "Not the custom one") }
        environment.markdownMathRenderer = MarkdownExtension(nil)
        guard case .none = environment.markdownMathRenderer else { return #expect(Bool(false), "Not turned off") }
    }

    @Test("There are no images until the app chooses a loader, which can be replaced further inside")
    func thereAreNoImagesUntilTheAppChoosesALoader() throws {
        func loader(of view: some View) throws -> (any MarkdownImageLoader)? {
            try #require(HostedView(view).textView).imageLoader
        }
        let view = MarkdownView("![A cat](https://example.com/cat.png)")
        #expect(try loader(of: view) == nil)
        #expect(MarkdownTextView().imageLoader == nil)
        let remote = try loader(of: view.markdownImageLoader(.remote)) as? MarkdownRemoteImageLoader
        #expect(remote?.allowedSchemes == ["https", "data"])
        let embedded = try loader(of: view.markdownImageLoader(.embedded)) as? MarkdownRemoteImageLoader
        #expect(embedded?.allowedSchemes == ["data"])
        #expect(try loader(of: view.markdownImageLoader(nil).markdownImageLoader(.remote)) == nil)
    }

    // MARK: Links
    /// Clicks on a link, and returns the addresses that arrive at the `openURL` action of the app.
    private func openedURLs(_ address: String, _ modify: (MarkdownView) -> some View) throws -> [String] {
        var opened: [String] = []
        let host = HostedView(modify(MarkdownView("[Link](\(address))")).environment(\.openURL, OpenURLAction { url in
            opened.append(url.absoluteString)
            return .handled
        }))
        let view = try #require(host.textView)
        let url = try #require(URL(string: address))
        // The view must not open the link in addition to the action.
        #expect(try !#require(view.delegate).markdownTextView(view, shouldOpen: url))
        return opened
    }

    @Test("Links do nothing until the app allows them, wherever they lead", arguments: [
        "https://example.com", "file:///Applications/Calculator.app", "smb://example.com/share", "app:page",
    ])
    func linksDoNothingUntilTheAppAllowsThem(address: String) throws {
        #expect(try openedURLs(address) { $0 }.isEmpty)
        #expect(try openedURLs(address) { $0.markdownAllowsOpeningLinks() } == [address])
        #expect(try openedURLs(address) { $0.markdownAllowsOpeningLinks { $0.scheme == "app" } } ==
            (address == "app:page" ? [address] : []))
        #expect(try openedURLs(address) { $0.markdownAllowsOpeningLinks { _ in false }.markdownAllowsOpeningLinks() }.isEmpty)
        #expect(try openedURLs(address) { $0.markdownAllowsOpeningLinks().disabled(true) }.isEmpty)
    }

    @Test("The latest closure decides about a link, and a new one does not update the view")
    func theLatestClosureDecidesAboutALink() throws {
        func content(allowsLinks: Bool) -> some View {
            MarkdownView("[Link](https://example.com)").markdownAllowsOpeningLinks { _ in allowsLinks }
        }
        var opened = 0
        let action = OpenURLAction { _ in
            opened += 1
            return .handled
        }
        let host = HostedView(content(allowsLinks: false).environment(\.openURL, action))
        let view = try #require(host.textView)
        let url = try #require(URL(string: "https://example.com"))
        _ = view.delegate?.markdownTextView(view, shouldOpen: url)
        #expect(opened == 0)
        host.content = content(allowsLinks: true).environment(\.openURL, action)
        _ = view.delegate?.markdownTextView(view, shouldOpen: url)
        #expect(opened == 1)
    }

    @Test("The view knows whether links can open without asking about one")
    func theViewKnowsWhetherLinksCanOpen() throws {
        func canOpenLinks(_ view: some View) throws -> Bool { try #require(HostedView(view).textView).canOpenLinks }
        let view = MarkdownView("[Link](https://example.com)")
        #expect(try !canOpenLinks(view))
        #expect(try !canOpenLinks(view.markdownAllowsOpeningLinks().disabled(true)))
        #expect(try canOpenLinks(view.markdownAllowsOpeningLinks { _ in
            Issue.record("An app can show an alert here, so nobody must ask before a click.")
            return false
        }))
    }

    @Test("Formulas are drawn by default if the package can do it, and can be turned off")
    func formulasAreDrawnByDefault() throws {
        let host = HostedView(MarkdownView("$x$"))
        #expect(try (#require(host.textView).mathRenderer == nil) == (StandardMathRenderer.shared == nil))
        let source = HostedView(MarkdownView("$x$").markdownMathRenderer(nil))
        #expect(try #require(source.textView).mathRenderer == nil)
    }

    @Test("A redacted view keeps its size, but hides the text")
    func aRedactedViewKeepsItsSize() {
        let host = HostedView(MarkdownView("Hello **world**"))
        let redacted = HostedView(MarkdownView("Hello **world**").redacted(reason: .placeholder))
        let size = CGSize(width: 300, height: 300)
        #expect(redacted.size(fitting: size) == host.size(fitting: size))
        #expect(redacted.size(fitting: size).width > 20)
        // The text cannot be selected, tapped or read by VoiceOver either.
        #expect(host.textView != nil && redacted.textView == nil)
    }

    @Test("Tells the observer when there is something to see")
    func tellsTheObserverWhenThereIsSomethingToSee() {
        final class Observer: MarkdownContentObserver {
            // MARK: - Public Properties
            var wasCalled = false

            // MARK: - Methods
            func markdownViewDidShowContent() { wasCalled = true }
        }
        let observer = Observer()
        let empty = HostedView(MarkdownView("").markdownContentObserver(observer))
        #expect(!observer.wasCalled)
        withExtendedLifetime(empty) {}
        let host = HostedView(MarkdownView("Hello").markdownContentObserver(observer))
        #expect(observer.wasCalled)
        withExtendedLifetime(host) {}
    }
}
#endif
