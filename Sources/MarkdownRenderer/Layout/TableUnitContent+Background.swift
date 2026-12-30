#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI

extension TableUnitContent {
    /// The backgrounds of the cells, the lines between them and the border.
    @MainActor
    func backgroundShapes(reveals: [Reveal], displayScale: CGFloat) -> [BackgroundShape] {
        let appearance = format.appearance
        let outline = TableOutline(format: format, bounds: frame)
        // The table appears together with its first word.
        let opacity = reveals.appearance(at: 0).opacity
        var shapes: [BackgroundShape] = []
        if let background = appearance.background {
            shapes.append(BackgroundShape(color: PlatformColor(background), path: outline.outer, opacity: opacity))
        }

        var parts = ShapeCollector()
        for row in 0 ..< cells.count / max(1, format.columnCount) {
            let cells = cells[row * format.columnCount ..< (row + 1) * format.columnCount]
            // A row appears together with the line break in front of it, even if its first cells are empty.
            let opacity = reveals.appearance(at: max(0, (cells.first?.range.location ?? 0) - 1)).opacity
            for area in backgroundAreas(of: cells) {
                parts.add(outline.area(area.rect), kind: .area, color: area.color, opacity: opacity)
            }
            for line in lines(of: cells, displayScale: displayScale) {
                parts.add(outline.line(line.rect), kind: .line, color: PlatformColor(line.color), opacity: opacity)
            }
        }
        shapes += parts.shapes

        if let border = appearance.border, border.width > 0 {
            shapes.append(BackgroundShape(
                kind: .line,
                color: PlatformColor(border.color),
                path: outline.border(width: border.width),
                opacity: opacity,
            ))
        }
        return shapes
    }

    /// The areas of cells with a background. Cells next to each other with the same color are one area.
    private func backgroundAreas(of cells: ArraySlice<Cell>) -> [(rect: CGRect, color: PlatformColor)] {
        var areas: [(rect: CGRect, color: PlatformColor, column: Int)] = []
        for cell in cells {
            guard let color = format.cell(row: cell.row, column: cell.column).background else { continue }
            if let last = areas.last, last.color == color, last.column == cell.column - 1 {
                areas[areas.count - 1].rect = last.rect.union(cell.frame)
                areas[areas.count - 1].column = cell.column
            } else {
                areas.append((cell.frame, color, cell.column))
            }
        }
        return areas.map { ($0.rect, $0.color) }
    }

    /// The line above a row and the lines between its cells.
    private func lines(of cells: ArraySlice<Cell>, displayScale: CGFloat) -> [(rect: CGRect, color: Color)] {
        /// Between two pixels, a line would be blurred.
        func thickness(_ line: MarkdownStroke) -> CGFloat {
            max(1, (line.width * displayScale).rounded()) / displayScale
        }
        guard let first = cells.first else { return [] }
        var lines: [(rect: CGRect, color: Color)] = []
        var top = first.frame.minY
        if let separator = format.separator(aboveRow: first.row), separator.width > 0 {
            let row = frame.insetBy(dx: format.borderSpace, dy: 0)
            let height = thickness(separator)
            lines.append((CGRect(x: row.minX, y: top, width: row.width, height: height), separator.color))
            // Lines are often translucent, so there would be a darker spot where they cross.
            top += height
        }
        if let separator = format.appearance.columnSeparator, separator.width > 0 {
            let width = thickness(separator)
            lines += cells.dropFirst().map { cell in
                let x = isRightToLeft ? cell.frame.maxX - width : cell.frame.minX
                return (CGRect(x: x, y: top, width: width, height: cell.frame.maxY - top), separator.color)
            }
        }
        return lines
    }
}

/// Joins the shapes that look the same. None of them overlap.
private struct ShapeCollector {
    // MARK: - Public Properties
    private(set) var shapes: [BackgroundShape] = []

    // MARK: - Methods
    mutating func add(_ path: CGPath, kind: BackgroundShape.Kind, color: PlatformColor, opacity: Double) {
        guard !path.isEmpty else { return }
        let index = shapes.firstIndex { $0.kind == kind && $0.color == color && $0.opacity == opacity }
        guard let index else {
            shapes.append(BackgroundShape(kind: kind, color: color, path: path, opacity: opacity))
            return
        }
        let joined = CGMutablePath()
        joined.addPath(shapes[index].path)
        joined.addPath(path)
        shapes[index].path = joined
    }
}

/// The shape of a table, of which a chunk only shows a part.
private struct TableOutline {
    // MARK: - Public Properties
    /// The part of the outer shape inside of the chunk.
    let outer: CGPath

    // MARK: - Private Properties
    /// The area of the chunk.
    private let bounds: CGRect
    /// The area of the table. Where another chunk follows, it is so high that its corners are outside of this one.
    private let rect: CGRect
    private let radius: CGFloat
    private let borderSpace: CGFloat

    // MARK: - Initializers
    init(format: TableFormat, bounds: CGRect) {
        self.bounds = bounds
        borderSpace = format.borderSpace
        radius = max(0, min(format.appearance.cornerRadius, bounds.width / 2, bounds.height / 2))
        let distance = 2 * radius + borderSpace
        let top = format.isFirst ? 0 : distance
        let bottom = format.isLast ? 0 : distance
        rect = CGRect(x: bounds.minX, y: bounds.minY - top, width: bounds.width, height: bounds.height + top + bottom)
        outer = Self.visiblePart(of: Self.roundedRect(rect, radius: radius), around: rect, in: bounds)
    }

    // MARK: - Methods
    private static func roundedRect(_ rect: CGRect, radius: CGFloat) -> CGPath {
        guard radius > 0 else { return CGPath(rect: rect, transform: nil) }
        return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect).cgPath
    }

    private static func visiblePart(of path: CGPath, around rect: CGRect, in bounds: CGRect) -> CGPath {
        bounds.contains(rect) ? path : path.intersection(CGPath(rect: bounds, transform: nil))
    }

    /// Cells at the edge also fill the space below the border, because it can be translucent or missing at a rounded corner.
    func area(_ rect: CGRect) -> CGPath {
        let inner = bounds.insetBy(dx: borderSpace, dy: 0)
        let minX = rect.minX <= inner.minX ? bounds.minX : rect.minX
        let maxX = rect.maxX >= inner.maxX ? bounds.maxX : rect.maxX
        let minY = rect.minY <= self.rect.minY + borderSpace ? bounds.minY : rect.minY
        let maxY = rect.maxY >= self.rect.maxY - borderSpace ? bounds.maxY : rect.maxY
        return cutAtCorners(CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)) { outer }
    }

    func line(_ rect: CGRect) -> CGPath {
        cutAtCorners(rect) { inner(width: borderSpace) }
    }

    func border(width: CGFloat) -> CGPath {
        let ring = Self.roundedRect(rect, radius: radius).subtracting(inner(width: width))
        return Self.visiblePart(of: ring, around: rect, in: bounds)
    }

    private func inner(width: CGFloat) -> CGPath {
        Self.roundedRect(rect.insetBy(dx: width, dy: width), radius: max(0, radius - width))
    }

    private func cutAtCorners(_ area: CGRect, with shape: () -> CGPath) -> CGPath {
        let path = CGPath(rect: area, transform: nil)
        let isAtCorner = (area.minX < rect.minX + radius || area.maxX > rect.maxX - radius)
            && (area.minY < rect.minY + radius || area.maxY > rect.maxY - radius)
        return isAtCorner ? path.intersection(shape()) : path
    }
}
#endif
