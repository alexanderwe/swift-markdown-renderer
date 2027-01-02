#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// The images and formulas of the document in a view.
///
/// 1. ``sizes(in:style:)`` tells the layout which sizes are known already.
/// 2. ``load(_:)`` requests what is missing near the visible area.
/// 3. ``didLoad`` is called when something has arrived, and ``draw(_:)`` draws it.
/// 4. ``didShowNextFrame`` is called for each new frame of an animated image, until it is out of sight or the user pauses it.
@MainActor
final class AttachmentController {
    /// A place in the document, which stays the same while more text arrives.
    private struct Position: Hashable {
        let segment: MarkdownSegment.ID
        let index: Int
    }

    /// The frame that stays on screen while an image is paused.
    private struct Still {
        let step: Int
        /// The pixels of this frame, in case the store has moved on to another one or only has a smaller version.
        var image: CGImage?
        var isLoading = false
    }

    // MARK: - Public Properties
    var imageLoader: (any MarkdownImageLoader)?
    var mathRenderer: (any MarkdownMathRenderer)?
    var displayScale: CGFloat = 2
    /// Whether the main thread can wait for some formulas, because they will be visible at once.
    var rendersImmediately = true
    /// How long an incomplete formula keeps its previous appearance if no more text arrives.
    var substitutionTime = Duration.seconds(1)
    /// How long after its arrival an image can fade in.
    var fadeDuration = CALayer.fadeDuration
    /// Decides whether images fade in and whether they start to play on their own.
    var accessibilityPreferences: AccessibilityPreferences {
        didSet {
            if accessibilityPreferences.playsAnimatedImages != oldValue.playsAnimatedImages { animationSettingDidChange() }
        }
    }

    /// Called with everything that has arrived since the last time. A size can have changed, or only the pixels.
    var didLoad: ((Set<UnitAttachment.Source>) -> Void)?

    /// Whether somebody can see the window. Core Animation also draws the layers of a hidden one.
    var isWindowVisible: () -> Bool = { true }

    /// Called when images have to be drawn again, because they show their next frame. The size is always the same.
    var didShowNextFrame: ((Set<UnitAttachment.Source>) -> Void)?

    /// Called when an image has started or stopped playing, so that its button can follow. See ``playbackState(at:)``.
    var didChangePlayback: (() -> Void)?

    /// Whether ``measureFormulas()`` has something to do.
    var canMeasureFormulas: Bool {
        let count = unmeasuredFormulas.count
        return count > 0 && count <= Self.maximumMeasuredCount
    }

    // MARK: - Private Properties
    /// Formulas of longer documents are only rendered immediately if they are probably visible.
    private static let shortLength = 6000
    /// The length of the text at the beginning that can be visible first, and of the one at the end that was just received.
    private static let (beginningLength, endLength) = (3000, 1500)
    private static let immediateBudget = Duration.milliseconds(4)
    /// How many formulas to measure ahead. With more of them, the store would forget the first ones.
    private static let maximumMeasuredCount = 5000

    private let store: AttachmentStore
    /// What the document contains, but the layout does not know the size of.
    private var missing: Set<UnitAttachment.Source> = []
    /// The formulas in ``missing`` in reading order.
    private var missingFormulas: [UnitAttachment.Source] = []
    /// What was shown last at each place.
    private var shown: [Position: UnitAttachment.Source] = [:]
    /// The previous version of formulas that are not ready or, because they are still being received, not valid.
    private var substitutes: [UnitAttachment.Source: UnitAttachment.Source] = [:]
    private var expiredSubstitutes: Set<UnitAttachment.Source> = []
    private var expiration: Task<Void, Never>?
    /// Not requested again by this view, otherwise every step of scrolling would lead to another attempt.
    private var failed: Set<AttachmentStore.Key> = []
    private var arrived: Set<UnitAttachment.Source> = []
    /// When images arrived that were not there at the first drawing.
    private var arrivalTimes: [UnitAttachment.Source: ContinuousClock.Instant] = [:]
    /// The images that have stopped, because the window is not visible.
    private var paused: Set<UnitAttachment.Source> = []
    /// The animated images that were drawn. They stay in here while their pixels are released, so they do not lose their button.
    private var animated: Set<UnitAttachment.Source> = []
    /// The images that the user has paused or played. All others follow the settings of the device.
    private var choices: [AttachmentStore.Place: AttachmentStore.PlaybackChoice] = [:]
    private var stills: [AttachmentStore.Place: Still] = [:]
    /// The images that have played to their end. They rest there, even if the same image starts again somewhere else.
    private var finished: Set<AttachmentStore.Place> = []

