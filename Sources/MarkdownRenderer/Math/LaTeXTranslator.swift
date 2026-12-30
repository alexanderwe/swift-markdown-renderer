#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import SwiftMath

/// Rewrites LaTeX that language models often use, but that SwiftMath does not know, and refuses what is too large for it.
///
/// Only replaces commands that have an equivalent, and removes those that do not change what a formula means, such as
/// labels and colors.
struct LaTeXTranslator {
    private struct Environment {
        let name: String
        /// What to write for SwiftMath at the beginning and at the end.
        var begin = ""
        var end = ""
        /// The columns of an array that begin with a vertical line.
        var separatedColumns: Set<Int> = []
        var column = 0
    }

    // MARK: - Public Properties
    /// The number of UTF-8 bytes. Together with ``LargeStack`` it guarantees that nested groups never use up the stack.
    static let maximumLength = 4000
    /// The sum of all lengths in a formula in multiples of the font size.
    static let maximumTotalLength: CGFloat = 50

    // MARK: - Private Properties
    /// SwiftMath tries out how many pieces a large bracket needs, which takes seconds if it is extremely high.
    private static let maximumRowCount = 100

    private var reader: LaTeXReader
    private var result = ""
    private var environments: [Environment] = []
    private var rowCount = 0
    /// The length of ``result`` after the last line break.
    private var rowStart = 0
    private var totalLength: CGFloat = 0
    /// The command of the text that contains the reader.
    private var textCommand: String?
    /// Whether the reader is in a formula inside of the text: `\text{if $x > 0$}`
    private var isInEmbeddedFormula = false
    private let hasSmallOperators: Bool

    // MARK: - Initializers
    private init(reader: LaTeXReader, hasSmallOperators: Bool) {
        self.reader = reader
        self.hasSmallOperators = hasSmallOperators
    }

    // MARK: - Methods
    static func translate(_ latex: String, style: MarkdownMathConfiguration.Style) throws(MarkdownMathError) -> String {
        guard latex.utf8.count <= maximumLength else { throw .invalidFormula(reason: "The formula is too long.") }
        var translator = LaTeXTranslator(
            reader: LaTeXReader(latex),
            hasSmallOperators: style == .inline && !latex.contains("displaystyle") && !latex.contains("limits"),
        )
        try translator.translateAll()
        // Replacements can be longer than what they replace.
        guard translator.result.utf8.count <= 2 * maximumLength else {
            throw .invalidFormula(reason: "The formula is too long.")
        }
        return translator.result
    }

    private mutating func translateAll() throws(MarkdownMathError) {
        while let token = reader.next() {
            switch token {
            case let .character(character): translate(character)
            case let .command(name): try translate(name)
            }
        }
    }

    /// Translates LaTeX that is the result of another translation.
    private mutating func translate(latex: String) throws(MarkdownMathError) {
        let outer = reader
        reader = LaTeXReader(latex)
        try translateAll()
        reader = outer
    }

