#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore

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
@MainActor
final class AttachmentController {
    /// A place in the document, which stays the same while more text arrives.
    private struct Position: Hashable {
        let segment: MarkdownSegment.ID
        let index: Int
    }

    /// Up to this length, formulas are rendered before the first drawing. More than that would take too long.
    private static let maximumImmediateLength = 20000
    private static let immediateBudget = Duration.milliseconds(4)

    var imageLoader: (any MarkdownImageLoader)? = MarkdownRemoteImageLoader()
    var mathRenderer: (any MarkdownMathRenderer)?
    var displayScale: CGFloat = 2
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

    private let store: AttachmentStore
    /// What the document contains, but the layout does not know the size of.
    private var missing: Set<UnitAttachment.Source> = []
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

    init(store: AttachmentStore = .shared) {
        self.store = store
    }

    isolated deinit {
        expiration?.cancel()
        store.cancelLoads(of: self)
    }

    private func key(for source: UnitAttachment.Source) -> AttachmentStore.Key? {
        switch source {
        case .image: imageLoader.map { AttachmentStore.Key(source: source, provider: .images($0)) }
        case .math: mathRenderer.map {
                AttachmentStore.Key(source: source, provider: .formulas($0, displayScale: displayScale))
            }
        }
    }

    // MARK: Sizes
    /// Returns all sizes that are known. Renders formulas of short documents if there is time for it.
    ///
    /// Stops to load what is not a part of the document anymore.
    func sizes(in document: MarkdownDocument, style: ResolvedStyle) -> AttachmentSizes {
        let previous = shown
        var sizes: AttachmentSizes = [:]
        shown = [:]
        substitutes = [:]
        missing = []
        if imageLoader != nil || mathRenderer != nil, document.containsAttachments {
            let clock = ContinuousClock()
            let isShort = document.text.utf8.count <= Self.maximumImmediateLength
            let deadline = clock.now + (isShort ? Self.immediateBudget : .zero)
            for segment in document.segments {
                for (index, source) in segment.content.attachmentSources(style: style).enumerated() {
                    guard let key = key(for: source) else { continue }
                    if store.metrics(for: key) == nil, !store.isInvalid(key), clock.now < deadline {
                        _ = store.renderImmediately(key)
                    }
                    let position = Position(segment: segment.id, index: index)
                    if let metrics = store.metrics(for: key) {
                        sizes[source] = metrics
                        shown[position] = source
                        continue
                    }
                    missing.insert(source)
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
        store.cancelLoads(of: self) { !missing.contains($0.source) }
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
        guard !missing.isEmpty else { return }
        for unit in units {
            for attachment in unit.content?.attachments ?? [] where missing.contains(attachment.source) {
                guard let key = key(for: attachment.source), store.metrics(for: key) == nil else {
                    // Another view has loaded it in the meantime.
                    arrive([attachment.source])
                    continue
                }
                load(attachment.source, key: key)
            }
        }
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
        let frame = drawing.pixelAlignedFrame
        context.saveGState()
        defer { context.restoreGState() }
        // Images are drawn from the bottom to the top.
        context.translateBy(x: frame.minX, y: frame.maxY)
        context.scaleBy(x: 1, y: -1)
        let bounds = CGRect(origin: .zero, size: frame.size)
        context.interpolationQuality = .high
        switch pixels {
        case let .image(image):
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
}

extension AttachmentDrawing {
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

extension MarkdownDocument {
    /// Whether there can be images or formulas. Much faster than looking at all segments of a long document.
    fileprivate var containsAttachments: Bool {
        let character = Array(MarkdownInline.attachmentCharacter.utf8)
        // `contains(_:)` takes more than 100 milliseconds for a megabyte of text.
        return text.utf8.withContiguousStorageIfAvailable { text in
            guard let start = text.baseAddress else { return false }
            return memmem(start, text.count, character, character.count) != nil
        } ?? true
    }
}
#endif