    /// The formulas that are not near the visible area and have no size yet.
    ///
    /// Only the renderer of this library is asked for them. Another one could be slow or need a network.
    private var unmeasuredFormulas: [AttachmentStore.Key] {
        guard !missingFormulas.isEmpty, mathRenderer is any ImmediateMathRenderer else { return [] }
        return missingFormulas.compactMap { source in
            guard missing.contains(source), let key = key(for: source), store.metrics(for: key) == nil,
                  !store.isInvalid(key), !failed.contains(key) else { return nil }
            return key
        }
    }

    // MARK: - Initializers
    init(store: AttachmentStore = .shared, accessibilityPreferences: AccessibilityPreferences = .current) {
        self.store = store
        self.accessibilityPreferences = accessibilityPreferences
    }

    isolated deinit {
        expiration?.cancel()
        store.cancelLoads(of: self)
    }

    // MARK: - Methods
    private func key(for source: UnitAttachment.Source) -> AttachmentStore.Key? {
        switch source {
        case .image: imageLoader.map { AttachmentStore.Key(source: source, provider: .images($0)) }
        case .math: mathRenderer.map {
                AttachmentStore.Key(source: source, provider: .formulas($0, displayScale: displayScale))
            }
        }
    }

    /// The image as it is on screen, or `nil` if it is not in memory.
    func loadedImage(for source: UnitAttachment.Source) -> MarkdownLoadedImage? {
        guard let key = key(for: source), case let .image(pixels, playback) = store.currentPixels(for: key),
              let width = store.metrics(for: key)?.size.width, width > 0 else { return nil }
        // The frames of an animated image can have another number of pixels than the first one, but the size stays the same.
        var image = MarkdownLoadedImage(cgImage: pixels, scale: CGFloat(pixels.width) / width)
        image.animation = playback?.animation
        return image
    }

    // MARK: Sizes
    /// Returns all sizes that are known. Renders formulas that are probably visible if there is time for it.
    ///
    /// Stops loading what is no longer part of the document.
    func sizes(in document: MarkdownDocument, style: ResolvedStyle) -> AttachmentSizes {
        let previous = shown
        var sizes: AttachmentSizes = [:]
        var sources: Set<UnitAttachment.Source> = []
        shown = [:]
        substitutes = [:]
        missing = []
        missingFormulas = []
        if imageLoader == nil, !Hint.images.isShown, document.probablyContainsImages(style: style) {
            Hint.images.show()
        }
        if imageLoader != nil || mathRenderer != nil {
            let clock = ContinuousClock()
            let deadline = clock.now + (rendersImmediately ? Self.immediateBudget : .zero)
            let length = document.segments.last.map { NSMaxRange($0.textRange) } ?? 0
            for segment in document.segments where segment.mayContainAttachments {
                let isImmediate = length <= Self.shortLength || segment.textRange.location < Self.beginningLength
                    || NSMaxRange(segment.textRange) > length - Self.endLength
                for (index, source) in segment.content.attachmentSources(style: style).enumerated() {
                    guard let key = key(for: source) else { continue }
                    sources.insert(source)
                    if isImmediate, store.metrics(for: key) == nil, !store.isInvalid(key), clock.now < deadline {
                        _ = store.renderImmediately(key)
                    }
                    let position = Position(segment: segment.id, index: index)
                    if let metrics = store.metrics(for: key) {
                        sizes[source] = metrics
                        shown[position] = source
                        continue
                    }
                    if missing.insert(source).inserted, case .math = source { missingFormulas.append(source) }
                    if case .image = source, !failed.contains(key), !store.isInvalid(key), !store.hasFailed(key) {
                        sizes[source] = .loading
                    }
                    if let substitute = previous[position], let metrics = metrics(of: substitute, insteadOf: source) {
                        sizes[source] = metrics
                        substitutes[source] = substitute
                        shown[position] = substitute
                    }
                }
            }
        }
        // Something whose size is known can still be loading, because its pixels were released.
        store.cancelLoads(of: self) { !sources.contains($0.source) }
        animated.formIntersection(sources)
        expiredSubstitutes.formIntersection(missing)
        expireSubstitutesLater()
        return sizes
    }