    private mutating func translate(_ character: Character) {
        let isText = textCommand != nil && !isInEmbeddedFormula
        switch character {
        case "$":
            guard let textCommand else { return result += "$" }
            isInEmbeddedFormula.toggle()
            result += isInEmbeddedFormula ? "}{" : #"}\\#(textCommand){"#
        case "&":
            result += "&" + beginColumn()
        case "'" where !isText:
            result += "′"
        case "^" where reader.skip(#"{\prime}"#) || reader.skip(#"\prime"#):
            result += "′"
        case "{" where reader.skip("}"):
            // SwiftMath ignores empty groups, and would give the index in `a + {}_2F` to the plus sign.
            result += #"{\mathord{}}"#
        case "{" where reader.skip(",}"):
            // The comma in `1{,}000` has no space.
            result += #"\mathord{,}"#
        default:
            result += Self.characters[character] ?? String(character)
        }
    }

    // MARK: Commands
    private mutating func translate(_ name: String) throws(MarkdownMathError) {
        if let replacement = Self.commands[name] {
            // The space is needed if the replacement ends with a command and a letter follows.
            result += replacement + " "
            return
        }
        if hasSmallOperators, let symbol = Self.operators[name] {
            // SwiftMath draws the large version also in a line of text, unless the symbol has a font style.
            result += #"\mathop{\textbf{\#(symbol)}}"#
            return
        }
        if let (left, right) = Self.brackets[name] {
            return try translate(latex: #"\left\#(left) \#(argument(of: name))\right\#(right) "#)
        }
        switch name {
        case "color", "textcolor", "colorbox":
            // The formula has the color of the text. A background would hide its content.
            _ = reader.optionalArgument()
            _ = try argument(of: name)
            result += " "
        case "label", "cline", "require", "phantom", "hphantom", "vphantom":
            _ = try argument(of: name)
            result += " "
        case "tag":
            try translate(latex: #"\qquad\text{(\#(argument(of: name)))}"#)
        case "tag*":
            try translate(latex: #"\qquad\text{\#(argument(of: name))}"#)
        case "text", "textrm", "textnormal", "textbf", "textit", "textsf", "texttt", "mbox", "emph":
            let outer = (textCommand, isInEmbeddedFormula)
            let command = name == "textnormal" ? "text" : name
            (textCommand, isInEmbeddedFormula) = (command, false)
            result += #"{\\#(command){"#
            try translate(latex: argument(of: name))
            result += "}}"
            (textCommand, isInEmbeddedFormula) = outer
        case "operatorname", "operatorname*":
            // SwiftMath ignores all other spaces in names: `arg\,max`
            let operatorName = try argument(of: name).replacing(#"\,"#, with: #"\ "#)
            // It centers an operator with a single letter vertically, like a sum.
            let isLetter = operatorName.count == 1 && name == "operatorname"
            result += isLetter ? #"\mathrm{"# : #"\\#(name){"#
            try translate(latex: operatorName)
            result += "}"
        case "tfrac":
            // SwiftMath draws both parts as large as the text.
            try translate(latex: #"\mathord{\textstyle\frac{\#(argument(of: name))}{\#(argument(of: name))}}"#)
        case "sqrt":
            result += #"\sqrt"#
            if let degree = reader.optionalArgument() {
                // SwiftMath draws it larger than LaTeX.
                result += #"[\scriptscriptstyle "#
                try translate(latex: degree)
                result += "]"
            }
        case "braket":
            // SwiftMath only knows the version with two arguments.
            let content = try argument(of: name)
            let end = content.contains("|") ? "" : try "|" + argument(of: name)
            try translate(latex: #"\left\langle \#(content)\#(end)\right\rangle "#)
        case "ce":
            try translate(latex: ChemicalEquation.latex(for: argument(of: name)))
        case "\\", "cr", "newline":
            try breakRow()
        case "begin":
            try beginEnvironment()
        case "end":
            try endEnvironment()
        case "hspace", "hspace*", "mspace":
            // SwiftMath has no command for a space of any width.
            result += try #"\rule{\#(length(of: name))}{0pt}"#
        case "rule":
            result += try #"\rule{\#(length(of: name))}{\#(length(of: name))}"#
        case "raise", "lower", "raisebox", "enclose", "bbox":
            // Their arguments can contain lengths, which would bypass the limit in `length(of:)`.
            throw .invalidFormula(reason: #"Unsupported command \\#(name)"#)
        default:
            // A star behind a symbol is a multiplication.
            if name.count > 1, name.hasSuffix("*") {
                try translate(String(name.dropLast()))
                result += " *"
            } else {
                result += "\\" + name
            }
        }
    }

    // MARK: Environments
    private mutating func beginEnvironment() throws(MarkdownMathError) {
        let name = try argument(of: "begin")
        let environment = switch name {
        case "array": try array()
        case "subequations", "math", "displaymath": Environment(name: name)
        default: Environment(name: name, begin: #"\begin{\#(name)}"#, end: #"\end{\#(name)}"#)
        }
        environments.append(environment)
        result += environment.begin
    }

    /// SwiftMath has no arrays, but environments for the most common alignments of their columns.
    private mutating func array() throws(MarkdownMathError) -> Environment {
        _ = reader.optionalArgument()
        let format = try argument(of: "array")
        let columns = format.filter(\.isLetter)
        var separatedColumns: Set<Int> = []
        for part in format.split(separator: "|").dropLast() {
            separatedColumns.insert((separatedColumns.max() ?? 0) + part.count(where: \.isLetter))
        }
        let (name, option) = switch columns {
        case "rcl" where separatedColumns.isEmpty: ("eqnarray", "")
        case "rl" where separatedColumns.isEmpty: ("aligned", "")
        case _ where columns.allSatisfy { $0 == "l" }: ("matrix*", "[l]")
        case _ where columns.allSatisfy { $0 == "r" }: ("matrix*", "[r]")
        default: ("matrix", "")
        }
        return Environment(
            name: "array",
            begin: #"\begin{\#(name)}\#(option)"#,
            end: #"\end{\#(name)}"#,
            separatedColumns: separatedColumns,
        )
    }

    /// - Returns: The vertical line in front of the column, which is a column of its own.
    private mutating func beginColumn() -> String {
        guard !environments.isEmpty else { return "" }
        environments[environments.count - 1].column += 1
        let environment = environments[environments.count - 1]
        return environment.separatedColumns.contains(environment.column) ? #"\vert &"# : ""
    }

    private mutating func endEnvironment() throws(MarkdownMathError) {
        let name = try argument(of: "end")
        guard let environment = environments.popLast(), environment.name == name else {
            throw .invalidFormula(reason: #"Missing \begin{\#(name)}"#)
        }
        // A line break after the last row does not begin another one.
        let end = result.lastIndex { !$0.isWhitespace } ?? result.startIndex
        if result.utf8.distance(from: result.startIndex, to: end) + 1 == rowStart {
            result.removeSubrange(result.index(before: end)...)
        }
        result += environment.end
    }

    private mutating func breakRow() throws(MarkdownMathError) {
        rowCount += 1
        guard rowCount <= Self.maximumRowCount else { throw .invalidFormula(reason: "The formula has too many rows.") }
        if !environments.isEmpty { environments[environments.count - 1].column = 0 }
        result += #"\\"#
        rowStart = result.utf8.count
        // An additional space, as in `\\[4pt]`. Anything else in brackets belongs to the next row.
        var ahead = reader
        if let space = ahead.optionalArgument(), MTDimension(string: space) != nil { reader = ahead }
    }

    // MARK: Arguments
    private mutating func argument(of command: String) throws(MarkdownMathError) -> String {
        // This is common while a formula is still being received.
        guard let argument = reader.argument() else { throw .invalidFormula(reason: #"Missing argument of \\#(command)"#) }
        return argument
    }

    private mutating func length(of command: String) throws(MarkdownMathError) -> String {
        let argument = try argument(of: command)
        guard let length = MTDimension(string: argument)?.length(fontSize: 1, xHeight: 0.5) else {
            throw .invalidFormula(reason: "Invalid length \(argument)")
        }
        totalLength += abs(length)
        guard totalLength <= Self.maximumTotalLength else { throw .invalidFormula(reason: "The formula is too large.") }
        return argument
    }
}
#endif
