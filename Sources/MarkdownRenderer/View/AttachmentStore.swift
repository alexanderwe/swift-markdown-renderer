#if !os(watchOS)
import CoreGraphics
import Foundation

/// Loads images and formulas, and keeps them for all views.
///
/// A message that scrolls back into view therefore has its final height at once. Sizes stay known when the pixels are
/// released, so loading those again never changes a layout.
@MainActor
final class AttachmentStore {
    /// What provides the pixels. Two providers that are equal share their results.
    enum Provider: Sendable, Hashable {
        case images(any MarkdownImageLoader)
        case formulas(any MarkdownMathRenderer, displayScale: CGFloat)

        static func == (lhs: Self, rhs: Self) -> Bool {
            switch (lhs, rhs) {
            case let (.images(lhs), .images(rhs)): AnyHashable(lhs) == AnyHashable(rhs)
            case let (.formulas(lhs, lhsScale), .formulas(rhs, rhsScale)):
                lhsScale == rhsScale && AnyHashable(lhs) == AnyHashable(rhs)
            default: false
            }
        }

        func hash(into hasher: inout Hasher) {
            switch self {
            case let .images(loader): hasher.combine(AnyHashable(loader))
            case let .formulas(renderer, displayScale):
                hasher.combine(AnyHashable(renderer))
                hasher.combine(displayScale)
            }
        }
    }

    struct Key: Sendable, Hashable {
        let source: UnitAttachment.Source
        let provider: Provider
    }

    enum Pixels: Sendable {
        case image(CGImage)
        /// Only the opacity of the pixels matters.
        case formula(CGImage)

        fileprivate var cost: Int {
            switch self {
            case let .image(image), let .formula(image): image.bytesPerRow * image.height
            }
        }
    }

    struct Attachment: Sendable {
        let metrics: AttachmentMetrics
        let pixels: Pixels
    }

    enum Failure: Error {
        /// The source will never lead to a result, such as a formula with a mistake.
        case invalid
        /// Another attempt can be successful.
        case unavailable
    }

    private struct Entry {
        let metrics: AttachmentMetrics
        var pixels: Pixels?
        var lastUse: Int
    }

    private struct Load {
        let task: Task<Void, Never>
        var observers: [ObjectIdentifier: (Failure?) -> Void]
    }

    // MARK: - Public Properties
    static let shared = AttachmentStore()

    /// The memory use of all pixels in bytes.
    private(set) var cost = 0

    // MARK: - Private Properties
    /// How many formulas are measured before the main thread learns their sizes.
    private static let measuredCount = 64

    private let costLimit: Int
    private let countLimit: Int
    private var entries: [Key: Entry] = [:]
    private var invalidKeys: Set<Key> = []
    /// What could not be loaded the last time.
    private var unavailableKeys: Set<Key> = []
    private var loads: [Key: Load] = [:]
    private var clock = 0
    private let memoryPressure: any DispatchSourceMemoryPressure