    /// The size of a previous version of a formula, as long as more text can arrive.
    private func metrics(of substitute: UnitAttachment.Source, insteadOf source: UnitAttachment.Source) -> AttachmentMetrics? {
        // Otherwise it belongs to another document that was shown in the same view.
        guard case let .math(previous, _, _) = substitute, case let .math(latex, _, _) = source, latex.hasPrefix(previous),
              !expiredSubstitutes.contains(source)
        else { return nil }
        return key(for: substitute).flatMap(store.metrics)
    }

    /// Shows the source of a formula that turns out to be invalid instead of an earlier version of it.
    private func expireSubstitutesLater() {
        expiration?.cancel()
        guard !substitutes.isEmpty else { return expiration = nil }
        expiration = Task { [weak self, substitutionTime] in
            try? await Task.sleep(for: substitutionTime)
            guard !Task.isCancelled, let self else { return }
            let invalid = substitutes.keys.filter { source in key(for: source).map(store.isInvalid) ?? true }
            expiredSubstitutes.formUnion(invalid)
            arrive(invalid)
        }
    }

    // MARK: Loading
    /// Requests the missing images and formulas of units that are visible or will soon be.
    func load(_ units: some Sequence<LayoutUnit>) {
        for unit in units {
            for attachment in unit.content?.attachments ?? [] {
                guard let key = key(for: attachment.source) else { continue }
                let isKnown = store.metrics(for: key) != nil
                if missing.contains(attachment.source) {
                    // Another view can have loaded it in the meantime.
                    if isKnown { arrive([attachment.source]) } else { load(attachment.source, key: key) }
                } else if isKnown, case .math = attachment.source, !store.hasPixels(for: key) {
                    // Only the size was kept, see `measureFormulas()`. Images wait until they are drawn, because a few large ones
                    // could replace each other again and again.
                    load(attachment.source, key: key)
                }
            }
        }
    }

    /// Finds out the size of all formulas in the background, so that they are known before the text around them is laid out.
    ///
    /// Otherwise a long document would need another layout for every formula that somebody scrolls to.
    ///
    /// - Returns: Whether there are new sizes.
    func measureFormulas() async -> Bool {
        guard canMeasureFormulas else { return false }
        await store.measure(unmeasuredFormulas)
        return true
    }

    private func load(_ source: UnitAttachment.Source, key: AttachmentStore.Key) {
        guard !failed.contains(key), !store.isInvalid(key) else { return }
        store.load(key, for: self) { [weak self] failure in
            guard let self else { return }
            if failure != nil {
                failed.insert(key)
            } else {
                arrivalTimes = arrivalTimes.filter { isRecent($0.value) }
                arrivalTimes[source] = .now
            }
            arrive([source])
        }
    }

    /// Waits for others that arrive at the same time, so that they lead to a single layout.
    private func arrive(_ sources: some Sequence<UnitAttachment.Source>) {
        let isWaiting = !arrived.isEmpty
        arrived.formUnion(sources)
        guard !isWaiting, !arrived.isEmpty else { return }
        Task { [weak self] in
            guard let self else { return }
            let sources = arrived
            arrived = []
            didLoad?(sources)
        }
    }

    // MARK: Drawing
    /// Whether a unit consists of an image that has just arrived, so that its layer should fade in.
    ///
    /// An image within a line does not fade, because the text around it is in the same layer.
    func isAppearing(_ segment: MarkdownSegment, content: any UnitContent) -> Bool {
        guard !arrivalTimes.isEmpty, segment.textRange.length == 1, let source = content.attachments.first?.source,
              let time = arrivalTimes[source]
        else { return false }
        return isRecent(time) && !accessibilityPreferences.reducesMotion
    }

    private func isRecent(_ time: ContinuousClock.Instant) -> Bool {
        time.duration(to: .now) < fadeDuration
    }

