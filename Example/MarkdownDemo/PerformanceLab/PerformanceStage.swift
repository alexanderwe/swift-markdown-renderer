@_spi(Diagnostics) import MarkdownRenderer
import SwiftUI

/// The content a scenario shows.
enum PerformanceStage {
    case empty
    case control(ScrollDriver)
    case document(MarkdownDocument)
    case streaming(StreamingReply)
    case messages([ChatMessage], ScrollDriver)
    case list(MarkdownDocument, ScrollDriver)
}

/// Shows the content of a scenario over the whole screen.
struct PerformanceStageView: View {
    // MARK: - Environment Properties
    @Environment(\.self) private var environment

    // MARK: - Public Properties
    let runner: PerformanceRunner

    // MARK: - Subviews
    var body: some View {
        Group {
            switch runner.stage {
            case .empty:
                Color.clear
            case let .control(driver):
                DrivenScrollView(driver: driver) { ControlRows() }
            case let .document(document):
                ScrollView { DocumentContent { MarkdownView(document) } }
            case let .streaming(reply):
                ScrollView { DocumentContent { MarkdownView(reply.text) } }
                    .defaultScrollAnchor(.bottom)
            case let .messages(messages, driver):
                DrivenScrollView(driver: driver) { MessageRows(messages: messages) }
            case let .list(document, driver):
                DrivenScrollView(driver: driver) { DocumentContent { MarkdownView(document) } }
            }
        }
        .markdownContentObserver(runner.probe)
        .markdownSyntaxHighlighter(LaunchOptions.highlightsCode ? TreeSitterHighlighter() : nil)
        .background {
            // Finds out how much space a document will have.
            DocumentContent {
                Color.clear.onGeometryChange(for: CGFloat.self, of: \.size.width) { width in
                    runner.prepare = { [environment] document in
                        await document.prepareLayout(width: width, in: environment)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A scroll view that is moved by the lab.
private struct DrivenScrollView<Content: View>: View {
    // MARK: - Public Properties
    let driver: ScrollDriver
    @ViewBuilder let content: Content

    // MARK: - Subviews
    var body: some View {
        ScrollView {
            content
                .background { PlatformScrollViewReader(driver: driver) }
        }
    }
}

private struct DocumentContent<Content: View>: View {
    // MARK: - Public Properties
    @ViewBuilder let content: Content

    // MARK: - Subviews
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
    }
}

private struct ControlRows: View {
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(0 ..< 10000) { _ in
                Text(verbatim: "Row").frame(height: 60)
            }
        }
        .padding(.horizontal)
    }
}

private struct MessageRows: View {
    // MARK: - Public Properties
    let messages: [ChatMessage]

    // MARK: - Subviews
    var body: some View {
        LazyVStack(spacing: 20) {
            ForEach(messages) { MessageRow($0) }
        }
        .padding()
    }
}
