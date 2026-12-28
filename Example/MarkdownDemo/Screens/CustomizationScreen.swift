import MarkdownRenderer
import SwiftUI

/// Changes how a document looks, how its text appears, and what people can do with links and selected text.
struct CustomizationScreen: View {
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

    > A quote with a second line that shows the indentation.

    ```swift
    let style = MarkdownTheme.default
    ```

    ![A generated picture](https://example.com/picture.png)
    """

    private static let document = MarkdownDocument(parsing: source)

    #if os(tvOS)
    private static let optionsWidth: CGFloat = 700
    #else
    private static let optionsWidth: CGFloat = 380
    #endif

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.openURL) private var openURL

    @State private var theme = DemoTheme.standard
    @State private var fontDesign = DemoFontDesign.standard
    @State private var animation = DemoStreamingAnimation.fade
    @State private var reply: StreamingReply?
    @State private var tableStyle = DemoTableStyle.automatic
    @State private var tableLayout = MarkdownTableLayout.scrolls
    @State private var codeBlockStyle = LaunchArguments.value(of: "-codeBlockStyle")
        .flatMap(DemoCodeBlockStyle.init) ?? .automatic
    @State private var highlightStyle = LaunchArguments.value(of: "-highlights").flatMap(DemoHighlightStyle.init) ?? .off
    @State private var highlightColor = HighlightColor.green
    @State private var highlightTextColor = HighlightTextColor.purple
    @State private var highlightShape = HighlightShape.capsule
    @State private var showsCharts = true
    @State private var isSelectable = true
    @State private var selectionMenu = DemoSelectionMenu.submenu
    @State private var systemCommands = DemoSystemCommands.all
    @State private var quote: String?
    @State private var linkHandling = LinkHandling.askFirst
    @State private var imageSource = LaunchArguments.value(of: "-images").flatMap(DemoImageSource.init) ?? .generated
    @State private var openedLink: URL?
    @State private var isAskingForLink = false

    var body: some View {
        let layout = horizontalSizeClass == .compact ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ScrollView {
                preview
                    .padding()
                    .readableWidth()
            }
            Divider()
            options
                .frame(maxWidth: horizontalSizeClass == .compact ? .infinity : Self.optionsWidth)
        }
        .navigationTitle("Customization")
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task(id: reply.map(ObjectIdentifier.init)) {
            await reply?.stream { 60 }
        }
        .confirmationDialog("Open this link?", isPresented: $isAskingForLink, presenting: openedLink) { url in
            // The action from outside of the preview is the one of the system.
            Button("Open") { openURL(url) }
        } message: { url in
            Text(url.absoluteString)
        }
    }

    private var preview: some View {
        previewWithCharts
            .markdownTheme(theme.value)
            .markdownTableStyle(tableStyle.value)
            .markdownTableLayout(tableLayout)
            .markdownCodeBlockStyle(codeBlockStyle.value)
            .markdownStreamingAnimation(animation.value)
            .markdownTextSelection(isSelectable ? .enabled : .disabled)
            .markdownEditMenu(menu: menuItems)
            .markdownEditMenuRemoveCommands(systemCommands.removed)
            .fontDesign(fontDesign.value)
            .environment(\.openURL, OpenURLAction(handler: open))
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

    /// The commands of this app in the menu for selected text.
    @MarkdownMenuBuilder
    private func menuItems(for selection: MarkdownTextSelection) -> MarkdownMenuContent {
        if selectionMenu != .system {
            MarkdownMenuButton("Quote", systemImage: "text.quote") { quote = selection.text }
        }
        if selectionMenu == .submenu {
            MarkdownMenu("Quote As", systemImage: "textformat") {
                MarkdownMenuButton("Markdown") { quote = selection.markdown }
                MarkdownMenuButton("Uppercase") { quote = selection.text.localizedUppercase }
            }
            MarkdownMenuButton("Clear Quote", systemImage: "trash", role: .destructive) { quote = nil }
                .disabled(quote == nil)
        }
    }

    private var options: some View {
        Form {
            Section {
                OptionPicker(title: "Theme", selection: $theme)
                OptionPicker(title: "Font design", selection: $fontDesign)
            } header: {
                Text("Text")
            } footer: {
                Text("The font design is a standard modifier of SwiftUI.")
            }
            Section("Streaming") {
                OptionPicker(title: "New text", selection: $animation)
                Button("Receive the Text Again") { reply = StreamingReply(answer: Self.source) }
            }
            Section("Tables") {
                OptionPicker(title: "Style", selection: $tableStyle)
                Picker("Wide tables", selection: $tableLayout) {
                    Text("Scroll").tag(MarkdownTableLayout.scrolls)
                    Text("Overflow").tag(MarkdownTableLayout.overflows)
                    Text("Wrap").tag(MarkdownTableLayout.wraps)
                }
            }
            Section("Code Blocks") {
                OptionPicker(title: "Style", selection: $codeBlockStyle)
            }
            Section {
                Toggle("Charts", isOn: $showsCharts)
            } header: {
                Text("Blocks")
            } footer: {
                Text("Code in the language “chart” is shown by a view of this app.")
            }
            Section {
                OptionPicker(title: "Highlighted words", selection: $highlightStyle)
                if highlightStyle == .custom {
                    OptionPicker(title: "Color", selection: $highlightColor)
                    OptionPicker(title: "Text color", selection: $highlightTextColor)
                    OptionPicker(title: "Shape", selection: $highlightShape)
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
                    OptionPicker(title: "System commands", selection: $systemCommands)
                    OptionPicker(title: "Commands in the menu", selection: $selectionMenu)
                    LabeledContent("Last quote", value: quote ?? "None")
                }
            } header: {
                Text("Selection")
            } footer: {
                Text("Select a part of the text to see the commands of this app next to those of the system.")
            }
            #endif
            Section("Links") {
                OptionPicker(title: "Open links", selection: $linkHandling)
                LabeledContent("Last link", value: openedLink?.absoluteString ?? "None")
            }
            Section {
                OptionPicker(title: "Loader", selection: $imageSource)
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

/// Highlights some words, also while the text arrives. Only this view is updated when it grows.
private struct HighlightedText: View {
    private static let words = ["strong", "inline code", "a link", "desk lamp", "second line", "style"]

    let document: MarkdownDocument
    let stream: MarkdownStream?
    let appearance: MarkdownHighlightAppearance?

    var body: some View {
        text.markdownHighlights(highlights)
    }

    private var text: MarkdownView {
        if let stream { MarkdownView(stream) } else { MarkdownView(document) }
    }

    private var highlights: [MarkdownHighlight] {
        guard let appearance else { return [] }
        let text = (stream?.document ?? document).text
        return Self.words.flatMap { text.ranges(of: $0) }.map { MarkdownHighlight($0, appearance: appearance) }
    }
}

/// Lets people choose one of the cases of an enumeration.
private struct OptionPicker<Option>: View
    where Option: CaseIterable & Hashable & RawRepresentable<String>, Option.AllCases: RandomAccessCollection
{
    let title: String
    @Binding var selection: Option

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(Option.allCases, id: \.self) { Text($0.rawValue) }
        }
    }
}

/// Calls the image loader without the renderer and shows what it returns.
private struct LoadedImageRow: View {
    let loader: any MarkdownImageLoader

    @State private var result: Result<MarkdownLoadedImage, any Error>?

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
