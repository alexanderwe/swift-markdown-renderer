#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import Testing
@testable import MarkdownRenderer

/// Formulas as language models write them. ``MathSnapshots`` shows how they look.
@Suite(.timeLimit(.minutes(1)))
struct CommonFormulaTests {
    // MARK: - Public Properties
    static let formulas = #"""
    x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a}
    \sin^2\theta + \cos^2\theta = 1
    \lim_{x \to 0} \frac{\sin x}{x} = 1
    \int_{-\infty}^{\infty} e^{-x^2}\,\mathrm{d}x = \sqrt{\pi}
    \oint_{\partial S} \vec{B} \cdot d\vec{\ell} = \mu_0 I
    \iint_D f(x,y)\,dA \quad \iiint_V \int\limits_0^1 x \, dx
    \sum_{\substack{i=1 \\ j \neq i}}^n x_{ij} \prod_{i=1}^{n} x_i
    \binom{n}{k} = \frac{n!}{k!(n-k)!}
    \dfrac{a}{b} \tfrac{a}{b} \cfrac{1}{1 + \cfrac{1}{x}} \frac12
    \sqrt[3]{x} + \sqrt{x + \sqrt{y}}
    x' + x'' = f'(x) + y^{\prime}
    P(A \mid B) = \frac{P(B \mid A)\,P(A)}{P(B)}
    \sigma^2 = \mathbb{E}\left[(X - \mu)^2\right]
    f(x) = \frac{1}{\sigma\sqrt{2\pi}} \exp\left(-\frac{(x-\mu)^2}{2\sigma^2}\right)
    X \sim \mathcal{N}(\mu, \sigma^2) \quad A \perp\!\!\!\perp B
    \operatorname{Var}(X) = \operatorname{E}[X^2] - (\operatorname{E}[X])^2
    \hat{\beta} = (X^\top X)^{-1} X^\top y
    \text{Attention}(Q, K, V) = \text{softmax}\left(\frac{QK^\top}{\sqrt{d_k}}\right)V
    \theta^* = \operatorname*{arg\,max}_\theta \, \mathcal{L}(\theta)
    \underset{\theta}{\operatorname{arg\,min}} \; \mathcal{L}(\theta)
    \nabla_\theta J(\theta) = \mathbb{E}_{\pi_\theta}\left[\nabla_\theta \log \pi_\theta(a|s)\, Q^\pi(s,a)\right]
    D_{\mathrm{KL}}(P \parallel Q) = \sum_x P(x) \log\frac{P(x)}{Q(x)}
    \mathbf{W} \in \mathbb{R}^{m \times n}, \mathbb{1}_{x>0}, \mathcal{O}(n \log n)
    \left\| \mathbf{x} \right\|_2 = \lVert x \rVert \lvert x \rvert \abs{x} \norm{x}
    \text{MSE} = \frac{1}{n} \sum_{i=1}^{n} (y_i - \hat{y}_i)^2
    R^2 = 1 - \frac{SS_{\text{res}}}{SS_{\text{tot}}}
    F = G\frac{m_1 m_2}{r^2}
    i\hbar\frac{\partial}{\partial t}\Psi = \hat{H}\Psi
    \nabla \times \mathbf{E} = -\frac{\partial \mathbf{B}}{\partial t}
    \langle \psi | \hat{A} | \psi \rangle = \braket{\phi|\psi} \ket{0} \bra{1}
    R_{\mu\nu} - \tfrac{1}{2} R g_{\mu\nu} = \frac{8\pi G}{c^4} T_{\mu\nu}
    \Delta G^\circ = -RT \ln K \quad 90^\circ \quad 45°
    \ce{2H2 + O2 -> 2H2O}
    \ce{CO3^2-} \ce{A <=> B} \ce{^{227}_{90}Th+}
    \mathrm{2H_2 + O_2 \rightarrow 2H_2O} \xrightarrow{\Delta} \xrightarrow[b]{a}
    \begin{aligned} a &= b + c \\ &= d \end{aligned}
    \begin{align} a &= b \label{eq:1} \\ c &= d \notag \\ \end{align}
    \begin{align*} a &= b + c \\[4pt] &= d \end{align*}
    \begin{equation} E = mc^2 \end{equation}
    \begin{gather*} a = b \\ c = d \end{gather*}
    \begin{split} a &= b \\ &= c \end{split}
    \begin{multline} a + b \\ + c \end{multline}
    \begin{alignat}{2} a &= b &\quad c &= d \end{alignat}
    f(x) = \begin{cases} x^2 & \text{if } x \ge 0 \\ -x & \text{otherwise} \end{cases}
    \begin{pmatrix} a & b \\ c & d \end{pmatrix} \begin{Bmatrix} a \\ b \end{Bmatrix}
    \begin{bmatrix} 1 & \cdots & 0 \\ \vdots & \ddots & \vdots \\ 0 & \cdots & 1 \end{bmatrix}
    \begin{vmatrix} a & b \\ c & d \end{vmatrix} = ad - bc
    \left[\begin{array}{cc|c} 1 & 2 & 3 \\ 4 & 5 & 6 \end{array}\right]
    \begin{array}{l|r} a & b \\ \hline c & d \end{array}
    \boxed{x = 42} \tag{1}
    \overline{AB} \parallel \underline{CD} \perp \overrightarrow{EF}
    \overbrace{a + b}^{n} + \underbrace{c + d}_{\text{sum}}
    \overset{!}{=} \stackrel{def}{=} \triangleq \coloneqq
    \bigl( x \bigr) \Bigl[ y \Bigr] \biggl\{ z \biggr\} \Bigg| w
    \left. \frac{df}{dx} \right|_{x=0} = \left\lfloor \frac{x}{2} \right\rfloor
    \left\{ x \in \mathbb{R} \;\middle|\; x > 0 \right\}
    \forall \varepsilon > 0 \; \exists \delta > 0 \therefore A \implies B \iff C
    A \cup B \cap C \setminus D \subseteq E \subsetneq \varnothing
    a \equiv b \pmod{n} \quad \gcd(a,b) \quad \limsup_{n\to\infty}
    \dot{x} \ddot{x} \tilde{x} \bar{x} \widehat{xyz} \widetilde{abc}
    \color{red}{x} + \textcolor{blue}{y} \cancel{x}
    50\% \text{ of } \$100 \text{ if $x > 0$, für 中文}
    \mathbb{Z} \mathfrak{g} \mathscr{L} \mathsf{T} \mathtt{x} \boldsymbol{\beta} \bm{x}
    \hspace{1cm} a \! b \: c \; d ~ \phantom{x} \{1, 2, \dots, n\}
    1{,}000 + {}_2F_1 + 5\,\text{km/h}
    """#.split(separator: "\n").map(String.init)

    // MARK: - Methods
    @Test("Draws common formulas", arguments: formulas, [MarkdownMathConfiguration.Style.inline, .display])
    func drawsCommonFormulas(latex: String, style: MarkdownMathConfiguration.Style) async throws {
        let image = try await SwiftMathRenderer().render(latex, configuration: .test(style))
        #expect(image.size.width > 30)
        #expect((10 ... 100).contains(image.size.height))
    }

    /// If one of these fails after an update of SwiftMath, it can move to the list above.
    @Test("Shows the source of formulas that SwiftMath does not support", arguments: [
        #"\SI{9.81}{\metre\per\second}"#, #"\newcommand{\R}{\mathbb{R}} \R"#, #"\DeclareMathOperator{\E}{E} \E"#,
        #"\def\R{x} \R"#,
        #"\genfrac{(}{)}{0pt}{}{n}{k}"#, #"\sideset{_a}{_c}\sum"#, #"a \kern 1em b"#, #"\pdv{f}{x}"#, #"\verb|x|"#,
        #"\xlongequal{x}"#,
        #"\begin{tabular}{cc} a & b \end{tabular}"#, #"\begin{CD} A @>>> B \end{CD}"#,
    ])
    func rejectsUnsupportedFormulas(latex: String) async {
        await #expect(throws: MarkdownMathError.self) {
            try await SwiftMathRenderer().render(latex, configuration: .test())
        }
    }
}
#endif
