import SwiftUI

/// The parts of the library that have their own screen.
enum PreviewFeature: String, CaseIterable, Sendable {
    case formatting
    case selection
    case theme
    case tableStyle = "table styles"
    case links
    case images
    case platformView = "MarkdownTextView"

    var isAvailable: Bool { PreviewRenderer.availableFeatures.contains(self) }
}

/// How often the renderer reused a layout since the app was launched.
struct CacheStatistics: Sendable, Equatable {
    var hits: Int
    var misses: Int
}

/// Lets a renderer tell the Performance Lab that the visible part of a document has been drawn.
///
/// A renderer that lays out its text in the background first shows an empty view. Without this signal the lab would
/// measure how fast that empty view appears.
@MainActor
final class PreviewProbe {
    private(set) var hasContent = false

    func contentDidAppear() {
        hasContent = true
    }

    func reset() {
        hasContent = false
    }
}

extension EnvironmentValues {
    @Entry var previewProbe: PreviewProbe?
}
