#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import Foundation
@preconcurrency import SwiftMath
import Synchronization

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Turns formulas into image masks with SwiftMath.
///
/// SwiftMath shares fonts and tables between threads without protecting all of them, so only one formula is laid out at
/// the same time.
enum FormulaTypesetter {
    /// SwiftMath is in use or has to load a font, so the formula has to be rendered in the background.
    struct Busy: Error {}

    private static let loadedFonts = Mutex<Set<SwiftMathRenderer.Font>>([])

    /// Reads the font files in the background, which takes too long for the main thread.
    static func prepareSoon(_ font: SwiftMathRenderer.Font) {
        guard loadedFonts.withLockIfAvailable({ !$0.contains(font) }) ?? true else { return }
        Task.detached(priority: .userInitiated) {
            loadedFonts.withLock { load(font, into: &$0) }
        }
    }

    static func render(
        _ latex: String,
        font: SwiftMathRenderer.Font,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage {
        try loadedFonts.withLock { fonts throws(MarkdownMathError) in
            load(font, into: &fonts)
            return try image(of: latex, font: font, configuration: configuration)
        }
    }

    /// Never waits for another formula, so that the main thread can call it.
    static func renderIfReady(
        _ latex: String,
        font: SwiftMathRenderer.Font,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage {
        let image = try loadedFonts.withLockIfAvailable { fonts throws(MarkdownMathError) -> MarkdownMathImage? in
            guard fonts.contains(font) else { return nil }
            return try image(of: latex, font: font, configuration: configuration)
        }
        guard let image = image ?? nil else { throw .renderingFailed(Busy()) }
        return image
    }

    private static func image(
        of latex: String,
        font: SwiftMathRenderer.Font,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage {
        var result: Result<MarkdownMathImage, MarkdownMathError>?
        let hasFinished = LargeStack.run {
            result = Result { () throws(MarkdownMathError) in
                let latex = try LaTeXTranslator.translate(latex, style: configuration.style)
                try FormulaNesting.check(latex)
                return try FormulaBitmap(latex, font: font, configuration: configuration).mask()
            }
        }
        guard hasFinished, let result else { throw .renderingFailed(POSIXError(.EAGAIN)) }
        return try result.get()
    }

    private static func load(_ font: SwiftMathRenderer.Font, into fonts: inout Set<SwiftMathRenderer.Font>) {
        guard fonts.insert(font).inserted else { return }
        // Fractions and limits in a line of text are as small as in LaTeX, so that the line hardly gets higher.
        MTLayoutConventions.current = .tex
        // The tables are created when a formula needs them first. This one uses all of them.
        let configuration = MarkdownMathConfiguration(style: .inline, fontSize: 17, displayScale: 2)
        _ = try? image(of: #"\frac{\sqrt{x}}{2} \times α"#, font: font, configuration: configuration)
    }
}

/// The opacity of all pixels of a formula, with some space around it because glyphs can extend beyond their box.
private struct FormulaBitmap {
    /// Layers cannot be larger than this in one direction.
    private static let maximumLength = 16384
    private static let maximumPixelCount = 16 << 20

    private let context: CGContext
    /// The distance from the baseline to the bottom edge in pixels.
    private let descent: CGFloat
    /// The number of pixels to keep on the left and right of the formula.
    private let bearing: Int
    private let scale: CGFloat

    init(
        _ latex: String,
        font: SwiftMathRenderer.Font,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) {
        let scale = configuration.displayScale
        let rasterScale = Self.rasterScale(for: scale)
        let fontSize = configuration.fontSize * scale / rasterScale
        var formula = MathImage(
            latex: latex,
            fontSize: fontSize,
            textColor: .black,
            labelMode: configuration.style == .display ? .display : .text,
            textAlignment: .left,
        )
        formula.font = font.mathFont
        let margin = (fontSize / 3).rounded(.up)
        #if canImport(UIKit)
        try Self.checkSize(of: formula, margin: margin, scale: rasterScale)
        #endif
        formula.contentInsets = MTEdgeInsets(top: margin, left: margin, bottom: margin, right: margin)

        let (image, layout) = try formula.image()
        let (width, height) = try Self.pixels(image.size, scale: rasterScale)
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue,
        ) else { throw .renderingFailed(CocoaError(.featureUnsupported)) }
        Self.draw(image, in: context, scale: rasterScale)

        self.context = context
        self.scale = scale
        self.bearing = Int((fontSize * rasterScale / 20).rounded(.up))
        // SwiftMath centers a formula vertically and treats a flat one as if it was half as high as the font.
        let contentHeight = max(layout.ascent + layout.descent, fontSize / 2)
        self.descent = ((image.size.height - contentHeight) / 2 + layout.descent) * rasterScale
    }

    private static func pixels(_ size: CGSize, scale: CGFloat) throws(MarkdownMathError) -> (width: Int, height: Int) {
        let (width, height) = ((size.width * scale).rounded(.up), (size.height * scale).rounded(.up))
        guard width >= 1, height >= 1 else { throw .invalidFormula(reason: "The formula is empty.") }
        guard width <= CGFloat(maximumLength), height <= CGFloat(maximumLength),
              width * height <= CGFloat(maximumPixelCount)
        else { throw .invalidFormula(reason: "The formula is too large.") }
        return (Int(width), Int(height))
    }

    #if canImport(UIKit)
    /// SwiftMath always creates bitmaps with the scale of the main screen.
    private static func rasterScale(for _: CGFloat) -> CGFloat {
        UIGraphicsImageRendererFormat.default().scale
    }

    private static func draw(_ image: UIImage, in context: CGContext, scale _: CGFloat) {
        guard let image = image.cgImage else { return }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }

    /// SwiftMath creates a bitmap of any size, and only tells the size afterwards.
    ///
    /// Negative insets make the bitmap small enough to find out the height first and then the width.
    private static func checkSize(of formula: MathImage, margin: CGFloat, scale: CGFloat) throws(MarkdownMathError) {
        var formula = formula
        formula.contentInsets.right = -.greatestFiniteMagnitude
        let layout = try formula.image().layout
        let height = layout.ascent + layout.descent
        formula.contentInsets = UIEdgeInsets(top: 1 - height, left: margin, bottom: 0, right: margin)
        let width = try formula.image().image.size.width
        _ = try pixels(CGSize(width: width, height: height + 2 * margin), scale: scale)
    }
    #else
    private static func rasterScale(for displayScale: CGFloat) -> CGFloat {
        displayScale
    }

    private static func draw(_ image: NSImage, in context: CGContext, scale: CGFloat) {
        context.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        // The image itself would create another bitmap first, which fails for a context without colors.
        image.representations.first?.draw()
        NSGraphicsContext.restoreGraphicsState()
    }
    #endif

    /// Cuts off the empty space around the formula.
    func mask() throws(MarkdownMathError) -> MarkdownMathImage {
        let (width, height) = (context.width, context.height)
        guard let data = context.data else { throw .renderingFailed(CocoaError(.featureUnsupported)) }
        let pixels = UnsafeRawBufferPointer(start: data, count: width * height)
        func isEmpty(row: Int) -> Bool {
            pixels[row * width ..< (row + 1) * width].allSatisfy { $0 == 0 }
        }
        guard let top = (0 ..< height).first(where: { !isEmpty(row: $0) }),
              let bottom = (0 ..< height).last(where: { !isEmpty(row: $0) })
        else { throw .invalidFormula(reason: "The formula is empty.") }
        func isEmpty(column: Int) -> Bool {
            (top ... bottom).allSatisfy { pixels[$0 * width + column] == 0 }
        }
        let left = max(0, ((0 ..< width).first { !isEmpty(column: $0) } ?? 0) - bearing)
        let right = min(width, ((0 ..< width).last { !isEmpty(column: $0) } ?? width - 1) + 1 + bearing)

        var opacity = Data(capacity: (right - left) * (bottom + 1 - top))
        for row in top ... bottom {
            opacity.append(contentsOf: pixels[row * width + left ..< row * width + right])
        }
        guard let provider = CGDataProvider(data: opacity as CFData),
              let mask = CGImage(
                  maskWidth: right - left,
                  height: bottom + 1 - top,
                  bitsPerComponent: 8,
                  bitsPerPixel: 8,
                  bytesPerRow: right - left,
                  provider: provider,
                  // Usually, 0 is opaque in a mask.
                  decode: [1, 0],
                  shouldInterpolate: true,
              )
        else { throw .renderingFailed(CocoaError(.featureUnsupported)) }
        return MarkdownMathImage(
            mask: mask,
            size: CGSize(width: CGFloat(mask.width) / scale, height: CGFloat(mask.height) / scale),
            descent: (descent - CGFloat(height - 1 - bottom)) / scale,
        )
    }
}

extension MathImage {
    fileprivate func image() throws(MarkdownMathError) -> (image: MTImage, layout: LayoutInfo) {
        var formula = self
        let (error, image, layout) = formula.asImage()
        guard let image, let layout else {
            throw .invalidFormula(reason: error?.localizedDescription ?? "The formula cannot be displayed.")
        }
        return (image, layout)
    }
}

extension SwiftMathRenderer.Font {
    fileprivate var mathFont: MathFont {
        switch self {
        case .latinModern: .latinModernFont
        case .xits: .xitsFont
        case .termes: .termesFont
        case .asana: .asanaFont
        case .garamond: .garamondFont
        case .libertinus: .libertinusFont
        case .euler: .eulerFont
        case .kpLight: .kpMathLightFont
        case .kpSans: .kpMathSansFont
        case .firaSans: .firaFont
        case .leteSans: .leteSansFont
        case .notoSans: .notoSansFont
        }
    }
}
#endif
