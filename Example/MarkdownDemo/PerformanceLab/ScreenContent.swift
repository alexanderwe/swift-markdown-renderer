import SwiftUI

/// Checks whether the app really shows something.
///
/// Drawing nothing is very fast. A renderer that falls behind while scrolling, or fails to draw a long document, would
/// have the best results of all without this check.
@MainActor
enum ScreenContent {
    // MARK: - Public Properties
    /// Whether the system shows the window at all. A Mac draws nothing while its screen is locked or the window is covered.
    static var isWindowVisible: Bool {
        #if os(macOS)
        NSApp.windows.contains { $0.isVisible && $0.occlusionState.contains(.visible) }
        #else
        true
        #endif
    }

    // MARK: - Methods
    /// Returns the height of the largest empty area as a share of the window height, or `nil` without a window.
    ///
    /// This needs many milliseconds, so it must not happen during a measurement.
    static func largestGap() -> Double? {
        guard let image = snapshot() else { return nil }
        let width = image.width
        let height = image.height
        // Eight bits of gray are enough to find out whether the pixels of a row differ.
        var pixels = [UInt8](repeating: 0, count: width * height)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue,
            ) else { return false }
            // The picture has no background on macOS. Both black and white text are visible on a medium gray.
            let bounds = CGRect(x: 0, y: 0, width: width, height: height)
            context.setFillColor(gray: 0.5, alpha: 1)
            context.fill(bounds)
            context.draw(image, in: bounds)
            return true
        }
        guard isDrawn, height > 0 else { return nil }

        var largestGap = 0
        var gap = 0
        for row in 0 ..< height {
            let values = pixels[row * width ..< (row + 1) * width]
            let isEmpty = (values.max() ?? 0) - (values.min() ?? 0) < 24
            gap = isEmpty ? gap + 1 : 0
            largestGap = max(largestGap, gap)
        }
        return Double(largestGap) / Double(height)
    }

    #if canImport(UIKit)
    private static func snapshot() -> CGImage? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            // Takes what is on the screen right now, without giving the app time to finish its work.
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }.cgImage
    }
    #else
    private static func snapshot() -> CGImage? {
        guard let view = NSApp.windows.first(where: \.isVisible)?.contentView,
              let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        else { return nil }
        // This asks the views to draw again. It finds missing content, but not content that has not reached the screen yet.
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap.cgImage
    }
    #endif
}
