#if Math && (os(iOS) || os(macOS) || os(visionOS))
import Testing
@testable import MarkdownRenderer

struct LaTeXTranslatorTests {
    @Test("Replaces what SwiftMath does not know", arguments: [
        (#"a \nonumber b"#, #"a   b"#),
        (#"x\color{red}y"#, #"x y"#),
        (#"\hdots x"#, #"\ldots  x"#),
        (#"a \leadsto b"#, #"a \mathrel{⇝}  b"#),
        (#"\alpha*2"#, #"\alpha *2"#),
        (#"\left( a \middle| b \right)"#, #"\left( a \right.\left | b \right)"#),
        (#"\abs{x}"#, #"\left| x\right| "#),
        (#"\braket{a|b}"#, #"\left\langle a|b\right\rangle "#),
        (#"\braket{a}{b}"#, #"\left\langle a|b\right\rangle "#),
        (#"\sqrt[3]{x}"#, #"\sqrt[\scriptscriptstyle 3]{x}"#),
        (#"\operatorname*{arg\,max}_x"#, #"\operatorname*{arg\ max}_x"#),
        (#"\operatorname{E}[X]"#, #"\mathrm{E}[X]"#),
        (#"\tfrac12"#, #"\mathord{\textstyle\frac{1}{2}}"#),
        (#"\hspace{1cm}"#, #"\rule{1cm}{0pt}"#),
        (#"f'' + f^\prime"#, #"f′′ + f′"#),
        (#"a + {}_2F"#, #"a + {\mathord{}}_2F"#),
        (#"1{,}000"#, #"1\mathord{,}000"#),
    ])
    func replacesUnknownCommands(latex: String, expected: String) throws {
        #expect(try LaTeXTranslator.translate(latex, style: .display) == expected)
    }

    @Test("Keeps texts, and draws the formulas in them", arguments: [
        (#"\text{don't}"#, #"{\text{don't}}"#),
        (#"\text{if $x'$ then}"#, #"{\text{if }{x′}\text{ then}}"#),
        (#"\text{for \$5}"#, #"{\text{for \$5}}"#),
        (#"\textnormal{a}"#, #"{\text{a}}"#),
        (#"a \tag{1}"#, #"a \qquad{\text{(1)}}"#),
    ])
    func translatesTexts(latex: String, expected: String) throws {
        #expect(try LaTeXTranslator.translate(latex, style: .display) == expected)
    }

    @Test("Turns arrays into the environments of SwiftMath", arguments: [
        (#"\begin{array}{cc}a&b\end{array}"#, #"\begin{matrix}a&b\end{matrix}"#),
        (#"\begin{array}{ll}a&b\end{array}"#, #"\begin{matrix*}[l]a&b\end{matrix*}"#),
        (#"\begin{array}{rcl}a&=&b\end{array}"#, #"\begin{eqnarray}a&=&b\end{eqnarray}"#),
        (#"\begin{array}{c|c}a&b\\[2pt]c&d\\ \hline\end{array}"#, #"\begin{matrix}a&\vert &b\\c&\vert &d\end{matrix}"#),
        (#"\begin{subequations}a\end{subequations}"#, "a"),
    ])
    func translatesArrays(latex: String, expected: String) throws {
        #expect(try LaTeXTranslator.translate(latex, style: .display) == expected)
    }

    @Test("Only draws small operators in a line of text")
    func drawsSmallOperators() throws {
        let latex = #"\sum_i x"#
        #expect(try LaTeXTranslator.translate(latex, style: .display) == latex)
        #expect(try LaTeXTranslator.translate(latex, style: .inline) == #"\mathop{\textbf{∑}}_i x"#)
        #expect(try LaTeXTranslator.translate(#"\displaystyle"# + latex, style: .inline) == #"\displaystyle"# + latex)
    }

    @Test("Translates chemical equations", arguments: [
        ("H2O", #"\mathrm{H}_{2}\mathrm{O}"#),
        ("2 H2", #"2\, \mathrm{H}_{2}"#),
        ("SO4^2-", #"\mathrm{SO}_{4}^{2-}"#),
        ("Na+ + Cl-", #"\mathrm{Na}^{+} + \mathrm{Cl}^{-}"#),
        ("Ca(OH)2", #"\mathrm{Ca}(\mathrm{OH})_{2}"#),
        ("CH3-CH=O", #"\mathrm{CH}_{3}\mathord{-}\mathrm{CH}\mathord{=}\mathrm{O}"#),
        ("^{4}_{2}He", #"{}^{4}_{2}\mathrm{He}"#),
        ("A <=> B", #"\mathrm{A} \rightleftharpoons  \mathrm{B}"#),
        ("A ->[H2O] B", #"\mathrm{A} \xrightarrow[]{\mathrm{H}_{2}\mathrm{O}} \mathrm{B}"#),
        ("CO2 ^", #"\mathrm{CO}_{2} \uparrow "#),
        ("CuSO4 * 5H2O", #"\mathrm{CuSO}_{4} \cdot  5\,\mathrm{H}_{2}\mathrm{O}"#),
        ("NaCl(aq)", #"\mathrm{NaCl}(\mathrm{aq})"#),
    ])
    func translatesChemicalEquations(source: String, expected: String) {
        #expect(ChemicalEquation.latex(for: source) == expected)
    }
}
#endif
