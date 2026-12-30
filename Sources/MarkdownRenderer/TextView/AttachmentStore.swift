#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import QuartzCore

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
        /// An image that moves shows one of its frames.
        case image(CGImage, Playback?)
        /// Only the opacity of the pixels matters.
        case formula(CGImage)

        /// How far the animation has come, or `nil` if there is none.
        var playback: Playback? {
            if case let .image(_, playback) = self { playback } else { nil }
        }

        fileprivate var cost: Int {
            switch self {
            case let .image(image, playback): image.bytesPerRow * image.height + (playback?.animation.byteCount ?? 0)
            case let .formula(image): image.bytesPerRow * image.height
            }
        }
    }

    enum PlaybackState: Sendable {
        case playing
        case stopped
    }

    /// Identifies an image by its place in the document, because the same image can appear more than once.
    struct Place: Sendable, Hashable {
        // MARK: - Public Properties
        let segment: MarkdownSegment.ID?
        let source: UnitAttachment.Source

        // MARK: - Methods
        /// Leaves out the source. It can contain a whole image, which would take too long to hash.
        func hash(into hasher: inout Hasher) {
            hasher.combine(segment)
        }
    }

    /// What the user has done with an image: paused or played it.
    struct PlaybackChoice: Sendable {
        let state: PlaybackState
        /// The frame at which the user has paused the image, or `nil` if its pixels were not in memory at that moment.
        var step: Int?
    }

    /// The position within an image that moves.
    struct Playback: Sendable {
        // MARK: - Public Properties
        let animation: ImageAnimation
        /// See ``ImageAnimation/duration(at:)``.
        fileprivate(set) var step = 0

        /// Whether the image has reached the last frame of its last repetition.
        var isFinished: Bool { nextStep == nil }

        // MARK: - Private Properties
        /// The time from which the frame counts, on the clock of `CACurrentMediaTime()`. `nil` until somebody sees the first one.
        fileprivate var startTime: TimeInterval?
        /// Whether to go back to the first frame right away, without waiting until the time of this one is over.
        fileprivate var startsOver = false

        fileprivate var nextStep: Int? { startsOver ? 0 : animation.step(after: step) }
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

    /// Views that wait for the next frame of an image.
    private struct FrameRequest {
        /// The largest size on screen in pixels.
        var size: CGSize
        var observers: [ObjectIdentifier: () -> Void]
    }

    // MARK: - Public Properties
    static let shared = AttachmentStore()

    /// The memory use of all pixels in bytes.
    private(set) var cost = 0

    // MARK: - Private Properties
    /// How many formulas are measured before the main thread learns their sizes.
    private static let measuredCount = 64
    /// How late a frame can be without delaying all that follow.
    private static let maximumDelay: TimeInterval = 0.1

    private let costLimit: Int
    private let countLimit: Int
    private var entries: [Key: Entry] = [:]
    private var invalidKeys: Set<Key> = []
    /// What could not be loaded the last time.
    private var unavailableKeys: Set<Key> = []
    private var loads: [Key: Load] = [:]
    private var frameRequests: [Key: FrameRequest] = [:]
    /// The images that the user has paused or played, by the source of their document.
    ///
    /// A list throws away the view of a message that scrolls out of sight. Thanks to this, a paused image is still paused when
    /// the message comes back.
    private var choices: [String: [Place: PlaybackChoice]] = [:]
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

    /// Returns the same as ``pixels(for:)``, but does not count as a use. Call this if you want to look at the pixels without
    /// drawing them, so that they do not stay in memory longer than those on screen.
    func currentPixels(for key: Key) -> Pixels? {
        entries[key]?.pixels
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

    // MARK: Animations
    /// Shows the next frame of an image that moves as soon as it is time for it.
    ///
    /// This happens only once. A view asks again whenever it draws the image, so nothing moves that nobody sees.
    ///
    /// - Parameters:
    ///   - size: The number of pixels on screen. The same image can have several sizes, and then the largest one counts.
    ///   - completion: Called when there are other pixels to draw, but not after the last frame.
    func playNextFrame(of key: Key, size: CGSize, for observer: AnyObject, completion: @escaping () -> Void) {
        let id = ObjectIdentifier(observer)
        if let request = frameRequests[key] {
            if size.width > request.size.width { frameRequests[key]?.size = size }
            frameRequests[key]?.observers[id] = completion
            return
        }
        guard case .image(let image, var playback?) = entries[key]?.pixels, let step = playback.nextStep else { return }
        let animation = playback.animation
        let startTime = playback.startTime ?? CACurrentMediaTime()
        let time = startTime + (playback.startsOver ? 0 : animation.duration(at: playback.step))
        playback.startTime = startTime
        entries[key]?.pixels = .image(image, playback)
        frameRequests[key] = FrameRequest(size: size, observers: [id: completion])
        Task { [weak self] in
            // By now, all layers that are drawn for the same frame of the screen have asked. The last frame stays, and can be
            // drawn in any size later, so it keeps all of its pixels.
            let size = animation.step(after: step) == nil ? nil : self?.frameRequests[key]?.size
            let frame = await ImageDecoder.shared.frame(at: step, of: animation, size: size)
            try? await Task.sleep(for: .seconds(max(0, time - CACurrentMediaTime())))
            let now = await FrameClock.shared.nextFrame(from: time)
            let isLate = now - time > Self.maximumDelay
            let playback = Playback(animation: animation, step: step, startTime: isLate ? now : time)
            self?.show(frame, playback, for: key)
        }
    }

    /// Tells the store that a view no longer needs the next frame. The image stands still unless another view is waiting for it.
    func cancelNextFrame(of key: Key, for observer: AnyObject) {
        frameRequests[key]?.observers[ObjectIdentifier(observer)] = nil
    }

    /// Rewinds an image that has reached its end, so that it can play again. Does nothing if there is still something to play.
    func startOver(_ key: Key) {
        guard case .image(let image, var playback?) = entries[key]?.pixels, playback.isFinished else { return }
        playback.startsOver = true
        playback.startTime = nil
        entries[key]?.pixels = .image(image, playback)
    }

    /// Remembers which images the user has paused or played, until a view shows the same document again.
    func setChoices(_ choices: [Place: PlaybackChoice], in document: MarkdownDocument) {
        self.choices[document.source] = choices
    }

    func choices(in document: MarkdownDocument) -> [Place: PlaybackChoice] {
        choices.isEmpty ? [:] : choices[document.source] ?? [:]
    }

    func removeChoices() {
        choices = [:]
    }

    private func show(_ frame: CGImage?, _ playback: Playback, for key: Key) {
        // If the user has paused the image in the meantime, nobody is waiting for this frame anymore.
        guard let request = frameRequests.removeValue(forKey: key), !request.observers.isEmpty else { return }
        // A damaged file stops at its last valid frame. If memory is low, the pixels have been released in the meantime, and the
        // image stops until it is drawn the next time.
        guard let frame, let previous = entries[key]?.pixels else { return }
        let pixels = Pixels.image(frame, playback)
        // This can exceed the limit until the next image arrives. Otherwise images on screen could replace each other forever.
        cost += pixels.cost - previous.cost
        entries[key]?.pixels = pixels
        request.observers.values.forEach { $0() }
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
        let playback = image.animation.map { AttachmentStore.Playback(animation: $0) }
        self.init(metrics: AttachmentMetrics(size: image.size), pixels: .image(image.cgImage, playback))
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
