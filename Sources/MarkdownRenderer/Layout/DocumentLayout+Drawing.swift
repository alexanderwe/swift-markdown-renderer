#if !os(watchOS)
import CoreGraphics
import CoreText
import Foundation
import MarkdownRendererCore
import SwiftUI

@MainActor
extension DocumentLayout {
    /// Draws the decorations behind the units.
    ///
    /// - Parameter reveals: The parts of the document that are still appearing.
    func drawDecorations(in context: CGContext, dirtyRect: CGRect, reveals: [Reveal] = []) {
        guard let style else { return }
        for decoration in decorations {
            guard decoration.frame.minY <= dirtyRect.maxY else { return }
            guard decoration.frame.intersects(dirtyRect) else { continue }
            var appearance = reveals.appearance(ofSegmentAt: decoration.textOffset)
            guard appearance.opacity > 0 else { continue }
            context.saveGState()
            if case .marker = decoration.kind {} else {
                // Bars and backgrounds also belong to text that is already there or arrives later.
                appearance = MarkdownStreamingAppearance(opacity: appearance.opacity)
            }
            appearance.apply(to: context, center: CGPoint(x: decoration.frame.midX, y: decoration.frame.midY))
            decoration.draw(in: context, style: style)
            context.restoreGState()
        }
    }

    /// Draws everything inside a rectangle. Content that is wider than its unit is cut off, unless it may overflow.
    func draw(in context: CGContext, dirtyRect: CGRect, environment: DrawingEnvironment) {
        drawDecorations(in: context, dirtyRect: dirtyRect, reveals: environment.reveals)
        for unit in units[unitIndices(in: dirtyRect)] {
            guard let content = unit.content else { continue }
            context.saveGState()
            if unit.isClipped {
                // Accents and slanted glyphs can extend beyond the lines.
                context.clip(to: unit.visibleFrame.insetBy(dx: 0, dy: content.drawingBounds.minY))
            }
            context.translateBy(x: unit.frame.minX - unit.contentOffset, y: unit.frame.minY)
            let visible = dirtyRect.offsetBy(dx: unit.contentOffset - unit.frame.minX, dy: -unit.frame.minY)
            let environment = environment.relative(to: unit.segment, codeColors: unit.codeColors)
            content.background(reveals: environment.reveals, displayScale: environment.displayScale).draw(in: context)
            content.draw(in: context, dirtyRect: visible, environment: environment)
            context.restoreGState()
        }
    }
}

extension LayoutDecoration {
    /// Draws the decoration at its frame into a context with a flipped coordinate system.
    @MainActor
    func draw(in context: CGContext, style: ResolvedStyle) {
        let theme = style.style.theme
        context.saveGState()
        defer { context.restoreGState() }
        switch kind {
        case let .codeLanguage(name, color):
            drawLanguage(name, color: color, style: style, in: context)
        case .copyButton:
            // Nobody could press it, for example on paper.
            break
        case let .marker(marker):
            draw(marker, color: theme.list.markerColor ?? theme.text.color, style: style, in: context)
        case .quoteBar, .codeBackground, .codeHeader, .codeSeparator, .codeBorder, .thematicBreak:
            guard let area = kind.solidArea(theme: theme) else { return }
            if let color = area.color { fill(color, path: area.path(in: frame), in: context) }
            if let border = area.border {
                let inset = border.width / 2
                let path = area.path(in: frame.insetBy(dx: inset, dy: inset), radius: area.cornerRadius - inset)
                stroke(border.color, path: path, border.width, in: context)
            }
        }
    }

