#if !os(watchOS) && !os(tvOS)
import CoreGraphics
import MarkdownRendererCore
import SwiftUI

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#else
import UIKit
#endif

/// Describes the button on an animated image: where it goes, how it looks and which image it pauses or plays.
struct PlaybackButtonPlacement: Equatable {
    // MARK: - Public Properties
    let place: AttachmentStore.Place
    let state: AttachmentStore.PlaybackState
    let imageFrame: CGRect
    let isRightToLeft: Bool
    /// Less than 1 while the image is still appearing, so that the button fades in together with it.
    let opacity: Double

    /// The button sits in the bottom corner where a line of text would end. In right-to-left text, that is on the left.
    var frame: CGRect {
        let (length, distance) = (Self.length, Self.distance)
        return CGRect(
            x: isRightToLeft ? imageFrame.minX + distance : imageFrame.maxX - distance - length,
            y: imageFrame.maxY - distance - length,
            width: length,
            height: length,
        )
    }

    /// Tells the user what the button does, in its tooltip and with VoiceOver.
    var title: String {
        switch state {
        case .playing: String(localized: "Pause Animation", bundle: .module)
        case .stopped: String(localized: "Play Animation", bundle: .module)
        }
    }

    var symbolName: String {
        switch state {
        case .playing: "pause.fill"
        case .stopped: "play.fill"
        }
    }

    /// On an image with a shorter side than this, the button would cover too much of the picture.
    static let minimumImageLength: CGFloat = 88

    // MARK: - Private Properties
    #if canImport(AppKit) && !targetEnvironment(macCatalyst)
    private static let length: CGFloat = 26
    #else
    private static let length: CGFloat = 32
    #endif
    /// The distance between the button and the edges of the image.
    private static let distance: CGFloat = 8
}

@MainActor
extension DocumentLayout {
    func playbackButtons(
        in area: CGRect,
        attachments: AttachmentController,
        reveals: [Reveal] = [],
    ) -> [MarkdownSegment.ID: PlaybackButtonPlacement] {
        var placements: [MarkdownSegment.ID: PlaybackButtonPlacement] = [:]
        for index in unitIndices(in: area) {
            placements[units[index].id] = playbackButton(ofUnitAt: index, attachments: attachments, reveals: reveals)
        }
        return placements
    }

    /// Describes the button for a unit, or returns `nil` if the unit is not an animated image that needs one.
    func playbackButton(
        ofUnitAt index: Int,
        attachments: AttachmentController,
        reveals: [Reveal] = [],
    ) -> PlaybackButtonPlacement? {
        let unit = units[index]
        guard unit.segment.textRange.length == 1, let style = style?.style, style.theme.image.showsPlaybackButton,
              let content = unit.content, let image = content.attachments.first, !image.isPlaceholder,
              case .image = image.source,
              min(image.frame.width, image.frame.height) >= PlaybackButtonPlacement.minimumImageLength
        else { return nil }
        let place = AttachmentStore.Place(segment: unit.id, source: image.source)
        guard let state = attachments.playbackState(at: place) else { return nil }
        return PlaybackButtonPlacement(
            place: place,
            state: state,
            imageFrame: unit.documentRect(for: image.frame),
            isRightToLeft: style.layoutDirection == .rightToLeft,
            opacity: reveals.appearance(ofSegmentAt: unit.segment.textRange.location).opacity,
        )
    }
}

/// The buttons that pause and play animated images.
extension MarkdownTextView {
    /// Adds buttons to the animated images in an area, and removes those that are no longer needed.
    func updatePlaybackButtons(in area: CGRect, reveals: [Reveal]) {
        let placements = controller.layout.playbackButtons(in: area, attachments: controller.attachments, reveals: reveals)
        guard !placements.isEmpty || !playbackButtons.isEmpty else { return }
        for (id, button) in playbackButtons where placements[id] == nil {
            button.removeFromSuperview()
            playbackButtons[id] = nil
        }
        for (id, placement) in placements {
            let button = playbackButtons[id] ?? makePlaybackButton()
            button.show(placement)
            playbackButtons[id] = button
        }
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        revealPlaybackButtons()
        #endif
    }

    private func makePlaybackButton() -> PlaybackButton {
        let button = PlaybackButton { [weak self] placement in
            self?.changePlayback(of: placement)
        }
        addSubview(button)
        return button
    }

    /// Describes the button for the image at a position in the document. This also works for images that are far away from the
    /// visible area, whose button does not exist yet.
    func playbackButton(at textOffset: Int) -> PlaybackButtonPlacement? {
        controller.layout.unitIndex(forTextOffset: textOffset).flatMap { index in
            controller.layout.playbackButton(ofUnitAt: index, attachments: controller.attachments)
        }
    }

    /// Pauses or plays an image as if the user had pressed its button.
    ///
    /// - Returns: `false` if the image has no button.
    func changePlayback(ofImageAt textOffset: Int) -> Bool {
        guard let placement = playbackButton(at: textOffset) else { return false }
        changePlayback(of: placement)
        return true
    }

    private func changePlayback(of placement: PlaybackButtonPlacement) {
        controller.attachments.setPlaybackState(placement.state == .playing ? .stopped : .playing, at: placement.place)
    }
}
#endif
