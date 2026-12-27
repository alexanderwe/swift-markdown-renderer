#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import Foundation
import Testing
@testable import MarkdownRenderer

/// A mistake here crashes the test process, because an overflow of the stack cannot be caught.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct HostileFormulaTests {
    private static let maximumLength = LaTeXTranslator.maximumLength

    /// Patterns that are nested as deeply as the maximum length allows. `@` is the content.
    static let nestedPatterns = [
        "{", "{@}", #"\sqrt "#, #"\sqrt{@}"#, #"\sqrt[@]x"#, #"\frac1"#, #"\frac{@}1"#, "x^{@}", "x_{@}", #"\left(@\right)"#,
        #"\left("#, #"\hat "#, #"\vec{@}"#, #"\widehat{@}"#, #"\bm "#, #"\text{@}"#, #"\boxed{@}"#, #"\cancel{@}"#,
        #"\begin{pmatrix}@\end{pmatrix}"#, #"\begin{array}{c|c}@&@\end{array}"#, #"\begin{cases}@\end{cases}"#, #"1\over "#,
        #"\binom1"#, #"\overbrace{@}"#, #"\substack{@}"#, #"\ce{@}"#, #"\braket{@}"#, #"\abs{@}"#, #"\operatorname{@}"#,
        #"\tag{@}"#, #"\color{@}"#, #"\phantom{@}"#, #"\xrightarrow[@]{@}"#, #"\begin{math}@\end{math}"#, "'^{@}",
    ]

    @Test("Survives formulas that are nested as deeply as possible", arguments: nestedPatterns)
    func survivesDeepNesting(pattern: String) async {
        let parts = pattern.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let end = parts.count > 1 ? parts[1].replacing("@", with: "") : ""
        let depth = Self.maximumLength / (parts[0].utf8.count + end.utf8.count)
        await render(Self.nest(parts[0], end, depth, around: ""))
    }

    static let repeatedPatterns = [
        "x", #"\sum_a^b"#, #"\frac12"#, #"\left(x\right)"#, #"\int"#, "👩‍👩‍👧", "中", "é", "^x", "_x", "&", #"\\"#, #"&\\"#, "{}", "'",
        #"\Big("#, #"\Huge W"#, #"\underbrace{x}"#, #"\begin{matrix}a\end{matrix}"#, #"\ce{->[a][b]}"#, "$", #"\"#, "~", "[", "]",
    ]

    @Test("Survives long formulas", arguments: repeatedPatterns, ["@", #"\begin{pmatrix}@\end{pmatrix}"#, #"\overbrace{@}"#, #"\sqrt{@}"#])
    func survivesLongFormulas(pattern: String, surrounding: String) async {
        let count = (Self.maximumLength - surrounding.utf8.count) / pattern.utf8.count
        await render(surrounding.replacing("@", with: String(repeating: pattern, count: count)))
    }

    static let largeBrackets = [
        nest(#"\left("#, #"\right)"#, 18, around: #"\begin{matrix}x\#(String(repeating: #"\\"#, count: 99))x\end{matrix}"#),
        nest(#"\left("#, #"\right)"#, 18, around: #"\rule{1em}{49em}"#),
        nest(#"\overbrace{"#, "}", 18, around: String(repeating: "W", count: 3000)),
        nest(#"\left("#, #"\right)"#, 100, around: nest(#"\frac1"#, "", 300, around: "x")),
    ]

    @Test("Survives large brackets around large content", arguments: largeBrackets)
    func survivesLargeBrackets(latex: String) async {
        await render(latex)
    }

    private static func nest(_ beginning: String, _ end: String, _ depth: Int, around content: String) -> String {
        String(repeating: beginning, count: depth) + content + String(repeating: end, count: depth)
    }

    private func render(_ latex: String) async {
        #expect(latex.utf8.count <= Self.maximumLength)
        let start = ContinuousClock.now
        let image = try? await SwiftMathRenderer().render(latex, configuration: .test(.display, scale: 3))
        let time = ContinuousClock.now - start
        if time > .milliseconds(100) { print("SLOW \(time) \(latex.prefix(40)) \(image.map { "\($0.size)" } ?? "invalid")") }
    }
}
#endif
