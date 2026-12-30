import Foundation
import Testing
@testable import MarkdownRendererSyntax

struct SyntaxTreeTests {
    @Test(
        "Receiving code in small parts leads to the same result as receiving all of it",
        arguments: SyntaxLanguageTests.examples,
    )
    func incrementalParsing(_ language: SyntaxLanguage, _ example: String) throws {
        let code = Array(unmarked(example))
        var tree: SyntaxTree?
        for length in 0 ... code.count {
            tree = SyntaxTree(String(code[..<length]), language: language, previous: tree, isCancelled: { false })
        }
        let tokens = try tree?.tokens(isCancelled: { false })
        #expect(try tokens == SyntaxTree.tokens(in: String(code), language: language))
    }

    @Test("Code that changes in the middle is parsed correctly", arguments: SyntaxLanguageTests.examples)
    func changesInTheMiddle(_ language: SyntaxLanguage, _ example: String) throws {
        let code = Array(unmarked(example))
        for position in stride(from: 0, to: code.count, by: 17) {
            let before = String(code[..<position] + code[min(position + 9, code.count)...])
            let tree = SyntaxTree(before, language: language, isCancelled: { false })
            let tokens = try SyntaxTree.tokens(in: String(code), language: language, previous: tree)
            #expect(try tokens == SyntaxTree.tokens(in: String(code), language: language), "\(position)")
        }
    }

    @Test("The parts are in order, do not overlap and lie within the code", arguments: SyntaxLanguageTests.examples)
    func ranges(_ language: SyntaxLanguage, _ example: String) throws {
        let code = Array(unmarked(example))
        for length in 0 ... code.count {
            let part = String(code[..<length])
            let tokens = try #require(try SyntaxTree.tokens(in: part, language: language))
            var end = 0
            for token in tokens {
                #expect(token.range.lowerBound >= end && !token.range.isEmpty)
                end = token.range.upperBound
            }
            #expect(end <= part.utf16.count)
        }
    }

    @Test("Characters outside of ASCII do not move the parts")
    func otherCharacters() throws {
        #expect(try marked("let 👩‍👩‍👧 = \"🇩🇪 é\" // ü 𝕏", as: .swift)
            == "⟨let:keyword⟩ 👩‍👩‍👧 = ⟨\"🇩🇪 é\":string⟩ ⟨// ü 𝕏:comment⟩")
        #expect(try marked("名前 = \"値\"\r\nx = 1", as: .python) == "名前 = ⟨\"値\":string⟩\r\nx = ⟨1:number⟩")
    }

    @Test("Strings and comments have their color before their end arrives", arguments: [
        (.bash, "⟨echo:function⟩ ⟨\"if :string⟩⟨$a:property⟩⟨ x:string⟩"),
        (.c, "⟨int:type⟩ a;\n⟨/* int\nb:comment⟩"),
        (.css, "⟨/* a { }:comment⟩"),
        (.go, "a := ⟨`x\nfunc:string⟩"),
        (.html, "<⟨a:tag⟩ ⟨href:attribute⟩=⟨\"x:string⟩"),
        (.html, "<⟨script:tag⟩>⟨let:keyword⟩ a = ⟨\"x:string⟩"),
        (.html, "<⟨style:tag⟩>⟨/* p:comment⟩"),
        (.java, "⟨/* class A\nit's \"b\":comment⟩"),
        (.javaScript, "⟨let:keyword⟩ a = ⟨\"x /* y:string⟩"),
        (.javaScript, "⟨let:keyword⟩ a = ⟨`x\n:string⟩⟨${:escape⟩b⟨}:escape⟩⟨ if:string⟩"),
        (.json, "{⟨\"a\":property⟩: ⟨\"x:string⟩"),
        (.python, "⟨def:keyword⟩ ⟨a:function⟩():\n    ⟨\"\"\"if x\n    class:string⟩"),
        (.ruby, "⟨=begin\nif a:comment⟩"),
        (.rust, "⟨let:keyword⟩ a = ⟨r#\"x \" y:string⟩"),
        (.swift, "⟨func:keyword⟩ ⟨load:function⟩() ⟨async:keyword⟩ {\n    ⟨let:keyword⟩ text = ⟨\"Hel:string⟩"),
        (.swift, "⟨let:keyword⟩ a = ⟨1:number⟩\n⟨/* let\nb:comment⟩"),
        (.toml, "⟨a:property⟩ = ⟨\"x:string⟩"),
        (.typeScript, "⟨const:keyword⟩ a: ⟨string:type⟩ = ⟨'x:string⟩"),
        (.yaml, "⟨a:property⟩: ⟨\"x: 1:string⟩"),
    ] as [(SyntaxLanguage, String)])
    func openStringsAndComments(_ language: SyntaxLanguage, _ expected: String) throws {
        #expect(try marked(unmarked(expected), as: language) == expected)
    }

    @Test("Brackets and quotes that never end do not change the rest of the code")
    func mistakes() throws {
        #expect(try marked("foo(", as: .javaScript) == "foo(")
        let code = "it's\n⟨let:keyword⟩ a = ⟨1:number⟩\nfoo("
        #expect(try marked(unmarked(code), as: .javaScript) == code)
        #expect(try marked("", as: .swift).isEmpty)
    }

    @Test("The work ends if it is cancelled")
    func cancellation() {
        let code = String(repeating: "let a = [1, 2, 3].map { $0 + 1 }\n", count: 2000)
        #expect(SyntaxTree(code, language: .swift, isCancelled: { true }) == nil)
        let tree = SyntaxTree(code, language: .swift, isCancelled: { false })
        #expect(throws: Never.self) { try #expect(tree?.tokens(isCancelled: { true }) == nil) }
    }

    @Test("The names of languages in Markdown are known", arguments: [
        ("Swift", .swift), ("js", .javaScript), ("jsx", .javaScript), ("SH", .bash), ("py", .python), ("yml", .yaml), (
            "rs",
            .rust,
        ),
        ("text", nil), ("", nil), ("c++", nil),
    ] as [(String, SyntaxLanguage?)])
    func names(_ name: String, _ language: SyntaxLanguage?) {
        #expect(SyntaxLanguage(name: name) == language)
    }
}
