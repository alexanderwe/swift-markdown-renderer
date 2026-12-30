import Foundation
public import MarkdownRendererCore
public import Observation

/// Markdown that is received piece by piece, such as the answer of a language model.
///
/// Append every piece as it arrives. Only the new text is parsed, away from the main thread:
///
/// ```swift
/// @State private var stream = MarkdownStream()
///
/// var body: some View {
///     MarkdownView(stream)
///         .markdownStreamingAnimation(.fade)
///         .task {
///             for await token in model.answer(to: question) {
///                 stream.append(token)
///             }
///             stream.finish()
///         }
/// }
/// ```
///
/// Pieces can be of any length and end in the middle of a word or of the markup. Markup that is still open, such as `**bold`, is
/// shown as if it were closed. Pieces that arrive in quick succession are combined, so that the text changes at most once per
/// frame.
///
/// A ``MarkdownTextView`` can follow a stream as well:
///
/// ```swift
/// for await document in Observations({ stream.document }) {
///     textView.setDocument(document, animated: true)
/// }
/// ```
@MainActor
@Observable
public final class MarkdownStream {
    // MARK: - Public Properties
    /// What was received so far. New text appears here a moment after it was appended.
    public private(set) var document: MarkdownDocument

    /// Whether ``document`` is complete, which is the case a moment after ``finish()`` was called.
    public private(set) var isFinished = false

    // MARK: - Private Properties
    #if os(watchOS)
    /// The shortest time between two changes of the document. More of them would not be visible.
    private static let updateInterval = Duration.milliseconds(16)
    #else
    /// The shortest time in seconds between two changes of the document.
    ///
    /// With 60 frames per second, every frame can show new text. With 120, it is every second one, because more changes would
    /// not be visible.
    private static let updateInterval = 0.012

    /// The time of the frame in which the document changed last.
    @ObservationIgnored private var lastUpdate = -TimeInterval.infinity
    #endif

    @ObservationIgnored private var parser: MarkdownIncrementalParser
    /// The text that is not parsed yet.
    @ObservationIgnored private var pending = ""
    @ObservationIgnored private var isEnding = false
    @ObservationIgnored private var task: Task<Void, Never>?

    // MARK: - Initializers
    /// Creates a stream.
    ///
    /// - Parameters:
    ///   - source: The beginning of the text, if there is one already. It appears at once and without an animation.
    ///   - options: The syntax extensions. The stream does not use those from the environment.
    public init(_ source: String = "", options: MarkdownParsingOptions = MarkdownParsingOptions()) {
        parser = MarkdownIncrementalParser(options: options)
        parser.append(source)
        document = parser.provisionalDocument
    }

    // MARK: - Methods
    /// Adds text to the end of the document. Has no effect after ``finish()`` was called.
    public func append(_ text: String) {
        guard !isEnding, !text.isEmpty else { return }
        pending += text
        update()
    }

    /// Marks the end of the text, so that markup without an end is shown as normal text.
    ///
    /// Call it even if the text breaks off early, for example after an error.
    public func finish() {
        guard !isEnding else { return }
        isEnding = true
        update()
    }

    private func update() {
        guard task == nil else { return }
        task = Task {
            while !isFinished, isEnding || !pending.isEmpty {
                let (text, isLast) = (pending, isEnding)
                pending = ""
                // What arrives in the meantime becomes a part of the next update.
                let result = await Self.parse(text, isLast: isLast, continuing: parser)
                #if !os(watchOS)
                lastUpdate = await FrameClock.shared.nextFrame(from: lastUpdate + Self.updateInterval)
                #endif
                (parser, document) = result
                isFinished = isLast
                #if os(watchOS)
                try? await Task.sleep(for: Self.updateInterval)
                #endif
            }
            task = nil
        }
    }

    @concurrent
    private static func parse(
        _ text: String,
        isLast: Bool,
        continuing parser: MarkdownIncrementalParser,
    ) async -> (MarkdownIncrementalParser, MarkdownDocument) {
        var parser = parser
        parser.append(text)
        guard isLast else { return (parser, parser.provisionalDocument) }
        parser.finish()
        return (parser, parser.document)
    }

    /// Waits until everything that was appended is part of the document, for tests.
    func waitForUpdates() async {
        await task?.value
    }
}
