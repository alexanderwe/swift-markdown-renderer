import Foundation
import MarkdownRendererCore

/// The names of programming languages.
enum CodeLanguage {
    // MARK: - Private Properties
    private static let names = [
        "bash": "Bash", "c": "C", "c++": "C++", "cpp": "C++", "cs": "C#", "csharp": "C#", "css": "CSS", "csv": "CSV",
        "dart": "Dart", "diff": "Diff", "dockerfile": "Dockerfile", "elixir": "Elixir", "fsharp": "F#", "go": "Go",
        "golang": "Go", "graphql": "GraphQL", "haskell": "Haskell", "html": "HTML", "http": "HTTP", "ini": "INI",
        "java": "Java", "javascript": "JavaScript", "js": "JavaScript", "json": "JSON", "jsx": "JSX", "julia": "Julia",
        "kotlin": "Kotlin", "kt": "Kotlin", "latex": "LaTeX", "lua": "Lua", "makefile": "Makefile", "markdown": "Markdown",
        "matlab": "MATLAB", "md": "Markdown", "mermaid": "Mermaid", "metal": "Metal", "objc": "Objective-C",
        "objective-c": "Objective-C", "objectivec": "Objective-C", "perl": "Perl", "php": "PHP", "powershell": "PowerShell",
        "py": "Python", "python": "Python", "r": "R", "rb": "Ruby", "rs": "Rust", "ruby": "Ruby", "rust": "Rust",
        "scala": "Scala", "scss": "SCSS", "sh": "Shell", "shell": "Shell", "sql": "SQL", "swift": "Swift", "toml": "TOML",
        "ts": "TypeScript", "tsx": "TSX", "typescript": "TypeScript", "vue": "Vue", "xml": "XML", "yaml": "YAML", "yml": "YAML",
        "zig": "Zig", "zsh": "Zsh",
    ]

    // MARK: - Methods
    /// Returns the name for the word after the opening fence of a code block.
    ///
    /// Only languages whose name is written differently are listed. Everything else is shown as it is, because a wrong guess
    /// would
    /// be worse than a lowercase letter.
    static func displayName(for language: String) -> String {
        names[language.lowercased()] ?? language
    }
}

extension MarkdownSegment.CodeChunk {
    /// The language as people write it, or `nil` if the source does not name one.
    var languageName: String? { language.map(CodeLanguage.displayName) }

    /// What assistive technologies say before the code.
    var spokenTitle: String {
        guard let languageName else { return String(localized: "Code", bundle: .module) }
        return String(localized: "\(languageName) Code", bundle: .module)
    }
}
