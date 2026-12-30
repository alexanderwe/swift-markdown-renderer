import Foundation
import os

/// Tells developers why something is missing on screen. In the Console app, search for the subsystem `MarkdownRenderer`.
///
/// Addresses and formulas are a part of the text, which can be a private conversation. They have to be marked as `.private`, so
/// that they are only readable while a debugger is attached.
extension Logger {
    static let images = Logger(subsystem: "MarkdownRenderer", category: "images")
    static let math = Logger(subsystem: "MarkdownRenderer", category: "math")
    static let syntax = Logger(subsystem: "MarkdownRenderer", category: "syntax")
}

extension URL {
    /// The beginning of the address, because it can contain a whole image.
    var logDescription: String { String(absoluteString.prefix(200)) }
}
