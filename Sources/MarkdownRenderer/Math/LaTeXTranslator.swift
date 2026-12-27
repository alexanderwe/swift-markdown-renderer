#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import SwiftMath

/// Rewrites LaTeX that language models often use, but that SwiftMath does not know.
///
/// Only replaces commands that have an equivalent, and removes those that do not change what a formula means, such as
/// labels and colors.
struct LaTeXTranslator {
    /// The sum of all lengths in a formula in multiples of the font size. SwiftMath builds large brackets from small pieces
    /// and needs seconds if they are very high.
    private static let maximumTotalLength: CGFloat = 200

    private var reader: LaTeXReader
    private var result = ""
    private var endsWithCommand = false
    private var environments: [Environment] = []
    private var totalLength: CGFloat = 0

    private struct Environment {
        let name: String
        /// The name for SwiftMath, or `nil` if only the content is needed.
        let replacement: String?
    }

    private init(_ latex: String) {
        self.reader = LaTeXReader(latex)
    }

    static func translate(_ latex: String) throws(MarkdownMathError) -> String {
        var translator = LaTeXTranslator(latex)
        while let token = translator.reader.next() {
            switch token {
            case .character("~"): translator.append(#"\ "#)
            case let .character(character): translator.append(String(character))
            case let .command(name): try translator.translate(name)
            }
        }
        return translator.result
    }

    // MARK: Commands
    private mutating func translate(_ name: String) throws(MarkdownMathError) {
        if let replacement = Self.replacements[name] {
            return append(replacement)
        }
        switch name {
        case "color", "textcolor", "colorbox":
            // The formula has the color of the text. A background would hide its content.
            _ = reader.optionalArgument()
            _ = try argument(of: name)
        case "fcolorbox":
            _ = try argument(of: name)
            _ = try argument(of: name)
            append(#"\boxed"#)
        case "bbox":
            append(reader.optionalArgument()?.contains("border") == true ? #"\boxed"#: " ")
        case "enclose":
            try append(#"\enclose{\#(argument(of: name))}"#)
            _ = reader.optionalArgument()
        case "label", "cline", "require", "phantom", "hphantom", "vphantom":
            _ = try argument(of: name)
            append(" ")
        case "tag":
            try append(#"\qquad\text{(\#(argument(of: name)))}"#)
        case "tag*":
            try append(#"\qquad\text{\#(argument(of: name))}"#)
        case "ce":
            guard let equation = try ChemicalEquation.latex(for: argument(of: name)) else {
                throw .invalidFormula(reason: "Unsupported chemical equation")
            }
            append(equation)
        case "\\":
            append(#"\\"#)
            _ = reader.skip("*")
            skipRowSpacing()
        case "begin":
            try beginEnvironment()
        case "end":
            try endEnvironment()
        case "hspace", "hspace*", "mspace":
            try append(space: argument(of: name))
        case "kern", "mkern", "hskip", "mskip":
            try append(space: dimension(of: name))
        case "rule":
            append(#"\rule"#)
            if let shift = reader.optionalArgument() {
                try append("[\(checked(shift))]")
            }
            try append("{\(checked(argument(of: name)))}{\(checked(argument(of: name)))}")
        case "raise", "lower", "raisebox":
            try append("\\\(name){\(checked(dimension(of: name)))}")
            while name == "raisebox", let size = reader.optionalArgument() {
                try append("[\(checked(size))]")
            }
        default:
            // A star behind a symbol is a multiplication.
            if name.count > 1, name.hasSuffix("*"), name != "operatorname*" {
                try translate(String(name.dropLast()))
                append("*")
            } else {
                append("\\" + name)
            }
        }
    }

    // MARK: Environments
    private mutating func beginEnvironment() throws(MarkdownMathError) {
        let name = try argument(of: "begin")
        var replacement: String? = name
        switch name {
        case "array":
            _ = reader.optionalArgument()
            _ = try argument(of: name)
            replacement = "matrix"
        case "subequations", "math", "displaymath":
            replacement = nil
        default:
            break
        }
        environments.append(Environment(name: name, replacement: replacement))
        append(replacement.map { #"\begin{\#($0)}"# } ?? " ")
    }

    private mutating func endEnvironment() throws(MarkdownMathError) {
        let name = try argument(of: "end")
        guard let environment = environments.popLast(), environment.name == name else {
            throw .invalidFormula(reason: #"Missing \begin{\#(name)}"#)
        }
        append(environment.replacement.map { #"\end{\#($0)}"# } ?? " ")
    }

    /// Skips the additional space after a line break, as in `\\[4pt]`.
    private mutating func skipRowSpacing() {
        var ahead = reader
        guard ahead.skip("[") else { return }
        ahead = reader
        if let space = ahead.optionalArgument(), MTDimension(string: space) != nil {
            reader = ahead
        }
    }

    // MARK: Lengths
    private mutating func append(space: String) throws(MarkdownMathError) {
        // SwiftMath has no command for a space of any width.
        try append(#"\rule{\#(checked(space))}{0pt}"#)
    }

    private mutating func checked(_ dimension: String) throws(MarkdownMathError) -> String {
        guard let length = MTDimension(string: dimension)?.length(fontSize: 1, xHeight: 0.5) else {
            throw .invalidFormula(reason: "Invalid dimension \(dimension)")
        }
        totalLength += abs(length)
        guard totalLength <= Self.maximumTotalLength else { throw .invalidFormula(reason: "The formula is too large.") }
        return dimension
    }

    // MARK: Reading and writing
    private mutating func argument(of command: String) throws(MarkdownMathError) -> String {
        // This is common while a formula is still being received.
        guard let argument = reader.argument() else { throw .invalidFormula(reason: #"Missing argument of \\#(command)"#) }
        return argument
    }

    private mutating func dimension(of command: String) throws(MarkdownMathError) -> String {
        guard let dimension = reader.dimension() else { throw .invalidFormula(reason: #"Missing argument of \\#(command)"#) }
        return dimension
    }

    private mutating func append(_ latex: String) {
        guard let first = latex.first else { return }
        if endsWithCommand, first.isLetter || first == "*" {
            // Something between them was removed.
            result += " "
        }
        result += latex
        endsWithCommand = latex.count > 1 && latex.last?.isLetter == true && latex.lastIndex(of: "\\").map { index in
            latex[latex.index(after: index)...].allSatisfy(\.isLetter)
        } == true
    }
}
#endif
