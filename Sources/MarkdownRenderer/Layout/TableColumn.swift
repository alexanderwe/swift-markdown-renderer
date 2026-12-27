#if !os(watchOS)
import CoreGraphics
import Foundation

/// The space the cells of a column need, including their padding.
struct TableColumn: Sendable, Hashable {
    /// The width without any line breaks.
    var natural: CGFloat
    /// The width that does not divide any word.
    var minimum: CGFloat
    /// The width that is needed for a single character.
    var smallest: CGFloat
}

extension [TableColumn] {
    /// Finds the widths of the columns.
    ///
    /// - Parameters:
    ///   - available: The space for all columns together. They only use all of it if they need it.
    ///   - limit: The width from which on the text of a column wraps if there is not enough space. If the columns still do not
    ///     fit, they are wider than the available space. `nil` shrinks them until they fit.
    func widths(fitting available: CGFloat, limit: CGFloat?) -> [CGFloat] {
        let natural = map(\.natural)
        guard natural.reduce(0, +) > available else { return natural }
        if let limit {
            let limited = map { column in
                // Breaking a long word is not better than scrolling, unless not even the word fits on the screen.
                Swift.min(column.natural, Swift.max(limit, Swift.min(column.minimum, available)))
            }
            return widths(from: limited, to: natural, fitting: available) ?? limited
        }

        let minimum = map(\.minimum)
        // Columns that need less than an equal share stay as they are, and the others share the rest.
        let share = largestWidth(fitting: available)
        let kept = map { $0.natural <= share ? $0.natural : $0.minimum }
        return widths(from: kept, to: natural, fitting: available)
            ?? widths(from: minimum, to: kept, fitting: available)
            // Not even the words fit, so all of them are shortened by a similar amount.
            ?? widths(from: map(\.smallest), to: minimum, weights: minimum, fitting: available)
            ?? map(\.smallest)
    }

    /// The width to which the widest columns have to be reduced if all of them become equally wide.
    private func largestWidth(fitting available: CGFloat) -> CGFloat {
        var remaining = available
        for (index, width) in map(\.natural).sorted().enumerated() {
            let share = remaining / CGFloat(count - index)
            guard width <= share else { return share }
            remaining -= width
        }
        return .infinity
    }

    /// Distributes the available space, or returns `nil` if it is too small for the lower bounds.
    ///
    /// The widths are proportional to the weights. By default, these are the square roots of what the columns need: With equal
    /// widths, a column with a long text would make the table very high, and with proportional ones, a short text next to it
    /// would get no space at all.
    private func widths(
        from lower: [CGFloat],
        to upper: [CGFloat],
        weights: [CGFloat]? = nil,
        fitting available: CGFloat,
    ) -> [CGFloat]? {
        guard lower.reduce(0, +) <= available else { return nil }
        let weights = weights ?? map { $0.natural.squareRoot() }
        func widths(scale: CGFloat) -> [CGFloat] {
            indices.map { Swift.min(Swift.max(scale * weights[$0], lower[$0]), upper[$0]) }
        }
        var (low, high): (CGFloat, CGFloat) = (0, 1 + (upper.max() ?? 0))
        for _ in 0 ..< 40 {
            let middle = (low + high) / 2
            if widths(scale: middle).reduce(0, +) <= available { low = middle } else { high = middle }
        }

        // Whole numbers, without losing the points that are left.
        var result = widths(scale: low).map { $0.rounded(.down) }
        var remaining = available.rounded(.down) - result.reduce(0, +)
        for index in result.indices where remaining >= 1 && result[index] < upper[index].rounded(.down) {
            result[index] += 1
            remaining -= 1
        }
        return result
    }
}
#endif
