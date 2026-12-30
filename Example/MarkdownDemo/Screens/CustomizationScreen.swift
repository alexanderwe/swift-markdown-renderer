import MarkdownRenderer
import SwiftUI

/// Changes how a document looks, how its text appears, and what people can do with links and selected text.
struct CustomizationScreen: View {
    // MARK: - Environment Properties
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    // MARK: - State Properties
    #if os(iOS)
    /// Depends on the size of the screen.
    @State private var showsOptions = false
    #elseif os(macOS)
    @State private var showsOptions = true
    #endif

    @State private var theme = DemoTheme.standard
    @State private var fontDesign = DemoFontDesign.standard
    @State private var animation = DemoStreamingAnimation.fade
    @State private var reply: StreamingReply?
    @State private var tableStyle = DemoTableStyle.automatic
    @State private var tableLayout = MarkdownTableLayout.scrolls
    @State private var codeBlockStyle = LaunchArguments.value(of: "-codeBlockStyle")
        .flatMap(DemoCodeBlockStyle.init) ?? .automatic
    @State private var syntaxColors = LaunchArguments.value(of: "-syntaxColors").flatMap(DemoSyntaxColors.init) ?? .standard
    @State private var keywordColor = Color.indigo
    @State private var stringColor = Color.brown
    @State private var commentColor = Color.green
    @State private var highlightStyle = LaunchArguments.value(of: "-highlights").flatMap(DemoHighlightStyle.init) ?? .off
    @State private var highlightColor = HighlightColor.green
    @State private var highlightTextColor = HighlightTextColor.purple
    @State private var highlightShape = HighlightShape.capsule
    @State private var showsCharts = true
    @State private var showsDetails = true
    @State private var isSelectable = true
    @State private var selectionMenu = DemoSelectionMenu.submenu
    @State private var systemCommands = DemoSystemCommands.all
    @State private var quote: String?
    @State private var linkHandling = LinkHandling.askFirst
    @State private var imageSource = LaunchArguments.value(of: "-images").flatMap(DemoImageSource.init) ?? .generated
    @State private var openedLink: URL?
    @State private var isAskingForLink = false

    // MARK: - Private Properties
    private static let source = """
    ## Customization

    Text with **strong** words, `inline code` and [a link](https://example.com/link).

    | Product | Price | In stock |
    |:--------|------:|:--------:|
    | Pencil | 1 € | ✓ |
    | Notebook | 4 € | ✓ |
    | Desk lamp | 39 € | – |

    Sold desk lamps:

    ```chart
    Mon: 3
    Tue: 5
    Wed: 2
    Thu: 6
    Fri: 4
    ```

    <details>
    <summary>Where do these numbers come from?</summary>
    The shop counts the lamps every evening.
    </details>

    > A quote with a second line that shows the indentation.

    ```swift
    // Headings are larger, and keywords have another color.
    var theme = MarkdownTheme.default
    theme.headings.scales = [2, 1.6, 1.3]
    theme.codeBlock.syntaxColors.keyword = .indigo
    MarkdownView("# Hello").markdownTheme(theme)
    ```

    ![A generated picture](https://example.com/picture.png)
    """

    private static let document = MarkdownDocument(parsing: source)

    #if os(tvOS)
    private static let optionsWidth: CGFloat = 700
    #elseif !os(iOS) && !os(macOS)
    private static let optionsWidth: CGFloat = 380
    #endif

    #if os(iOS) || os(macOS)
    /// Where there is no room for a column, the inspector is a sheet over the lower half of the text.
    private var isSheetOpen: Bool {
        showsOptions && horizontalSizeClass == .compact
    }
    #endif

    private var themeWithSyntaxColors: MarkdownTheme {
        var theme = theme.value
        if syntaxColors == .custom {
            theme.codeBlock.syntaxColors.keyword = keywordColor
            theme.codeBlock.syntaxColors.string = stringColor
            theme.codeBlock.syntaxColors.comment = commentColor
        }
        return theme
    }

