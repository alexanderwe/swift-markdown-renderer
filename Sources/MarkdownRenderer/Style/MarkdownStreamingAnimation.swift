public import SwiftUI

/// Defines how text appears that arrives while a message is streamed.
///
/// An animation describes the appearance of new text with values for every moment. It only changes how the text is drawn:
/// the layout is final at once, and the text can be selected and read by assistive technologies from the beginning.
///
/// ```swift
/// struct PopStreamingAnimation: MarkdownStreamingAnimation {
///     let duration = 0.25
///
///     func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
///         let progress = UnitCurve.easeOut.value(at: configuration.progress)
///         return .init(opacity: progress, scale: 0.8 + 0.2 * progress)
///     }
/// }
/// ```
///
/// If the user prefers reduced motion, the offset and the scale are ignored, so every animation is safe to use.
public protocol MarkdownStreamingAnimation: Sendable, Hashable {
    typealias Configuration = MarkdownStreamingAnimationConfiguration

    /// The seconds until new text has its final appearance. Use 0 to show it at once.
    var duration: TimeInterval { get }

    /// Returns the appearance of the text that arrived at the same time.
    ///
    /// It is called for every frame, so it should be fast.
    func appearance(configuration: Configuration) -> MarkdownStreamingAppearance
}

/// The properties an animation can base the appearance of new text on.
public struct MarkdownStreamingAnimationConfiguration: Sendable, Hashable {
    /// The elapsed part of the duration from 0 to 1. It is linear, use `UnitCurve` for other timings.
    public let progress: Double

    /// The height of a line of body text, for movements that fit the text size.
    public let lineHeight: CGFloat
}

/// The appearance of new text at one moment.
public struct MarkdownStreamingAppearance: Sendable, Hashable {
    /// The final appearance.
    public static let identity = MarkdownStreamingAppearance()

    public var opacity: Double

    /// The distance from the final position. More than about a third of the line height can be cut off at the edges.
    public var offset: CGSize

    /// The size of the text relative to its center in each line.
    public var scale: CGFloat

    public init(opacity: Double = 1, offset: CGSize = .zero, scale: CGFloat = 1) {
        self.opacity = opacity
        self.offset = offset
        self.scale = scale
    }
}

/// Shows new text at once.
public struct IdentityMarkdownStreamingAnimation: MarkdownStreamingAnimation {
    public let duration: TimeInterval = 0

    public init() {}

    public func appearance(configuration _: Configuration) -> MarkdownStreamingAppearance {
        .identity
    }
}

/// Fades new text in.
public struct FadeMarkdownStreamingAnimation: MarkdownStreamingAnimation {
    public let duration: TimeInterval

    public init(duration: TimeInterval = 0.35) {
        self.duration = duration
    }

    public func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
        MarkdownStreamingAppearance(opacity: UnitCurve.easeOut.value(at: configuration.progress))
    }
}

/// Fades new text in while it moves up to its position.
public struct RiseMarkdownStreamingAnimation: MarkdownStreamingAnimation {
    public let duration: TimeInterval

    public init(duration: TimeInterval = 0.35) {
        self.duration = duration
    }

    public func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
        let progress = UnitCurve.easeOut.value(at: configuration.progress)
        return MarkdownStreamingAppearance(
            opacity: progress,
            offset: CGSize(width: 0, height: (1 - progress) * configuration.lineHeight * 0.3),
        )
    }
}

extension MarkdownStreamingAnimation where Self == IdentityMarkdownStreamingAnimation {
    public static var identity: Self { Self() }
}

extension MarkdownStreamingAnimation where Self == FadeMarkdownStreamingAnimation {
    public static var fade: Self { Self() }

    public static func fade(duration: TimeInterval) -> Self {
        Self(duration: duration)
    }
}

extension MarkdownStreamingAnimation where Self == RiseMarkdownStreamingAnimation {
    public static var rise: Self { Self() }

    public static func rise(duration: TimeInterval) -> Self {
        Self(duration: duration)
    }
}
