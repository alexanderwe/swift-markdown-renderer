import os

/// Marks scenarios, updates and hitches in Instruments. They appear in the lane "Points of Interest".
enum Signpost {
    static let signposter = OSSignposter(subsystem: "MarkdownDemo", category: .pointsOfInterest)
    static let logger = Logger(subsystem: "MarkdownDemo", category: "Performance")
}
