#if Math && (os(iOS) || os(macOS) || os(visionOS))
import Foundation
import SwiftMath

/// Refuses formulas that take seconds to lay out.
enum FormulaNesting {
    // MARK: - Private Properties
    /// Even continued fractions are not readable anymore with more levels.
    private static let maximumDepth = 20

    // MARK: - Methods
    /// Reads the formula in the same way as SwiftMath does before the layout, which also finds all mistakes in it.
    static func check(_ latex: String) throws(MarkdownMathError) {
        var error: NSError?
        guard let list = MTMathListBuilder.build(fromString: latex, error: &error) else {
            throw .invalidFormula(reason: error?.localizedDescription ?? "The formula cannot be displayed.")
        }
        guard list.isWithin(depth: maximumDepth) else {
            throw .invalidFormula(reason: "The formula is nested too deeply.")
        }
    }
}

extension MTMathList {
    fileprivate func isWithin(depth: Int) -> Bool {
        depth > 0 && atoms.allSatisfy { atom in atom.parts.allSatisfy { $0?.isWithin(depth: depth - 1) ?? true } }
    }
}

extension MTMathAtom {
    fileprivate var parts: [MTMathList?] {
        let content: [MTMathList?] = switch self {
        case let atom as MTFraction: [atom.numerator, atom.denominator]
        case let atom as MTRadical: [atom.degree, atom.radicand]
        case let atom as MTInner: [atom.innerList]
        case let atom as MTAccent: [atom.innerList]
        case let atom as MTOverLine: [atom.innerList]
        case let atom as MTUnderLine: [atom.innerList]
        case let atom as MTBoxed: [atom.innerList]
        case let atom as MTEnclose: [atom.innerList]
        case let atom as MTMathChoice: [atom.display, atom.text, atom.script, atom.scriptScript]
        case let atom as MTMathTable: Array(atom.cells.joined())
        // Colors and raised boxes contain other parts as well, but are not possible after the translation.
        default: []
        }
        return [subScript, superScript] + content
    }
}
#endif
