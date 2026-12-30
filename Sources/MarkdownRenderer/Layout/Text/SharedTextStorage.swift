#if !os(watchOS)
import Foundation

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// A text that never changes, so TextKit can use the same copy of it again and again.
///
/// While TextKit lays out a paragraph, it asks for a copy of the whole text for every attachment, and keeps it. With 2,000
/// formulas in a message, a normal text storage needs 650 MB for that and blocks the main thread for a second.
final class SharedTextStorage: NSTextStorage {
    // MARK: - Public Properties
    override var string: String { sharedString }

    // MARK: - Private Properties
    private let text: NSAttributedString
    private let sharedString: String

    // MARK: - Initializers
    init(sharing string: NSAttributedString) {
        text = NSAttributedString(attributedString: string)
        sharedString = text.string
        super.init()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    #if canImport(AppKit)
    @available(*, unavailable)
    required init?(pasteboardPropertyList _: Any, ofType _: NSPasteboard.PasteboardType) {
        nil
    }
    #endif

    // MARK: - Methods
    override func attributedSubstring(from range: NSRange) -> NSAttributedString {
        range == NSRange(location: 0, length: text.length) ? text : text.attributedSubstring(from: range)
    }

    override func attributes(at location: Int, effectiveRange range: NSRangePointer?) -> [NSAttributedString.Key: Any] {
        text.attributes(at: location, effectiveRange: range)
    }

    // A subclass has to implement the next two, but nobody edits a text that was laid out.
    override func replaceCharacters(in _: NSRange, with _: String) {}
    override func setAttributes(_: [NSAttributedString.Key: Any]?, range _: NSRange) {}
}
#endif
