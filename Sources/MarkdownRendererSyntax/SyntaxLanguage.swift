import MarkdownRendererTreeSitter

/// The languages whose parsers are a part of the package.
package enum SyntaxLanguage: String, CaseIterable, Sendable {
    case bash = "Bash"
    case c = "C" // swiftlint:disable:this identifier_name
    case css = "CSS"
    case diff = "Diff"
    case go = "Go" // swiftlint:disable:this identifier_name
    case html = "HTML"
    case java = "Java"
    case javaScript = "JavaScript"
    case json = "JSON"
    case python = "Python"
    case ruby = "Ruby"
    case rust = "Rust"
    case swift = "Swift"
    case toml = "TOML"
    case tsx = "TSX"
    case typeScript = "TypeScript"
    case yaml = "YAML"

    // MARK: - Public Properties
    /// The files with the rules. Languages that extend another one also use its rules.
    var queries: [String] {
        switch self {
        case .javaScript: ["JavaScript", "JSX"]
        case .typeScript: ["JavaScript", "TypeScript"]
        case .tsx: ["JavaScript", "TypeScript", "JSX"]
        default: [rawValue]
        }
    }

    /// What can end a string, a comment or a part in another language that is still being received.
    var endings: [String] {
        switch self {
        case .bash: ["\"", "'", "}\"", ")\""]
        case .c, .css: ["*/", "\"", "'"]
        case .diff: []
        case .go: ["*/", "\"", "'", "`"]
        case .html: ["-->", "\"", "'", "</script>", "</style>"]
        case .java, .swift: ["*/", "\"", "\"\"\""]
        case .javaScript, .tsx, .typeScript: ["*/", "\"", "'", "`", "}`"]
        case .json: ["\"", "*/"]
        case .python: ["\"", "'", "\"\"\"", "'''", "}\"", "}'"]
        case .ruby: ["\"", "'", "\n=end"]
        case .rust: ["*/", "\"", "\"#"]
        case .toml, .yaml: ["\"", "'"]
        }
    }

    /// The tables of the parser, which exist as long as the app runs.
    var parser: OpaquePointer? {
        switch self {
        case .bash: markdown_tree_sitter_bash()
        case .c: markdown_tree_sitter_c()
        case .css: markdown_tree_sitter_css()
        case .diff: markdown_tree_sitter_diff()
        case .go: markdown_tree_sitter_go()
        case .html: markdown_tree_sitter_html()
        case .java: markdown_tree_sitter_java()
        case .javaScript: markdown_tree_sitter_javascript()
        case .json: markdown_tree_sitter_json()
        case .python: markdown_tree_sitter_python()
        case .ruby: markdown_tree_sitter_ruby()
        case .rust: markdown_tree_sitter_rust()
        case .swift: markdown_tree_sitter_swift()
        case .toml: markdown_tree_sitter_toml()
        case .tsx: markdown_tree_sitter_tsx()
        case .typeScript: markdown_tree_sitter_typescript()
        case .yaml: markdown_tree_sitter_yaml()
        }
    }

    // MARK: - Private Properties
    private static let names: [String: Self] = {
        let otherNames: [Self: [String]] = [
            .bash: ["sh", "shell", "shell-session", "shellscript", "zsh", "console"],
            .c: ["h"],
            .diff: ["patch"],
            .go: ["golang"],
            .html: ["htm", "xhtml", "xml", "svg", "plist"],
            .javaScript: ["js", "jsx", "mjs", "cjs", "node"],
            .json: ["json5", "jsonc", "jsonl"],
            .python: ["py", "python3", "pyi"],
            .ruby: ["rb"],
            .rust: ["rs"],
            .typeScript: ["ts", "mts", "cts"],
            .yaml: ["yml"],
        ]
        var result = Dictionary(uniqueKeysWithValues: allCases.map { ($0.rawValue.lowercased(), $0) })
        for (language, names) in otherNames {
            for name in names {
                result[name] = language
            }
        }
        return result
    }()

    // MARK: - Initializers
    /// Returns the language for the word after the opening fence of a code block.
    package init?(name: String) {
        guard let language = Self.names[name.lowercased()] else { return nil }
        self = language
    }
}
