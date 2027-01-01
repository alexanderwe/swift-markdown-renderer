import Foundation
import os

/// Tells developers why something is missing on screen. In the Console app, search for the subsystem `MarkdownRenderer`.
///
/// Addresses and formulas are a part of the text, which can be a private conversation. They have to be marked as `.private`, so
/// that they are only readable while a debugger is attached. That also applies to parts of an address, such as its scheme. Log
/// a `URL` itself and not its `absoluteString`, because its description shortens an address that contains a whole image.
extension Logger {
    static let images = Logger(subsystem: "MarkdownRenderer", category: "images")
    static let links = Logger(subsystem: "MarkdownRenderer", category: "links")
    static let math = Logger(subsystem: "MarkdownRenderer", category: "math")
    static let syntax = Logger(subsystem: "MarkdownRenderer", category: "syntax")
}

/// Tells developers that something is off until the app allows it, because it looks like a bug otherwise.
///
/// Once is enough, even if the app does not allow it on purpose.
@MainActor
enum Hint: Hashable {
    case images
    case links

    // MARK: - Public Properties
    var isShown: Bool { Self.shownHints.contains(self) }

    // MARK: - Private Properties
    private static var shownHints: Set<Self> = []

    // MARK: - Methods
    func show() {
        guard Self.shownHints.insert(self).inserted else { return }
        switch self {
        case .images:
            Logger.images.notice("""
            There is no image loader, so you see the alternative text of images. To show them, use markdownImageLoader(.remote) \
            or markdownImageLoader(.embedded) in SwiftUI, or set the imageLoader of the text view.
            """)
        case .links:
            Logger.links.notice("""
            Links do not open until the app allows it. Use markdownAllowsOpeningLinks() in SwiftUI, or implement \
            markdownTextView(_:shouldOpen:) in the delegate of the text view.
            """)
        }
    }
}
