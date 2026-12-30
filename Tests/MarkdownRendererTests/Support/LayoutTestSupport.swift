#if !os(watchOS)
import CoreGraphics
import Foundation
import ImageIO
import MarkdownRendererCore
import SwiftUI
import UniformTypeIdentifiers
@testable import MarkdownRenderer

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

enum TestAppearance: Sendable {
    case light
    case dark

    @MainActor
    func perform(_ body: () -> Void) {
        #if canImport(UIKit)
        UITraitCollection(userInterfaceStyle: self == .dark ? .dark : .light).performAsCurrent(body)
        #else
        NSAppearance(named: self == .dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance(body)
        #endif
    }
}

extension DrawingEnvironment {
    static let test = DrawingEnvironment(tint: .systemBlue, displayScale: 2)
}

/// A drawing whose pixels can be examined.
struct TestImage {
    // MARK: - Public Properties
    let width: Int
    let height: Int
    let scale: CGFloat
    let pixels: [UInt8]
    let cgImage: CGImage?

    var inkBounds: CGRect {
        bounds { _, _, _, alpha in alpha > 60 }
    }

    // MARK: - Initializers
    @MainActor
    init(
        size: CGSize,
        scale: CGFloat = 2,
        appearance: TestAppearance = .light,
        background: CGColor? = nil,
        draw: (CGContext) -> Void,
    ) {
        let width = max(1, Int((size.width * scale).rounded(.up)))
        let height = max(1, Int((size.height * scale).rounded(.up)))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        var image: CGImage?
        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            ) else { return }
            if let background {
                context.setFillColor(background)
                context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            }
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: scale, y: -scale)
            appearance.perform { draw(context) }
            image = context.makeImage()
        }
        self.width = width
        self.height = height
        self.scale = scale
        self.pixels = pixels
        self.cgImage = image
    }

    // MARK: - Methods
    /// The smallest area that contains all pixels for which the closure returns `true`, in points.
    func bounds(where matches: (_ red: UInt8, _ green: UInt8, _ blue: UInt8, _ alpha: UInt8) -> Bool) -> CGRect {
        var bounds = CGRect.null
        for y in 0 ..< height {
            for x in 0 ..< width {
                let offset = (y * width + x) * 4
                guard matches(pixels[offset], pixels[offset + 1], pixels[offset + 2], pixels[offset + 3]) else { continue }
                bounds = bounds.union(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        return bounds.applying(CGAffineTransform(scaleX: 1 / scale, y: 1 / scale))
    }

    func write(to url: URL) {
        guard let cgImage,
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return }
        CGImageDestinationAddImage(destination, cgImage, nil)
        CGImageDestinationFinalize(destination)
    }
}

extension LayoutRequest {
    /// - Parameter style: By default, all platforms use the same font size. The body font of tvOS is much larger.
    init(
        _ source: String,
        width: CGFloat = 360,
        style: RenderStyle = RenderStyle(font: .system(size: 17)),
        attachments: AttachmentSizes = [:],
    ) {
        self.init(
            document: MarkdownDocument(parsing: source),
            width: width,
            style: style,
            attachments: attachments,
            visibleRect: CGRect(x: 0, y: 0, width: width, height: 800),
        )
    }
}

extension LayoutEngine {
    /// An engine that shares nothing with other tests.
    static func isolated() -> LayoutEngine {
        LayoutEngine(cache: LayoutCache())
    }

    func finishedLayout(_ request: LayoutRequest, reusing previous: DocumentLayout = .empty) -> DocumentLayout {
        layout(request, reusing: previous, budget: .seconds(60))
    }
}

extension LayoutDecoration.Kind {
    var isCodeBackground: Bool {
        if case .codeBackground = self { true } else { false }
    }

    var isCopyButton: Bool {
        if case .copyButton = self { true } else { false }
    }
}
#endif