    @MainActor
    private func draw(_ marker: MarkdownSegment.Marker, color: Color, style: ResolvedStyle, in context: CGContext) {
        let lineWidth = max(1, style.bodyMetrics.pointSize / 14)
        switch marker {
        case .bullet(level: 0):
            fill(color, path: CGPath(ellipseIn: frame, transform: nil), in: context)
        case .bullet(level: 1):
            stroke(
                color,
                path: CGPath(ellipseIn: frame.insetBy(dx: lineWidth / 2, dy: lineWidth / 2), transform: nil),
                lineWidth,
                in: context,
            )
        case .bullet:
            fill(
                color,
                path: CGPath(rect: frame.insetBy(dx: frame.width * 0.08, dy: frame.width * 0.08), transform: nil),
                in: context,
            )
        case let .number(number):
            draw("\(number).", color: color, style: style, in: context)
        case let .checkbox(state):
            let radius = frame.width * 0.25
            guard state == .checked else {
                let path = CGPath(
                    roundedRect: frame.insetBy(dx: lineWidth / 2, dy: lineWidth / 2),
                    cornerWidth: radius,
                    cornerHeight: radius,
                    transform: nil,
                )
                stroke(color, path: path, lineWidth, in: context)
                return
            }
            // The check mark is cut out, so it has the right color on every background.
            let checkMark = CGMutablePath()
            checkMark.move(to: CGPoint(x: frame.minX + frame.width * 0.27, y: frame.minY + frame.height * 0.53))
            checkMark.addLine(to: CGPoint(x: frame.minX + frame.width * 0.43, y: frame.minY + frame.height * 0.69))
            checkMark.addLine(to: CGPoint(x: frame.minX + frame.width * 0.74, y: frame.minY + frame.height * 0.33))
            context.beginTransparencyLayer(in: frame, auxiliaryInfo: nil)
            fill(color, path: roundedPath(radius: radius), in: context)
            context.setBlendMode(.clear)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            stroke(.black, path: checkMark, lineWidth * 1.4, in: context)
            context.endTransparencyLayer()
        }
    }

    @MainActor
    private func draw(_ text: String, color: Color, style: ResolvedStyle, in context: CGContext) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.baseWritingDirection = isRightToLeft ? .rightToLeft : .leftToRight
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .font: style.font(for: TextTraits()).font.platformFont,
            .foregroundColor: PlatformColor(color),
            .paragraphStyle: paragraph,
        ]))
        // The marker ends next to the text, so the dots of all numbers are aligned.
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(
            x: isRightToLeft ? frame.minX : frame.maxX - width,
            y: frame.minY + style.bodyMetrics.ascent,
        )
        CTLineDraw(line, context)
    }

    @MainActor
    private func drawLanguage(_ name: String, color: Color, style: ResolvedStyle, in context: CGContext) {
        let font = CodeBlockMetrics.headerFont(for: style.style)
        let attributes: [NSAttributedString.Key: Any] = [.font: font.platformFont, .foregroundColor: PlatformColor(color)]
        var line = CTLineCreateWithAttributedString(NSAttributedString(string: name, attributes: attributes))
        if CTLineGetTypographicBounds(line, nil, nil, nil) > frame.width + 1 {
            let dots = CTLineCreateWithAttributedString(NSAttributedString(string: "\u{2026}", attributes: attributes))
            line = CTLineCreateTruncatedLine(line, frame.width, .end, dots) ?? line
        }
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(x: frame.minX, y: frame.midY + (font.ascent - font.descent) / 2)
        CTLineDraw(line, context)
    }

    private func roundedPath(radius: CGFloat) -> CGPath {
        let radius = min(radius, frame.width / 2, frame.height / 2)
        return CGPath(roundedRect: frame, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    private func fill(_ color: Color, path: CGPath, in context: CGContext) {
        context.setFillColor(PlatformColor(color).cgColor)
        context.addPath(path)
        context.fillPath()
    }

    private func stroke(_ color: Color, path: CGPath, _ lineWidth: CGFloat, in context: CGContext) {
        context.setStrokeColor(PlatformColor(color).cgColor)
        context.setLineWidth(lineWidth)
        context.addPath(path)
        context.strokePath()
    }
}
#endif
