import Dispatch
import Foundation

/// Highlights code in the background, and keeps the results for all views.
///
/// Code that scrolls back into view therefore has its colors when it is drawn for the first time.
@MainActor
final class SyntaxStore {
    struct Key: Sendable, Hashable {
        // MARK: - Public Properties
        let code: BlockCode
        let highlighter: any MarkdownSyntaxHighlighter

        // MARK: - Methods
        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.code == rhs.code && AnyHashable(lhs.highlighter) == AnyHashable(rhs.highlighter)
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(code)
            hasher.combine(AnyHashable(highlighter))
        }
    }

    struct Result: Sendable {
        let code: HighlightedCode
        /// What the highlighter needs for a later version of the same code. Not kept by the store.
        var state: (any Sendable)?
    }

    /// Code that waits for its colors, or is being highlighted.
    @MainActor
    final class Request {
        // MARK: - Public Properties
        /// Can be replaced by a later version of the code until the work begins.
        fileprivate(set) var key: Key
        fileprivate(set) var previous: Result?
        /// Whether somebody can see the code. The others have to wait.
        var isVisible: Bool

        // MARK: - Private Properties
        fileprivate let completion: (Result) -> Void
        fileprivate var task: Task<Void, Never>?

        // MARK: - Initializers
        fileprivate init(key: Key, previous: Result?, isVisible: Bool, completion: @escaping (Result) -> Void) {
            self.key = key
            self.previous = previous
            self.isVisible = isVisible
            self.completion = completion
        }

        // MARK: - Methods
        /// Highlights a later version instead, if the work has not begun yet.
        func update(_ key: Key, previous: Result?) {
            guard task == nil else { return }
            self.key = key
            self.previous = previous
        }
    }

    private struct Entry {
        let code: HighlightedCode
        let cost: Int
        var lastUse: Int
    }

    // MARK: - Public Properties
    static let shared = SyntaxStore()

    /// How many code blocks are highlighted at once. The other processor cores stay free for the app.
    static let maximumRunningCount = 2

    /// The approximate memory use in bytes.
    private(set) var cost = 0
    private(set) var runningCount = 0

    var count: Int { entries.count }
    var isEmpty: Bool { entries.isEmpty }

    // MARK: - Private Properties
    private let costLimit: Int
    private var entries: [Key: Entry] = [:]
    private var clock = 0
    private var waiting: [Request] = []
    private let memoryPressure: any DispatchSourceMemoryPressure

    // MARK: - Initializers
    /// - Parameter costLimit: The approximate number of bytes to keep. It is enough for about 50,000 lines.
    init(costLimit: Int = 16 << 20) {
        self.costLimit = costLimit
        self.memoryPressure = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .main)
        memoryPressure.setEventHandler { [weak self] in
            Task { @MainActor in self?.removeAll() }
        }
        memoryPressure.activate()
    }

    isolated deinit {
        memoryPressure.cancel()
    }

    // MARK: - Methods

    // MARK: Results
    func code(for key: Key) -> HighlightedCode? {
        guard let entry = entries[key] else { return nil }
        clock += 1
        entries[key]?.lastUse = clock
        return entry.code
    }

    func insert(_ code: HighlightedCode, for key: Key) {
        remove(key)
        clock += 1
        let entry = Entry(code: code, cost: code.cost, lastUse: clock)
        entries[key] = entry
        cost += entry.cost
        guard cost > costLimit else { return }
        // Making more room than necessary avoids sorting again for every new result.
        for (key, _) in entries.sorted(by: { $0.value.lastUse < $1.value.lastUse }) {
            guard cost > costLimit / 4 * 3 else { return }
            remove(key)
        }
    }

    func remove(_ key: Key) {
        guard let entry = entries.removeValue(forKey: key) else { return }
        cost -= entry.cost
    }

    func removeAll() {
        entries = [:]
        cost = 0
    }

    // MARK: Highlighting
    /// Highlights code as soon as there is time for it.
    ///
    /// - Parameters:
    ///   - previous: The result for an earlier version of the code.
    ///   - completion: Is not called after ``cancel(_:)``.
    func highlight(
        _ key: Key,
        previous: Result? = nil,
        isVisible: Bool = true,
        completion: @escaping (Result) -> Void,
    ) -> Request {
        let request = Request(key: key, previous: previous, isVisible: isVisible, completion: completion)
        waiting.append(request)
        startNext()
        return request
    }

    func cancel(_ request: Request) {
        // The place becomes free when the work has really ended.
        request.task?.cancel()
        waiting.removeAll { $0 === request }
    }

    private func startNext() {
        while runningCount < Self.maximumRunningCount, !waiting.isEmpty {
            let request = waiting.remove(at: waiting.firstIndex(where: \.isVisible) ?? 0)
            if let known = code(for: request.key) {
                // Another view has asked for the same code in the meantime.
                request.completion(Result(code: known))
                continue
            }
            runningCount += 1
            request.task = Task(priority: request.isVisible ? .userInitiated : .utility) { [weak self, key = request.key] in
                let result = await Self.result(for: key, previous: request.previous)
                guard let self else { return }
                runningCount -= 1
                if !Task.isCancelled {
                    insert(result.code, for: key)
                    request.completion(result)
                }
                startNext()
            }
        }
    }

    #if os(watchOS) || DEBUG
    /// Highlights code for a view of SwiftUI.
    ///
    /// - Returns: `nil` if the task was cancelled.
    func highlightedCode(for key: Key) async -> HighlightedCode? {
        if let known = code(for: key) { return known }
        let (results, continuation) = AsyncStream.makeStream(of: HighlightedCode.self)
        let request = highlight(key) { result in
            continuation.yield(result.code)
            continuation.finish()
        }
        defer { cancel(request) }
        for await result in results { return result }
        return nil
    }
    #endif

    /// Highlights code for which no view is waiting yet.
    func prepare(_ key: Key) async {
        guard entries[key] == nil else { return }
        let result = await Self.result(for: key, previous: nil)
        if !Task.isCancelled { insert(result.code, for: key) }
    }

    /// Calls the app on a background thread.
    @concurrent
    private static func result(for key: Key, previous: Result?) async -> Result {
        let code = key.code
        if let highlighter = key.highlighter as? any IncrementalSyntaxHighlighter {
            let progress = highlighter.highlight(code.text, language: code.language, previous: previous?.state)
            return Result(code: HighlightedCode(progress.tokens, of: code, previous: previous?.code), state: progress.state)
        }
        let tokens = await key.highlighter.tokens(in: code.text, language: code.language)
        return Result(code: HighlightedCode(tokens, of: code, previous: previous?.code))
    }
}