    // MARK: - Initializers
    /// - Parameters:
    ///   - costLimit: The number of bytes to keep. What is on screen does not need them, because layers have their own copy.
    ///   - countLimit: The number of sizes to keep.
    init(costLimit: Int = 48 << 20, countLimit: Int = 10000) {
        self.costLimit = costLimit
        self.countLimit = countLimit
        self.memoryPressure = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .main)
        memoryPressure.setEventHandler { [weak self] in
            Task { @MainActor in self?.releasePixels() }
        }
        memoryPressure.activate()
    }

    isolated deinit {
        memoryPressure.cancel()
    }

    // MARK: - Methods

    // MARK: Results
    func metrics(for key: Key) -> AttachmentMetrics? {
        entries[key]?.metrics
    }

    func pixels(for key: Key) -> Pixels? {
        guard let pixels = entries[key]?.pixels else { return nil }
        clock += 1
        entries[key]?.lastUse = clock
        return pixels
    }

    func hasPixels(for key: Key) -> Bool {
        entries[key]?.pixels != nil
    }

    /// Whether another attempt would fail as well.
    func isInvalid(_ key: Key) -> Bool {
        invalidKeys.contains(key) || !key.isSupported
    }

    /// Whether the last attempt failed. Another one can be successful, but no view should reserve space for it.
    func hasFailed(_ key: Key) -> Bool {
        unavailableKeys.contains(key)
    }

    // MARK: Loading
    /// Renders a formula without waiting for another thread, if the renderer is fast enough for that.
    ///
    /// - Returns: `false` if the formula has to be loaded.
    func renderImmediately(_ key: Key) -> Bool {
        guard let formula = key.formula, let renderer = formula.renderer as? any ImmediateMathRenderer else { return false }
        do throws(MarkdownMathError) {
            try insert(Attachment(renderer.renderImmediately(formula.latex, configuration: formula.configuration)), for: key)
        } catch {
            insert(Failure(error), for: key)
        }
        return true
    }

    /// Loads an attachment, unless another view is already waiting for it.
    ///
    /// - Parameter completion: Receives `nil` if the attachment is available. Is not called after ``cancelLoads(of:where:)``.
    func load(_ key: Key, for observer: AnyObject, completion: @escaping (Failure?) -> Void) {
        let id = ObjectIdentifier(observer)
        guard loads[key] == nil else {
            loads[key]?.observers[id] = completion
            return
        }
        let task = Task { [weak self] in
            do throws(Failure) {
                let attachment = try await Self.attachment(for: key)
                guard !Task.isCancelled else { return }
                self?.insert(attachment, for: key)
                self?.finish(key)
            } catch {
                guard !Task.isCancelled else { return }
                self?.insert(error, for: key)
                self?.finish(key, with: error)
            }
        }
        loads[key] = Load(task: task, observers: [id: completion])
    }

    /// Stops everything that no other view is waiting for.
    func cancelLoads(of observer: AnyObject, where predicate: (Key) -> Bool = { _ in true }) {
        let id = ObjectIdentifier(observer)
        for (key, load) in loads where load.observers[id] != nil && predicate(key) {
            loads[key]?.observers[id] = nil
            if load.observers.count == 1 {
                load.task.cancel()
                loads[key] = nil
            }
        }
    }

    /// Renders formulas in the background to find out their sizes.
    ///
    /// Stops when the task is cancelled. What is finished until then stays known.
    func measure(_ keys: [Key]) async {
        for start in stride(from: 0, to: keys.count, by: Self.measuredCount) {
            let keys = keys[start ..< min(start + Self.measuredCount, keys.count)].filter { entries[$0] == nil }
            let results = await Self.attachments(for: keys)
            for (key, attachment) in results.attachments where entries[key] == nil {
                // The first ones are visible soon. The pixels of the others would only take up memory.
                insert(attachment, for: key, keepsPixels: cost < costLimit / 16)
            }
            for (key, failure) in results.failures { insert(failure, for: key) }
            guard !Task.isCancelled else { return }
        }
    }

    @concurrent
    private static func attachments(for keys: [Key]) async -> (attachments: [Key: Attachment], failures: [Key: Failure]) {
        var results: (attachments: [Key: Attachment], failures: [Key: Failure]) = ([:], [:])
        for key in keys where !Task.isCancelled {
            do throws(Failure) {
                results.attachments[key] = try await attachment(for: key)
            } catch where error == .invalid {
                results.failures[key] = error
            } catch {
                // The next attempt can be successful.
            }
        }
        return results
    }

    private func finish(_ key: Key, with failure: Failure? = nil) {
        for observer in loads.removeValue(forKey: key)?.observers.values.map(\.self) ?? [] {
            observer(failure)
        }
    }

    /// Calls the app on a background thread.
    @concurrent
    private static func attachment(for key: Key) async throws(Failure) -> Attachment {
        if let formula = key.formula {
            do throws(MarkdownMathError) {
                return try await Attachment(formula.renderer.render(formula.latex, configuration: formula.configuration))
            } catch {
                throw Failure(error)
            }
        }
        guard case let .images(loader) = key.provider, case let .image(source) = key.source, let url = URL(string: source) else {
            throw .invalid
        }
        do throws(MarkdownImageError) {
            return try await Attachment(loader.image(for: url))
        } catch {
            throw Failure(error)
        }
    }

    // MARK: Memory
    private func insert(_ attachment: Attachment, for key: Key, keepsPixels: Bool = true) {
        clock += 1
        let pixels = keepsPixels ? attachment.pixels : nil
        cost += (pixels?.cost ?? 0) - (entries[key]?.pixels?.cost ?? 0)
        entries[key] = Entry(metrics: attachment.metrics, pixels: pixels, lastUse: clock)
        unavailableKeys.remove(key)
        if cost > costLimit {
            // Making more room than necessary avoids sorting again for every new image.
            removePixels(downTo: costLimit / 4 * 3)
        }
        if entries.count > countLimit {
            removeEntries(downTo: countLimit / 4 * 3)
        }
    }

    private func insert(_ failure: Failure, for key: Key) {
        let keys = failure == .invalid ? \AttachmentStore.invalidKeys : \.unavailableKeys
        if self[keyPath: keys].count >= countLimit { self[keyPath: keys] = [] }
        self[keyPath: keys].insert(key)
    }

    /// Forgets everything that can be loaded again. The sizes stay known.
    func releasePixels() {
        removePixels(downTo: 0)
    }

    private func removePixels(downTo limit: Int) {
        for (key, entry) in entries.sorted(by: { $0.value.lastUse < $1.value.lastUse }) {
            guard cost > limit else { return }
            cost -= entry.pixels?.cost ?? 0
            entries[key]?.pixels = nil
        }
    }

    private func removeEntries(downTo limit: Int) {
        for (key, entry) in entries.sorted(by: { $0.value.lastUse < $1.value.lastUse }).prefix(entries.count - limit) {
            cost -= entry.pixels?.cost ?? 0
            entries[key] = nil
        }
    }
}

extension AttachmentStore.Key {
    /// Whether the loader can handle the address, as far as that is known without asking it.
    fileprivate var isSupported: Bool {
        guard case let .images(loader as MarkdownRemoteImageLoader) = provider,
              case let .image(address) = source else { return true }
        return loader.allows(address)
    }

    fileprivate var formula: (renderer: any MarkdownMathRenderer, latex: String, configuration: MarkdownMathConfiguration)? {
        guard case let .formulas(renderer, scale) = provider, case let .math(latex, style, fontSize) = source else { return nil }
        return (renderer, latex, MarkdownMathConfiguration(style: style, fontSize: fontSize, displayScale: scale))
    }
}

extension AttachmentStore.Attachment {
    fileprivate init(_ image: MarkdownLoadedImage) {
        self.init(metrics: AttachmentMetrics(size: image.size), pixels: .image(image.cgImage))
    }

    fileprivate init(_ image: MarkdownMathImage) {
        self.init(metrics: AttachmentMetrics(size: image.size, descent: image.descent), pixels: .formula(image.mask))
    }
}

extension AttachmentStore.Failure {
    fileprivate init(_ error: MarkdownImageError) {
        switch error {
        case .unsupportedURL, .invalidData: self = .invalid
        case .loadingFailed, .cancelled: self = .unavailable
        }
    }

    fileprivate init(_ error: MarkdownMathError) {
        switch error {
        case .invalidFormula: self = .invalid
        case .renderingFailed: self = .unavailable
        }
    }
}
#endif
