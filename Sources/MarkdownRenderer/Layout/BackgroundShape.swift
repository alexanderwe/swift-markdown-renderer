#if !os(watchOS)
import CoreGraphics
import Foundation

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// An area with a single color behind the text of a unit, such as the cells of a table and the lines between them.
struct BackgroundShape {
    enum Kind {
        case area
        case line
    }

    var kind = Kind.area
    var color: PlatformColor
    var path: CGPath
    var opacity: Double = 1
}

@MainActor
extension UnitContent {
    func background(reveals _: [Reveal], displayScale _: CGFloat) -> [BackgroundShape] { [] }
}

@MainActor
extension [BackgroundShape] {
    func draw(in context: CGContext) {
        for shape in self {
            context.saveGState()
            context.setAlpha(shape.opacity)
            context.setFillColor(shape.color.cgColor)
            context.addPath(shape.path)
            context.fillPath(using: .evenOdd)
            context.restoreGState()
        }
    }
}
#endif
