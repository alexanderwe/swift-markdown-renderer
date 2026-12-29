public import SwiftUI

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// The colors for the parts of the code in a code block.
///
/// `nil` stands for the color of the code around it. The default colors fit to a light and to a dark background, and are stronger
/// with increased contrast.
///
/// ```swift
/// var theme = MarkdownTheme()
/// theme.codeBlock.syntaxColors.keyword = .pink
/// ```
///
/// They only have an effect if there is a ``MarkdownSyntaxHighlighter``, which is the case with the package trait
/// `SyntaxHighlighting`.
public struct MarkdownSyntaxColors: Sendable, Hashable {
    // MARK: - Public Properties
    /// The colors of the library.
    public static let standard = MarkdownSyntaxColors()

    /// No colors at all, as a start for a few of your own.
    public static let plain: MarkdownSyntaxColors = {
        var colors = MarkdownSyntaxColors()
        for kind in MarkdownSyntaxToken.Kind.allCases {
            colors[kind] = nil
        }
        return colors
    }()

    public var attribute: Color? = .syntaxAttribute
    public var comment: Color? = .syntaxComment
    public var constant: Color? = .syntaxNumber
    public var deleted: Color? = .syntaxDeleted
    public var escape: Color? = .syntaxEscape
    public var function: Color? = .syntaxFunction
    public var inserted: Color? = .syntaxInserted
    public var keyword: Color? = .syntaxKeyword
    public var number: Color? = .syntaxNumber
    public var property: Color? = .syntaxProperty
    public var string: Color? = .syntaxString
    public var tag: Color? = .syntaxKeyword
    public var type: Color? = .syntaxType

    // MARK: - Initializers
    public init() {}

    // MARK: - Methods
    public subscript(kind: MarkdownSyntaxToken.Kind) -> Color? {
        get { self[keyPath: Self.keyPath(for: kind)] }
        set { self[keyPath: Self.keyPath(for: kind)] = newValue }
    }

    private static func keyPath(for kind: MarkdownSyntaxToken.Kind) -> WritableKeyPath<Self, Color?> {
        switch kind {
        case .attribute: \.attribute
        case .comment: \.comment
        case .constant: \.constant
        case .deleted: \.deleted
        case .escape: \.escape
        case .function: \.function
        case .inserted: \.inserted
        case .keyword: \.keyword
        case .number: \.number
        case .property: \.property
        case .string: \.string
        case .tag: \.tag
        case .type: \.type
        }
    }
}

/// The contrast to the default background of code blocks is at least 4.5 to 1, and 7 to 1 with increased contrast.
extension Color {
    // MARK: - Private Properties
    fileprivate static let syntaxAttribute = syntax(light: 0x7A5C00, dark: 0xD9B25F, strongLight: 0x594300, strongDark: 0xF0CB7C)
    fileprivate static let syntaxComment = syntax(light: 0x5F6871, dark: 0x98A2AD, strongLight: 0x434A52, strongDark: 0xC8D0DA)
    fileprivate static let syntaxDeleted = syntax(light: 0xB4231F, dark: 0xFF8A80, strongLight: 0x8C1410, strongDark: 0xFFBDB6)
    fileprivate static let syntaxEscape = syntax(light: 0x9A4A00, dark: 0xF5A962, strongLight: 0x733600, strongDark: 0xFFC48D)
    fileprivate static let syntaxFunction = syntax(light: 0x1F5FB0, dark: 0x7DB7FF, strongLight: 0x12478A, strongDark: 0xAFD3FF)
    fileprivate static let syntaxInserted = syntax(light: 0x1B6E33, dark: 0x7FD893, strongLight: 0x0E5222, strongDark: 0xA5EBB4)
    fileprivate static let syntaxKeyword = syntax(light: 0xA3278F, dark: 0xFF8AD8, strongLight: 0x7C1469, strongDark: 0xFFB9EA)
    fileprivate static let syntaxNumber = syntax(light: 0x4B3FC4, dark: 0xB3A6FF, strongLight: 0x3426A0, strongDark: 0xD3CBFF)
    fileprivate static let syntaxProperty = syntax(light: 0x22667A, dark: 0x7CCBE0, strongLight: 0x124C5D, strongDark: 0xA3E0F0)
    fileprivate static let syntaxString = syntax(light: 0xB4231F, dark: 0xFF9088, strongLight: 0x8C1410, strongDark: 0xFFBEB9)
    fileprivate static let syntaxType = syntax(light: 0x1D6B5C, dark: 0x7ED6C1, strongLight: 0x0D5044, strongDark: 0xA3EAD9)

    // MARK: - Methods
    /// - Parameters:
    ///   - strongLight: The color for a light background with increased contrast.
    ///   - strongDark: The color for a dark background with increased contrast.
    private static func syntax(light: UInt32, dark: UInt32, strongLight: UInt32, strongDark: UInt32) -> Color {
        #if os(watchOS)
        // The background is always dark.
        Color(uiColor: PlatformColor(rgb: strongDark))
        #elseif canImport(UIKit)
        Color(uiColor: UIColor { traits in
            let isStrong = traits.accessibilityContrast == .high
            let isLight = traits.userInterfaceStyle == .light
            return PlatformColor(rgb: isLight ? (isStrong ? strongLight : light) : (isStrong ? strongDark : dark))
        })
        #else
        Color(nsColor: NSColor(name: nil) { appearance in
            let name = appearance.bestMatch(from: [
                .aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
            ])
            return switch name {
            case .darkAqua: PlatformColor(rgb: dark)
            case .accessibilityHighContrastAqua: PlatformColor(rgb: strongLight)
            case .accessibilityHighContrastDarkAqua: PlatformColor(rgb: strongDark)
            default: PlatformColor(rgb: light)
            }
        })
        #endif
    }
}

extension PlatformColor {
    fileprivate convenience init(rgb: UInt32) {
        func component(_ shift: UInt32) -> CGFloat { CGFloat((rgb >> shift) & 0xFF) / 255 }
        #if canImport(UIKit)
        self.init(red: component(16), green: component(8), blue: component(0), alpha: 1)
        #else
        self.init(srgbRed: component(16), green: component(8), blue: component(0), alpha: 1)
        #endif
    }
}