    /// Draws an attachment if its pixels are there. Otherwise requests them again.
    func draw(_ drawing: AttachmentDrawing) -> Bool {
        let source = substitutes[drawing.attachment.source] ?? drawing.attachment.source
        guard let key = key(for: source) else { return false }
        guard let pixels = store.pixels(for: key) else {
            load(source, key: key)
            return false
        }
        let context = drawing.context
        var frame = drawing.pixelAlignedFrame
        var still: CGImage?
        if case let .image(image, playback?) = pixels {
            animated.insert(source)
            frame.size = drawing.pixelAlignedSize
            let size = frame.size.scaled(by: drawing.displayScale)
            let place = AttachmentStore.Place(segment: drawing.segment, source: source)
            if playback.isFinished { finished.insert(place) }
            if canPlay(place) {
                playNextFrame(of: source, key: key, size: size)
            } else {
                still = stillImage(at: place, current: image, playback: playback, size: size)
            }
        }
        context.saveGState()
        defer { context.restoreGState() }
        // Images are drawn from the bottom to the top.
        context.translateBy(x: frame.minX, y: frame.maxY)
        context.scaleBy(x: 1, y: -1)
        let bounds = CGRect(origin: .zero, size: frame.size)
        context.interpolationQuality = .high
        switch pixels {
        case let .image(image, _):
            let radius = drawing.attachment.cornerRadius
            if radius > 0 {
                context.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
                context.clip()
            }
            context.draw(still ?? image, in: bounds)
        case let .formula(mask) where mask.isMask:
            // Much faster than a transparency layer.
            context.setFillColor(drawing.textColor.cgColor)
            context.draw(mask, in: bounds)
        case let .formula(mask):
            context.clip(to: bounds)
            context.beginTransparencyLayer(in: bounds, auxiliaryInfo: nil)
            context.draw(mask, in: bounds)
            context.setBlendMode(.sourceIn)
            context.setFillColor(drawing.textColor.cgColor)
            context.fill(bounds)
            context.endTransparencyLayer()
        }
        return true
    }

    // MARK: Animations
    private func playNextFrame(of source: UnitAttachment.Source, key: AttachmentStore.Key, size: CGSize) {
        store.playNextFrame(of: key, size: size, for: self) { [weak self] in
            guard let self else { return }
            // Without another drawing, nobody asks for the frame after this one.
            if isWindowVisible() { didShowNextFrame?([source]) } else { paused.insert(source) }
            if store.currentPixels(for: key)?.playback?.isFinished == true { didChangePlayback?() }
        }
    }

    /// Whether an image has something left to play and is allowed to. What the user has chosen for it comes first, and only then
    /// the settings of the device.
    private func canPlay(_ place: AttachmentStore.Place) -> Bool {
        !finished.contains(place) && (choices[place].map { $0.state == .playing } ?? accessibilityPreferences.playsAnimatedImages)
    }

    /// Returns `nil` if there is nothing to play, because the image has a single frame or is still loading.
    func playbackState(at place: AttachmentStore.Place) -> AttachmentStore.PlaybackState? {
        // Scrolling calls this all the time, and a source can contain a whole image. So this looks it up as rarely as possible.
        guard let key = key(for: place.source) else { return nil }
        let pixels = store.currentPixels(for: key)
        guard pixels?.playback != nil || pixels == nil && animated.contains(place.source) else { return nil }
        return pixels?.playback?.isFinished != true && canPlay(place) ? .playing : .stopped
    }

    /// Pauses or plays an image. From then on, it no longer follows the settings of the device, until the user changes them.
    func setPlaybackState(_ state: AttachmentStore.PlaybackState, at place: AttachmentStore.Place) {
        guard let key = key(for: place.source) else { return }
        switch state {
        case .playing:
            choices[place] = AttachmentStore.PlaybackChoice(state: .playing)
            stills[place] = nil
            finished.remove(place)
            store.startOver(key)
        case .stopped:
            let step = store.currentPixels(for: key)?.playback?.step
            choices[place] = AttachmentStore.PlaybackChoice(state: .stopped, step: step)
            stills[place] = step.map { Still(step: $0) }
            store.cancelNextFrame(of: key, for: self)
        }
        // Drawing the image again also asks for its next frame, wherever it is still playing.
        didShowNextFrame?([place.source])
        didChangePlayback?()
    }