    private var highlightAppearance: MarkdownHighlightAppearance? {
        switch highlightStyle {
        case .off:
            return nil
        case .automatic:
            return .automatic
        case .prominent:
            return .prominent
        case .custom:
            var appearance = highlightShape.appearance(highlightColor, isCurrent: false)
            appearance.textColor = highlightTextColor.value
            if highlightShape == .underline {
                // A thin line needs the full color to be visible.
                appearance.background = highlightColor.value
            }
            return appearance
        }
    }

    // MARK: - Subviews
    var body: some View {
        previewWithOptions
            .navigationTitle("Customization")
            #if !os(macOS) && !os(tvOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .task(id: reply.map(ObjectIdentifier.init)) {
                await reply?.stream { 60 }
            }
    }

    #if os(iOS) || os(macOS)
    private var previewWithOptions: some View {
        ScrollView {
            preview.padding().readableWidth()
            if isSheetOpen {
                // Without this space, the end of the text would stay behind the sheet.
                Color.clear.containerRelativeFrame(.vertical) { height, _ in height * 0.6 }
            }
        }
        .linkDialog(for: openedLink, isPresented: $isAskingForLink, isActive: !isSheetOpen)
        .inspector(isPresented: $showsOptions) {
            options
                // The first heading would be too close to the top edge of the sheet.
                .contentMargins(.top, isSheetOpen ? 28 : nil, for: .scrollContent)
                // From the text behind it, the dialog would close the sheet.
                .linkDialog(for: openedLink, isPresented: $isAskingForLink, isActive: isSheetOpen)
                .inspectorColumnWidth(min: 280, ideal: 320, max: 480)
                .presentationDetents([.medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                .presentationContentInteraction(.scrolls)
                // Otherwise it fills the whole screen of an iPhone in landscape, without a visible way to close it.
                .presentationCompactAdaptation(horizontal: .sheet, vertical: .sheet)
        }
        #if os(iOS)
        .onAppear {
            if horizontalSizeClass == .compact { showsOptions = true }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width >= 760 } action: { hasRoom in
            // Without enough room, the column would cover the text. One example is an upright iPad with the list of screens.
            if horizontalSizeClass == .regular { showsOptions = hasRoom }
        }
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Options", systemImage: "slider.horizontal.3") { showsOptions.toggle() }
            }
        }
    }
    #else
    /// There is no inspector on visionOS and tvOS.
    private var previewWithOptions: some View {
        HStack(spacing: 0) {
            ScrollView { preview.padding().readableWidth() }
            Divider()
            options.frame(maxWidth: Self.optionsWidth)
        }
        .linkDialog(for: openedLink, isPresented: $isAskingForLink)
    }
    #endif

    private var preview: some View {
        previewWithDetails
            .markdownTheme(themeWithSyntaxColors)
            .markdownSyntaxHighlighter(syntaxColors == .off ? nil : TreeSitterHighlighter())
            .markdownTableStyle(tableStyle.value)
            .markdownTableLayout(tableLayout)
            .markdownCodeBlockStyle(codeBlockStyle.value)
            .markdownStreamingAnimation(animation.value)
            .markdownTextSelection(isSelectable ? .enabled : .disabled)
            .markdownEditMenu(menu: menuItems)
            .markdownEditMenu(removing: systemCommands.removed)
            .fontDesign(fontDesign.value)
            .environment(\.openURL, OpenURLAction(handler: open))
    }

    @ViewBuilder private var previewWithDetails: some View {
        if showsDetails {
            previewWithCharts.markdownBlockView(for: .html(element: "details")) { DetailsBlock($0) }
        } else {
            previewWithCharts
        }
    }

    @ViewBuilder private var previewWithCharts: some View {
        if showsCharts {
            previewWithImages.markdownBlockView(for: .codeBlock(language: "chart")) { ChartBlock($0) }
        } else {
            previewWithImages
        }
    }

    @ViewBuilder private var previewWithImages: some View {
        if imageSource == .standard {
            text
        } else {
            // Without a loader, images are not loaded at all.
            text.markdownImageLoader(imageSource.loader)
        }
    }

    private var text: some View {
        HighlightedText(document: Self.document, stream: reply?.text, appearance: highlightAppearance)
    }

    private var options: some View {
        Form {
            Section {
                OptionPicker(selection: $theme, title: "Theme")
                OptionPicker(selection: $fontDesign, title: "Font design")
            } header: {
                Text("Text")
            } footer: {
                Text("The font design is a standard modifier of SwiftUI.")
            }
            Section("Streaming") {
                OptionPicker(selection: $animation, title: "New text")
                Button("Receive the Text Again") { reply = StreamingReply(answer: Self.source) }
            }
            Section("Tables") {
                OptionPicker(selection: $tableStyle, title: "Style")
                Picker("Wide tables", selection: $tableLayout) {
                    Text("Scroll").tag(MarkdownTableLayout.scrolls)
                    Text("Overflow").tag(MarkdownTableLayout.overflows)
                    Text("Wrap").tag(MarkdownTableLayout.wraps)
                }
            }
            Section {
                OptionPicker(selection: $codeBlockStyle, title: "Style")
                OptionPicker(selection: $syntaxColors, title: "Colors")
                #if !os(tvOS)
                if syntaxColors == .custom {
                    ColorPicker("Keywords", selection: $keywordColor, supportsOpacity: false)
                    ColorPicker("Strings", selection: $stringColor, supportsOpacity: false)
                    ColorPicker("Comments", selection: $commentColor, supportsOpacity: false)
                }
                #endif
            } header: {
                Text("Code Blocks")
            } footer: {
                Text("The custom style brings its own colors, because the theme's would be hard to read on its background.")
            }
            Section {
                Toggle("Charts", isOn: $showsCharts)
                Toggle("Details", isOn: $showsDetails)
            } header: {
                Text("Blocks")
            } footer: {
                Text("This app brings its own views for code in the language “chart” and for the HTML element “details”.")
            }
            Section {
                OptionPicker(selection: $highlightStyle, title: "Highlighted words")
                if highlightStyle == .custom {
                    OptionPicker(selection: $highlightColor, title: "Color")
                    OptionPicker(selection: $highlightTextColor, title: "Text color")
                    OptionPicker(selection: $highlightShape, title: "Shape")
                }
            } header: {
                Text("Highlights")
            } footer: {
                Text("Any range of the text can be highlighted. This app chooses a few words.")
            }
            #if !os(tvOS)
            Section {
                Toggle("Text can be selected", isOn: $isSelectable)
                if isSelectable {
                    OptionPicker(selection: $systemCommands, title: "System commands")
                    OptionPicker(selection: $selectionMenu, title: "Commands in the menu")
                    LabeledContent("Last quote", value: quote ?? "None")
                }
            } header: {
                Text("Selection")
            } footer: {
                Text("Select some text to see this app's commands next to the system's.")
            }
            #endif
            Section("Links") {
                OptionPicker(selection: $linkHandling, title: "Open links")
                LabeledContent("Last link", value: openedLink?.absoluteString ?? "None")
            }
            Section {
                OptionPicker(selection: $imageSource, title: "Loader")
                if let loader = imageSource.loader {
                    LoadedImageRow(loader: loader)
                        .id(imageSource)
                }
            } header: {
                Text("Images")
            } footer: {
                Text("The standard loader finds no picture at the address in the text, so it shows the description.")
            }
        }
        #if os(macOS)
        .formStyle(.grouped)
        #endif
    }

    // MARK: - Methods
    /// The commands of this app in the menu for selected text.
    @MarkdownMenuBuilder
    private func menuItems(for selection: MarkdownTextSelection) -> MarkdownMenuContent {
        if selectionMenu != .system {
            MarkdownMenuButton("Quote", systemImage: "text.quote") { quote = selection.plainText }
        }
        if selectionMenu == .submenu {
            MarkdownMenu("Quote As", systemImage: "textformat") {
                MarkdownMenuButton("Markdown") { quote = selection.markdown }
                MarkdownMenuButton("Uppercase") { quote = selection.plainText.localizedUppercase }
            }
            MarkdownMenuButton("Clear Quote", systemImage: "trash", role: .destructive) { quote = nil }
                .disabled(quote == nil)
        }
    }

    private func open(_ url: URL) -> OpenURLAction.Result {
        openedLink = url
        switch linkHandling {
        case .system:
            return .systemAction
        case .askFirst:
            isAskingForLink = true
            return .handled
        case .ignore:
            return .discarded
        }
    }
}

