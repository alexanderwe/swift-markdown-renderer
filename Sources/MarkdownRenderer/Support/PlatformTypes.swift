import CoreText
import SwiftUI

#if canImport(UIKit)
import UIKit

typealias PlatformColor = UIColor
typealias PlatformFont = UIFont
typealias PlatformFontDescriptor = UIFontDescriptor
typealias PlatformImage = UIImage
#else
import AppKit

typealias PlatformColor = NSColor
typealias PlatformFont = NSFont
typealias PlatformFontDescriptor = NSFontDescriptor
typealias PlatformImage = NSImage
#endif

/// A font that can cross isolation boundaries.
struct ResolvedFont: @unchecked Sendable, Hashable {
    /// CTFont is immutable and documented as safe to use from several threads, but not annotated as Sendable.
    let ctFont: CTFont

    var pointSize: CGFloat { CTFontGetSize(ctFont) }

    var platformFont: PlatformFont { ctFont as PlatformFont }
}
