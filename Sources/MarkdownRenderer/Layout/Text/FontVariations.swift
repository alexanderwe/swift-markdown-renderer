import CoreGraphics
import CoreText
import SwiftUI

/// A font together with the effects that replace missing faces.
struct VariedFont: Sendable {
    var font: ResolvedFont
    /// The family has no bold face, so the glyphs have to be drawn with an additional outline.
    var needsOutline = false
}

extension ResolvedFont {
    // MARK: - Public Properties
    var lineHeight: CGFloat {
        CTFontGetAscent(ctFont) + CTFontGetDescent(ctFont) + CTFontGetLeading(ctFont)
    }

    var ascent: CGFloat { CTFontGetAscent(ctFont) }
    var descent: CGFloat { CTFontGetDescent(ctFont) }

    // MARK: - Private Properties
    private var symbolicTraits: CTFontSymbolicTraits { CTFontGetSymbolicTraits(ctFont) }

    private var weight: CGFloat {
        let traits = CTFontCopyTraits(ctFont) as NSDictionary
        return traits[kCTFontWeightTrait] as? CGFloat ?? 0
    }

    // MARK: - Methods
    /// Returns the closest face of the same family.
    ///
    /// System fonts keep their design. Custom fonts are looked up by family, because their descriptor names one exact face.
    func withWeight(_ weight: CGFloat, size: CGFloat) -> ResolvedFont {
        let traits = [kCTFontTraitsAttribute: [kCTFontWeightTrait: weight]] as CFDictionary
        let descriptor = CTFontDescriptorCreateCopyWithAttributes(CTFontCopyFontDescriptor(ctFont), traits)
        let candidate = ResolvedFont(ctFont: CTFontCreateWithFontDescriptor(descriptor, size, nil))
        guard abs(candidate.weight - weight) > 0.01 else { return candidate }

        let family = [
            kCTFontFamilyNameAttribute: CTFontCopyFamilyName(ctFont),
            kCTFontTraitsAttribute: [kCTFontWeightTrait: weight],
        ] as CFDictionary
        let member = ResolvedFont(ctFont: CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(family), size, nil))
        return abs(member.weight - weight) < abs(candidate.weight - weight) ? member : candidate
    }

    /// Returns the same face of the system font in another design.
    func withDesign(_ design: Font.Design) -> ResolvedFont {
        let systemDesign: PlatformFontDescriptor.SystemDesign =
            switch design {
            case .serif: .serif
            case .rounded: .rounded
            case .monospaced: .monospaced
            default: .default
            }
        guard let descriptor = platformFont.fontDescriptor.withDesign(systemDesign) else { return self }
        return ResolvedFont(ctFont: CTFontCreateWithFontDescriptor(descriptor as CTFontDescriptor, pointSize, nil))
    }

    func withSize(_ size: CGFloat) -> ResolvedFont {
        ResolvedFont(ctFont: CTFontCreateCopyWithAttributes(ctFont, size, nil, nil))
    }

    /// Adds bold and italic, and imitates them if the family has no such face.
    func varied(isBold: Bool, isItalic: Bool) -> VariedFont {
        var result = VariedFont(font: self)
        if isBold, !symbolicTraits.contains(.traitBold) {
            if let bold = withSymbolicTrait(.traitBold) {
                result.font = bold
            } else {
                result.needsOutline = true
            }
        }
        if isItalic, !symbolicTraits.contains(.traitItalic) {
            result.font = result.font.withSymbolicTrait(.traitItalic) ?? result.font.slanted()
        }
        return result
    }

    /// The width of a text on a single line.
    func width(of text: String) -> CGFloat {
        let string = NSAttributedString(
            string: text,
            attributes: [NSAttributedString.Key(kCTFontAttributeName as String): ctFont],
        )
        return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(string), nil, nil, nil)
    }

    private func withSymbolicTrait(_ trait: CTFontSymbolicTraits) -> ResolvedFont? {
        guard let font = CTFontCreateCopyWithSymbolicTraits(ctFont, 0, nil, trait, trait) else { return nil }
        return CTFontGetSymbolicTraits(font).contains(trait) ? ResolvedFont(ctFont: font) : nil
    }

    private func slanted() -> ResolvedFont {
        // 12 degrees, the usual angle of italic faces.
        var matrix = CGAffineTransform(a: 1, b: 0, c: 0.21, d: 1, tx: 0, ty: 0)
        return ResolvedFont(ctFont: CTFontCreateCopyWithAttributes(ctFont, 0, &matrix, nil))
    }
}

extension Font.Weight {
    /// The value Core Text uses for this weight.
    var coreTextValue: CGFloat {
        switch self {
        case .ultraLight: -0.8
        case .thin: -0.6
        case .light: -0.4
        case .medium: 0.23
        case .semibold: 0.3
        case .bold: 0.4
        case .heavy: 0.56
        case .black: 0.62
        default: 0
        }
    }
}
