import CoreGraphics
import Foundation
import ImageIO

/// The frames of an image that moves, such as a GIF file.
///
/// Every frame is decoded when it is needed. All of them together could take up hundreds of megabytes.
struct ImageAnimation: Sendable {
    /// Where a format keeps its frames. Formats without these values, such as TIFF, contain pages and no animation.
    private struct Format {
        let dictionary: CFString
        let frames: CFString
        let loopCount: CFString
        let delay: CFString
        let exactDelay: CFString
    }

    // MARK: - Public Properties
    /// The class is not declared as `Sendable`. Only ``ImageDecoder`` uses it, which is an actor.
    nonisolated(unsafe) let source: CGImageSource

    /// The longest side of the first frame.
    let pixelLength: Int

    /// The size of the file, which stays in memory.
    let byteCount: Int

    /// How long every frame is visible, in seconds.
    let durations: [TimeInterval]

    /// How often the frames are shown, or `nil` if they never end.
    let loopCount: Int?

    // MARK: - Private Properties
    /// A frame can take up less than 20 bytes in a file, but much more than that as soon as its properties are read.
    private static let maximumFrameCount = 10000

    private static var formats: [Format] {
        [
            Format(
                dictionary: kCGImagePropertyGIFDictionary,
                frames: kCGImagePropertyGIFFrameInfoArray,
                loopCount: kCGImagePropertyGIFLoopCount,
                delay: kCGImagePropertyGIFDelayTime,
                exactDelay: kCGImagePropertyGIFUnclampedDelayTime,
            ),
            Format(
                dictionary: kCGImagePropertyPNGDictionary,
                frames: kCGImagePropertyAPNGFrameInfoArray,
                loopCount: kCGImagePropertyAPNGLoopCount,
                delay: kCGImagePropertyAPNGDelayTime,
                exactDelay: kCGImagePropertyAPNGUnclampedDelayTime,
            ),
            Format(
                dictionary: kCGImagePropertyWebPDictionary,
                frames: kCGImagePropertyWebPFrameInfoArray,
                loopCount: kCGImagePropertyWebPLoopCount,
                delay: kCGImagePropertyWebPDelayTime,
                exactDelay: kCGImagePropertyWebPUnclampedDelayTime,
            ),
            Format(
                dictionary: kCGImagePropertyHEICSDictionary,
                frames: kCGImagePropertyHEICSFrameInfoArray,
                loopCount: kCGImagePropertyHEICSLoopCount,
                delay: kCGImagePropertyHEICSDelayTime,
                exactDelay: kCGImagePropertyHEICSUnclampedDelayTime,
            ),
            // There are no constants for the values of AVIF, but they have the same names as those of HEIC.
            Format(
                dictionary: kCGImagePropertyAVISDictionary,
                frames: kCGImagePropertyHEICSFrameInfoArray,
                loopCount: kCGImagePropertyHEICSLoopCount,
                delay: kCGImagePropertyHEICSDelayTime,
                exactDelay: kCGImagePropertyHEICSUnclampedDelayTime,
            ),
        ]
    }

    // MARK: - Initializers
    /// - Returns: `nil` if the image does not move.
    init?(_ source: CGImageSource, pixelLength: Int, byteCount: Int) {
        let count = CGImageSourceGetCount(source)
        guard count > 1, count <= Self.maximumFrameCount,
              let properties = CGImageSourceCopyProperties(source, nil) as? [CFString: Any]
        else { return nil }
        for format in Self.formats {
            guard let values = properties[format.dictionary] as? [CFString: Any],
                  let frames = values[format.frames] as? [[CFString: Any]], frames.count == count else { continue }
            self.source = source
            self.pixelLength = pixelLength
            self.byteCount = byteCount
            self.durations = frames.enumerated().map { index, values in
                Self.duration(Self.delay(of: index, listedAs: values, in: source, format: format))
            }
            // 0 stands for an animation without an end.
            let loopCount = values[format.loopCount] as? Int ?? 1
            self.loopCount = loopCount > 0 ? loopCount : nil
            return
        }
        return nil
    }

    // MARK: - Methods
    /// The list of a PNG file contains no value below 50 milliseconds. Only the properties of the frame itself have the exact
    /// one, and reading them for all frames takes a hundred times as long.
    private static func delay(
        of index: Int,
        listedAs values: [CFString: Any],
        in source: CGImageSource,
        format: Format,
    ) -> TimeInterval? {
        if let delay = values[format.exactDelay] as? TimeInterval { return delay }
        let delay = values[format.delay] as? TimeInterval
        if let delay, delay > 0.051 { return delay }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        return (properties?[format.dictionary] as? [CFString: Any])?[format.exactDelay] as? TimeInterval ?? delay
    }

    /// Many files ask for no delay at all, because the first browsers were slower than that. Today, all of them wait for 100
    /// milliseconds instead.
    private static func duration(_ delay: TimeInterval?) -> TimeInterval {
        guard let delay, delay.isFinite, delay >= 0.011 else { return 0.1 }
        return delay
    }

    /// - Parameter step: The number of frames that were shown before, over all repetitions.
    func duration(at step: Int) -> TimeInterval {
        durations[step % durations.count]
    }

    /// Returns the step after another one, or `nil` at the end.
    func step(after step: Int) -> Int? {
        let next = step + 1
        guard let loopCount else { return next % durations.count }
        return next / durations.count < loopCount ? next : nil
    }
}
