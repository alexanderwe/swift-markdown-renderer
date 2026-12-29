#if Math && (os(iOS) || os(macOS) || os(visionOS))
/// Translates the common parts of the LaTeX package mhchem: substances, charges, isotopes, bonds and reaction arrows.
struct ChemicalEquation {
    // MARK: - Private Properties
    private static let arrows: KeyValuePairs = [
        "<=>": #"\rightleftharpoons"#, "<->": #"\longleftrightarrow"#, "->": #"\longrightarrow"#, "<-": #"\longleftarrow"#,
    ]

    private var rest: Substring
    private var result = ""
    /// Whether a number or a sign belongs to the substance in front of it.
    private var isBehindSubstance = false

    // MARK: - Initializers
    private init(rest: Substring) {
        self.rest = rest
    }

    // MARK: - Methods
    static func latex(for source: String) -> String {
        var equation = ChemicalEquation(rest: source[...])
        while let character = equation.rest.first { equation.translate(character) }
        return equation.result
    }

    private mutating func translate(_ character: Character) {
        if let (source, arrow) = Self.arrows.first(where: { rest.hasPrefix($0.key) }) {
            rest.removeFirst(source.count)
            return append(arrow: arrow)
        }
        switch character {
        case _ where character.isNumber:
            if isBehindSubstance {
                result += "_{\(take(while: \.isNumber))}"
            } else {
                result += take { $0.isNumber || "./".contains($0) } + #"\,"#
            }
        case _ where character.isLetter:
            let letters = take(while: \.isLetter)
            // A precipitate, as in `BaSO4 v`
            let isArrow = letters == "v" && !isBehindSubstance
            result += isArrow ? #"\downarrow "# : #"\mathrm{\#(letters)}"#
            isBehindSubstance = true
        case "^", "_":
            rest.removeFirst()
            let script = rest.first == "{" ? takeGroup() : take { $0.isNumber || "+-".contains($0) }
            // A gas, as in `CO2 ^`
            if script.isEmpty { return result += #"\uparrow "# }
            // The numbers of an isotope are in front of it.
            if !isBehindSubstance, !result.hasSuffix("}") { result += "{}" }
            result += "\(character){\(script)}"
        case "+", "-":
            rest.removeFirst()
            let isCharge = isBehindSubstance && rest.first.map { " )]}".contains($0) } ?? true
            result += isCharge ? "^{\(character)}" : isBehindSubstance ? #"\mathord{\#(character)}"# : String(character)
        case "\\":
            rest.removeFirst()
            result += #"\\#(take(while: \.isLetter)) "#
            if rest.first == "{" { result += "{\(takeGroup())}" }
        case "=", "#", "*", ".":
            rest.removeFirst()
            result += ["=": #"\mathord{=}"#, "#": #"\mathord{\equiv}"#][character] ?? #"\cdot "#
            isBehindSubstance = false
        default:
            rest.removeFirst()
            result.append(character)
            isBehindSubstance = ")]}".contains(character)
        }
    }

    /// Arrows can have a text above and below them: `->[H2O][heat]`.
    private mutating func append(arrow: String) {
        var labels: [String] = []
        while labels.count < 2, rest.first == "[", let end = rest.firstIndex(of: "]") {
            labels.append(Self.latex(for: String(rest[rest.index(after: rest.startIndex) ..< end])))
            rest = rest[rest.index(after: end)...]
        }
        isBehindSubstance = false
        guard let above = labels.first else { return result += arrow + " " }
        let below = labels.count > 1 ? labels[1] : ""
        switch arrow {
        case #"\longrightarrow"#: result += #"\xrightarrow[\#(below)]{\#(above)}"#
        case #"\longleftarrow"#: result += #"\xleftarrow[\#(below)]{\#(above)}"#
        default: result += #"\underset{\#(below)}{\overset{\#(above)}{\#(arrow)}}"#
        }
    }

    private mutating func take(while predicate: (Character) -> Bool) -> String {
        let part = rest.prefix(while: predicate)
        rest = rest[part.endIndex...]
        return String(part)
    }

    /// Reads what is in braces.
    private mutating func takeGroup() -> String {
        var depth = 0
        let group = rest.prefix { character in
            if character == "{" { depth += 1 }
            if character == "}" { depth -= 1 }
            return depth > 0
        }
        rest = rest[group.endIndex...].dropFirst()
        return String(group.dropFirst())
    }
}
#endif