extension View {
    fileprivate func linkDialog(for url: URL?, isPresented: Binding<Bool>, isActive: Bool = true) -> some View {
        modifier(LinkDialog(isPresented: isPresented, url: url, isActive: isActive))
    }
}

/// Asks before it opens a link.
private struct LinkDialog: ViewModifier {
    // MARK: - Environment Properties
    /// The system's action, because it comes from outside of the preview.
    @Environment(\.openURL) private var openURL

    // MARK: - State Properties
    @Binding var isPresented: Bool

    // MARK: - Public Properties
    let url: URL?
    let isActive: Bool

    // MARK: - Subviews
    func body(content: Content) -> some View {
        let isPresented = Binding { isPresented && isActive } set: { isPresented = $0 }
        content.confirmationDialog("Open this link?", isPresented: isPresented, presenting: url) { url in
            Button("Open") { openURL(url) }
        } message: { url in
            Text(url.absoluteString)
        }
    }
}

/// Highlights some words, even while the text arrives. Only this view is updated when it grows.
private struct HighlightedText: View {
    // MARK: - Public Properties
    let document: MarkdownDocument
    let stream: MarkdownStream?
    let appearance: MarkdownHighlightAppearance?

    // MARK: - Private Properties
    private static let words = ["strong", "inline code", "a link", "desk lamp", "second line", "style"]

