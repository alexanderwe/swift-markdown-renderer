#if !os(watchOS)
import Accessibility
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
/// 4. ``didShowNextFrame`` is called when an image that was drawn has moved, until it is not drawn anymore.
@MainActor
final class AttachmentController {
    /// A place in the document, which stays the same while more text arrives.
    private struct Position: Hashable {
        let segment: MarkdownSegment.ID
        let index: Int
    }

    // MARK: - Public Properties
    var imageLoader: (any MarkdownImageLoader)? = MarkdownRemoteImageLoader()
    var mathRenderer: (any MarkdownMathRenderer)?
    var displayScale: CGFloat = 2
    /// Whether the main thread can wait for some formulas, because they will be visible at once.
    var rendersImmediately = true
    /// How long an incomplete formula keeps its previous appearance if no more text arrives.
    var substitutionTime = Duration.seconds(1)
    /// How long after its arrival an image can fade in.
    var fadeDuration = CALayer.fadeDuration
    /// Whether the user has asked for less movement.
    var reducesMotion: () -> Bool = {
        #if canImport(UIKit)
        UIAccessibility.isReduceMotionEnabled
        #else
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #endif
    }

    /// Called with everything that has arrived since the last time. A size can have changed, or only the pixels.
    var didLoad: ((Set<UnitAttachment.Source>) -> Void)?

    /// Whether images can move. The user can turn that off independently of other movements.
    var playsAnimations: () -> Bool = { AccessibilitySettings.animatedImagesEnabled }

    /// Whether somebody can see the window. Core Animation also draws the layers of a hidden one.
    var isWindowVisible: () -> Bool = { true }

    /// Called when images have to be drawn again, because they show their next frame. The size is always the same.
    var didShowNextFrame: ((Set<UnitAttachment.Source>) -> Void)?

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
    init(store: AttachmentStore = .shared) {
        self.store = store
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

    // MARK: Sizes
    /// Returns all sizes that are known. Renders formulas that are probably visible if there is time for it.
    ///
    /// Stops to load what is not a part of the document anymore.
    func sizes(in document: MarkdownDocument, style: ResolvedStyle) -> AttachmentSizes {
        let previous = shown
        var sizes: AttachmentSizes = [:]
        var sources: Set<UnitAttachment.Source> = []
        shown = [:]
        substitutes = [:]
        missing = []
        missingFormulas = []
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
        return isRecent(time) && !reducesMotion()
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
        if case .image(_, .some) = pixels {
            frame.size = drawing.pixelAlignedSize
            playNextFrame(of: source, key: key, size: frame.size.scaled(by: drawing.displayScale))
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
            context.draw(image, in: bounds)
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
        guard playsAnimations() else { return }
        store.playNextFrame(of: key, size: size, for: self) { [weak self] in
            guard let self else { return }
            // Without another drawing, nobody asks for the frame after this one.
            if isWindowVisible() { didShowNextFrame?([source]) } else { paused.insert(source) }
        }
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
#endif