    /// Returns the frame at which an image was paused. All copies of an image share the pixels in the store, and those change as
    /// long as one of the copies is still playing.
    private func stillImage(
        at place: AttachmentStore.Place,
        current: CGImage,
        playback: AttachmentStore.Playback,
        size: CGSize,
    ) -> CGImage {
        let still = stills[place] ?? Still(step: playback.step)
        stills[place] = still
        if let image = still.image { return image }
        // The frame was made for the size the image had back then. If the view has grown since, it would look blurry.
        let length = min(max(size.width, size.height), CGFloat(playback.animation.pixelLength))
        if playback.step == still.step, CGFloat(max(current.width, current.height)) >= length { return current }
        guard !still.isLoading else { return current }
        stills[place]?.isLoading = true
        Task { [weak self] in
            let image = await ImageDecoder.shared.frame(at: still.step, of: playback.animation)
            guard let self, let image, stills[place]?.step == still.step else { return }
            stills[place]?.image = image
            didShowNextFrame?([place.source])
        }
        return current
    }

    /// Lets all images follow the settings again after the user has changed them, including those that were paused or played.
    private func animationSettingDidChange() {
        choices = [:]
        stills = [:]
        store.removeChoices()
        if !accessibilityPreferences.playsAnimatedImages {
            for key in animated.compactMap(key) { store.cancelNextFrame(of: key, for: self) }
        }
        didShowNextFrame?(animated)
        didChangePlayback?()
    }

    /// Keeps paused images paused while more text arrives, and starts afresh when the view shows another document.
    ///
    /// - Parameter previous: The document that was visible until now, or `nil` if this is the first one.
    func documentDidChange(from previous: MarkdownDocument?, to document: MarkdownDocument) {
        if let previous, !previous.source.isEmpty {
            let isUntouched = choices.isEmpty && stills.isEmpty && finished.isEmpty
            guard isUntouched || !document.source.hasPrefix(previous.source) else { return }
            keepChoices(for: previous)
        }
        let restored = store.choices(in: document)
        let changed = finished.union(choices.keys).union(stills.keys).union(restored.keys)
        choices = restored
        stills = restored.compactMapValues { choice in choice.step.map { Still(step: $0) } }
        finished = []
        // An image can keep its layer when the document changes. In that case, nothing else would draw it again.
        if !changed.isEmpty { didShowNextFrame?(Set(changed.map(\.source))) }
    }

    /// Remembers which images are paused, so that the next view with this document can continue from there.
    func keepChoices(for document: MarkdownDocument) {
        // A view that nobody has touched must not erase what the user has chosen in another view of the same document.
        guard !choices.isEmpty else { return }
        store.setChoices(choices, in: document)
    }

    /// Lets images move again after the window has become visible.
    func resumeAnimations() {
        guard !paused.isEmpty, isWindowVisible() else { return }
        let sources = paused
        paused = []
        didShowNextFrame?(sources)
    }
}

extension AttachmentDrawing {
    /// The size in whole pixels. A frame that was scaled to it in the background can be copied, which is much faster.
    fileprivate var pixelAlignedSize: CGSize {
        CGSize(
            width: (frame.width * displayScale).rounded() / displayScale,
            height: (frame.height * displayScale).rounded() / displayScale,
        )
    }

    /// The frame moved to the closest pixel, because the lines of a formula would be blurred in between.
    fileprivate var pixelAlignedFrame: CGRect {
        CGRect(
            x: (frame.minX * displayScale).rounded() / displayScale,
            y: (frame.minY * displayScale).rounded() / displayScale,
            width: frame.width,
            height: frame.height,
        )
    }
}

extension CGSize {
    fileprivate func scaled(by scale: CGFloat) -> CGSize {
        CGSize(width: (width * scale).rounded(), height: (height * scale).rounded())
    }
}

extension MarkdownDocument {
    /// Whether one of the first formulas and images is an image. A document can have thousands of them, and each new piece of an
    /// answer leads to another look.
    fileprivate func probablyContainsImages(style: ResolvedStyle) -> Bool {
        segments.lazy.filter(\.mayContainAttachments).prefix(20).contains { segment in
            segment.content.attachmentSources(style: style).contains { if case .image = $0 { true } else { false } }
        }
    }
}
#endif
