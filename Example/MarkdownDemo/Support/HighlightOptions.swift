import MarkdownRenderer
import SwiftUI

enum HighlightColor: String, CaseIterable {
    case yellow = "Yellow"
    case green = "Green"
    case pink = "Pink"

    /// Light enough for black text in every appearance.
    var value: Color {
        switch self {
        case .yellow: Color(red: 1, green: 0.8, blue: 0)
        case .green: Color(red: 0.45, green: 0.87, blue: 0.45)
        case .pink: Color(red: 1, green: 0.6, blue: 0.78)
        }
    }
}

enum HighlightShape: String, CaseIterable {
    case rounded = "Rounded"
    case capsule = "Capsule"
    case underline = "Underline"

    /// The current match has to stand out between the others.
    func appearance(_ color: HighlightColor, isCurrent: Bool) -> MarkdownHighlightAppearance {
        let background = color.value.opacity(isCurrent ? 1 : 0.35)
        let textColor: Color? = isCurrent ? .black : nil
        return switch self {
        case .rounded where color == .yellow:
            // What the library offers for this purpose.
            isCurrent ? .prominent : .automatic
        case .rounded:
            MarkdownHighlightAppearance(background: background, textColor: textColor)
        case .capsule:
            MarkdownHighlightAppearance(background: background, textColor: textColor, shape: .capsule)
        case .underline:
            // The text is next to the shape and not on it, so it keeps its color.
            MarkdownHighlightAppearance(background: background, shape: Underline(thickness: isCurrent ? 4 : 2))
        }
    }
}

/// A line below the text. Every `Shape` can be used for a highlight.
struct Underline: Shape {
    var thickness: CGFloat

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.maxY - thickness, width: rect.width, height: thickness))
    }
}