    private var highlights: [MarkdownHighlight] {
        guard let appearance else { return [] }
        let text = (stream?.document ?? document).text
        return Self.words.flatMap { text.ranges(of: $0) }.map { MarkdownHighlight($0, appearance: appearance) }
    }

    // MARK: - Subviews
    var body: some View {
        text.markdownHighlights(highlights)
    }

    private var text: MarkdownView {
        if let stream { MarkdownView(stream) } else { MarkdownView(document) }
    }
}

/// Lets people choose one of the cases of an enumeration.
private struct OptionPicker<Option>: View
    where Option: CaseIterable & Hashable & RawRepresentable<String>, Option.AllCases: RandomAccessCollection
{
    // MARK: - State Properties
    @Binding var selection: Option

    // MARK: - Public Properties
    let title: String

    // MARK: - Subviews
    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(Option.allCases, id: \.self) { Text($0.rawValue) }
        }
    }
}

/// Calls the image loader without the renderer and shows what it returns.
private struct LoadedImageRow: View {
    // MARK: - State Properties
    @State private var result: Result<MarkdownLoadedImage, any Error>?

    // MARK: - Public Properties
    let loader: any MarkdownImageLoader

    // MARK: - Subviews
    var body: some View {
        LabeledContent("Result of the loader") {
            switch result {
            case let .success(image):
                Image(decorative: image.cgImage, scale: image.scale)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 88, height: 44)
                    .clipShape(.rect(cornerRadius: 6))
            case let .failure(error):
                Text("The loader failed: \(String(describing: error))")
            case nil:
                ProgressView()
            }
        }
        .task {
            guard let url = URL(string: "https://example.com/picture.png") else { return }
            do {
                result = try await .success(loader.image(for: url))
            } catch {
                result = .failure(error)
            }
        }
    }
}

#Preview {
    NavigationStack { CustomizationScreen() }
}
