#if !os(watchOS)
import CoreGraphics
import MarkdownRendererCore
import QuartzCore
import SwiftUI

extension CodeBlockMetrics {
    /// Everything behind and above the code, relative to the top leading corner of the block.
    ///
    /// - Parameter block: The block that a button can copy, or `nil` if there is no code in it yet.
    func decorations(size: CGSize, copying block: MarkdownBlock.ID?) -> [(kind: LayoutDecoration.Kind, frame: CGRect)] {
        var result: [(kind: LayoutDecoration.Kind, frame: CGRect)] = []
        let bounds = CGRect(origin: .zero, size: size)
        let radius = appearance.cornerRadius
        if let background = appearance.background {
            result.append((.codeBackground(background, cornerRadius: radius), bounds))
        }
        if let border = appearance.border {
            result.append((.codeBorder(border, cornerRadius: radius), bounds))
        }
        guard let header else { return result }

        let height = header.height
        if let background = header.appearance.background {
            let frame = CGRect(x: 0, y: 0, width: size.width, height: height)
            result.append((.codeHeader(background, cornerRadius: radius), frame))
        }
        if let line = header.appearance.separator {
            result.append((
                .codeSeparator(line.color),
                CGRect(x: 0, y: height - line.width, width: size.width, height: line.width),
            ))
        }
        if let language = header.language {
            let available = size.width - header.padding.leading - max(header.buttonWidth, header.padding.trailing)
            let width = max(0, min(header.languageWidth, available))
            result.append((
                .codeLanguage(language, header.appearance.color),
                CGRect(x: header.padding.leading, y: 0, width: width, height: height),
            ))
        }
        if header.buttonWidth > 0, let block {
            result.append((
                .copyButton(block, header.appearance.color),
                CGRect(x: size.width - header.buttonWidth, y: 0, width: header.buttonWidth, height: height),
            ))
        }
        return result
    }
}

extension LayoutDecoration.Kind {
    /// The order of decorations that lie above each other.
    var level: Int {
        switch self {
        case .quoteBar, .codeBackground, .marker, .thematicBreak: 0
        case .codeHeader: 1
        case .codeSeparator: 2
        case .codeBorder: 3
        case .codeLanguage, .copyButton: 4
        }
    }

    /// Whether a view is shown instead of the decoration.
    var isView: Bool {
        if case .copyButton = self { true } else { false }
    }

    /// Whether the decoration consists of text or small shapes, and not of an area with a single color.
    var needsPixels: Bool {
        switch self {
        case .marker, .codeLanguage: true
        case .quoteBar, .codeBackground, .codeHeader, .codeSeparator, .codeBorder, .copyButton, .thematicBreak: false
        }
    }
}

/// An area with a single color. Layers can show it without any pixels, whatever its size is.
struct DecorationArea {
    // MARK: - Public Properties
    var color: Color?
    var cornerRadius: CGFloat = 0
    var isRoundedAtBottom = true
    var border: MarkdownStroke?

    var maskedCorners: CACornerMask {
        let top: CACornerMask = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        return isRoundedAtBottom ? top.union([.layerMinXMaxYCorner, .layerMaxXMaxYCorner]) : top
    }

    // MARK: - Methods
    func path(in rect: CGRect, radius: CGFloat? = nil) -> CGPath {
        let radius = max(0, min(radius ?? cornerRadius, rect.width / 2, isRoundedAtBottom ? rect.height / 2 : rect.height))
        guard !isRoundedAtBottom else {
            return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addArc(
            tangent1End: CGPoint(x: rect.minX, y: rect.minY),
            tangent2End: CGPoint(x: rect.maxX, y: rect.minY),
            radius: radius,
        )
        path.addArc(
            tangent1End: CGPoint(x: rect.maxX, y: rect.minY),
            tangent2End: CGPoint(x: rect.maxX, y: rect.maxY),
            radius: radius,
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

extension LayoutDecoration.Kind {
    /// The area to fill, or `nil` for a decoration that consists of something else.
    func solidArea(theme: MarkdownTheme) -> DecorationArea? {
        switch self {
        case .quoteBar: DecorationArea(color: theme.blockQuote.barColor, cornerRadius: .infinity)
        case .thematicBreak: DecorationArea(color: theme.thematicBreak.color)
        case let .codeBackground(color, radius): DecorationArea(color: color, cornerRadius: radius)
        case let .codeHeader(color, radius): DecorationArea(color: color, cornerRadius: radius, isRoundedAtBottom: false)
        case let .codeSeparator(color): DecorationArea(color: color)
        case let .codeBorder(line, radius): DecorationArea(cornerRadius: radius, border: line)
        case .marker, .codeLanguage, .copyButton: nil
        }
    }
}
#endif
