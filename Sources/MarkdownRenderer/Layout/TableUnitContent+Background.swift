#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore
import SwiftUI

extension TableUnitContent {
    /// The backgrounds of the cells, the lines between them and the border.
    @MainActor
    func backgroundShapes(reveals: [Reveal], displayScale: CGFloat) -> [BackgroundShape] {
        let appearance = format.appearance
        let outline = Outline(content: self)
        var shapes = ShapeCollector()
        // The table appears together with its first word.
        let opacity = reveals.appearance(at: 0).opacity
        if let background = appearance.background {
            shapes.add(outline.outer, color: PlatformColor(background), opacity: opacity)
        }

        for row in 0 ..< cells.count / max(1, format.columnCount) {
            let cells = cells[row * format.columnCount ..< (row + 1) * format.columnCount]
            // A row appears together with the line break in front of it, even if its first cells are empty.
            let opacity = reveals.appearance(at: max(0, (cells.first?.range.location ?? 0) - 1)).opacity
            for area in backgroundAreas(of: cells) {
                shapes.add(outline.clipped(area.rect), color: area.color, opacity: opacity)
            }
        }
        addLines(to: &shapes, reveals: reveals, displayScale: displayScale)

        if let border = appearance.border, border.width > 0 {
            shapes.add(outline.border(width: border.width), color: PlatformColor(border.color), opacity: opacity)
        }
        return shapes.shapes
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

    private func addLines(to shapes: inout ShapeCollector, reveals: [Reveal], displayScale: CGFloat) {
        /// Between two pixels, a line would be blurred.
        func thickness(_ line: MarkdownTableLine) -> CGFloat {
            max(1, (line.width * displayScale).rounded()) / displayScale
        }
        let inner = frame.insetBy(dx: format.borderSpace, dy: 0)
        let columnSeparator = format.appearance.columnSeparator.flatMap { $0.width > 0 ? $0 : nil }
        for cell in cells {
            let opacity = reveals.appearance(at: max(0, cell.range.location - 1)).opacity
            var top = cell.frame.minY
            if let separator = format.separator(aboveRow: cell.row), separator.width > 0 {
                let height = thickness(separator)
                if cell.column == 0 {
                    let line = CGRect(x: inner.minX, y: top, width: inner.width, height: height)
                    shapes.add(CGPath(rect: line, transform: nil), color: PlatformColor(separator.color), opacity: opacity)
                }
                // Lines are often translucent, so there would be a darker spot where they cross.
                top += height
            }
            if cell.column > 0, let columnSeparator {
                let width = thickness(columnSeparator)
                let line = CGRect(
                    x: isRightToLeft ? cell.frame.maxX - width : cell.frame.minX,
                    y: top,
                    width: width,
                    height: cell.frame.maxY - top,
                )
                shapes.add(CGPath(rect: line, transform: nil), color: PlatformColor(columnSeparator.color), opacity: opacity)
            }
        }
    }
}

/// Joins shapes that look the same.
private struct ShapeCollector {
    private(set) var shapes: [BackgroundShape] = []

    mutating func add(_ path: CGPath, color: PlatformColor, opacity: Double) {
        guard opacity > 0, !path.isEmpty else { return }
        if let index = shapes.lastIndex(where: { $0.color == color && $0.opacity == opacity }), index == shapes.count - 1 {
            let joined = CGMutablePath()
            joined.addPath(shapes[index].path)
            joined.addPath(path)
            shapes[index].path = joined
        } else {
            shapes.append(BackgroundShape(color: color, path: path, opacity: opacity))
        }
    }
}

/// The outer shape of the table, of which a chunk is only a part.
@MainActor
private struct Outline {
    let outer: CGPath
    /// The area of the chunk.
    private let bounds: CGRect
    /// The area of the table. Where another chunk follows, it is so high that its corners are outside of this one.
    private let rect: CGRect
    private let radius: CGFloat
    private let borderSpace: CGFloat

    init(content: TableUnitContent) {
        let format = content.format
        bounds = content.frame
        borderSpace = format.borderSpace
        radius = max(0, min(format.appearance.cornerRadius, bounds.width / 2, bounds.height / 2))
        let extensionHeight = 2 * radius + borderSpace
        let top = format.isFirst ? 0 : extensionHeight
        let bottom = format.isLast ? 0 : extensionHeight
        rect = CGRect(
            x: bounds.minX,
            y: bounds.minY - top,
            width: bounds.width,
            height: bounds.height + top + bottom,
        )
        outer = Self.limited(Self.roundedRect(rect, radius: radius), to: bounds, ifOutside: rect)
    }

    private static func roundedRect(_ rect: CGRect, radius: CGFloat) -> CGPath {
        guard radius > 0 else { return CGPath(rect: rect, transform: nil) }
        return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect).cgPath
    }

    private static func limited(_ path: CGPath, to bounds: CGRect, ifOutside rect: CGRect) -> CGPath {
        bounds.contains(rect) ? path : path.intersection(CGPath(rect: bounds, transform: nil))
    }

    /// The area of cells, extended below the border and cut off at the rounded corners.
    func clipped(_ area: CGRect) -> CGPath {
        var area = area
        if area.minX <= bounds.minX + borderSpace {
            area = area.union(CGRect(x: bounds.minX, y: area.minY, width: 0, height: area.height))
        }
        if area.maxX >= bounds.maxX - borderSpace {
            area = area.union(CGRect(x: bounds.maxX, y: area.minY, width: 0, height: area.height))
        }
        if rect.minY == bounds.minY, area.minY <= bounds.minY + borderSpace {
            area = area.union(CGRect(x: area.minX, y: bounds.minY, width: area.width, height: 0))
        }
        if rect.maxY == bounds.maxY, area.maxY >= bounds.maxY - borderSpace {
            area = area.union(CGRect(x: area.minX, y: bounds.maxY, width: area.width, height: 0))
        }
        let path = CGPath(rect: area, transform: nil)
        let isAtCorner = radius > 0 && (area.minX < rect.minX + radius || area.maxX > rect.maxX - radius)
            && (area.minY < rect.minY + radius || area.maxY > rect.maxY - radius)
        return isAtCorner ? path.intersection(outer) : path
    }

    func border(width: CGFloat) -> CGPath {
        let inner = Self.roundedRect(rect.insetBy(dx: width, dy: width), radius: max(0, radius - width))
        let ring = Self.roundedRect(rect, radius: radius).subtracting(inner)
        return Self.limited(ring, to: bounds, ifOutside: rect)
    }
}
#endif
