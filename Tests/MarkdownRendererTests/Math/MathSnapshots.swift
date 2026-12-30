#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Writes images of formulas to look at. See ``LayoutSnapshots``.
@MainActor
struct MathSnapshots {
    // MARK: - Private Properties
    private static let mixed = #"""
    The solutions of $ax^2 + bx + c = 0$ are

    $$x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a}$$

    Inline fractions like $\frac{a}{b}$, sums $\sum_{i=1}^n x_i$ and roots $\sqrt{x^2 + y^2}$ stay in the line, with \
    $\hat{x}$, $f$, $\int_0^1 f(x)\,dx$ and $x_{i_j}^{2}$. Long text continues after the formula so that the lines wrap.

    ## A heading with $E = mc^2$ and $\frac{a}{b}$

    - A list with $\alpha \le \beta$
    - and **bold $x$**, *italic $y$*, [link $z$](https://example.com)

    > A quote with $\nabla \cdot \mathbf{E} = \frac{\rho}{\varepsilon_0}$

    $$
    \begin{pmatrix} a & b \\ c & d \end{pmatrix}
    \begin{pmatrix} x \\ y \end{pmatrix} = \sum_{k=0}^{n} \binom{n}{k} \int_{-\infty}^{\infty} e^{-x^2}\,dx
    $$

    | Name | Formula |
    |---|---|
    | Area | $A = \pi r^2$ |

    Invalid: $\frac{1$ and $\unknown{x}$

    $$
    a = \unknown{x} + 1
    $$
    """#

    private static let wide: String = {
        func sum(_ count: Int) -> String {
            (1 ... count).map { "x_{\($0)}" }.joined(separator: " + ")
        }
        return """
        A formula that is a bit too wide is scaled down: $\(sum(11))$, but it stays readable: $\(sum(30))$.

        $$
        \(sum(30))
        $$

        The formula above keeps its size, so that it can scroll.
        """
    }()

    // MARK: - Methods
    @Test("Writes snapshots of formulas", .enabled(if: LayoutSnapshots.directory != nil))
    func writesSnapshotsOfFormulas() async throws {
        try await write(Self.mixed, name: "mixed-light")
        try await write(Self.mixed, appearance: .dark, name: "mixed-dark")
        for scale in [1, 3] as [CGFloat] {
            try await write(Self.mixed, scale: scale, name: "mixed-\(Int(scale))x")
        }
        try await write(Self.mixed, style: RenderStyle(dynamicTypeSize: .accessibility3), name: "mixed-accessibility3")
        try await write(Self.wide, width: 320, name: "wide")
    }

    func write(
        _ source: String,
        renderer: (any MarkdownMathRenderer)? = SwiftMathRenderer(),
        style: RenderStyle = RenderStyle(font: .system(size: 17), dynamicTypeSize: .large),
        width: CGFloat = 360,
        scale: CGFloat = 2,
        appearance: TestAppearance = .light,
        name: String,
    ) async throws {
        guard let directory = LayoutSnapshots.directory else { return }
        let controller = DocumentController(
            document: MarkdownDocument(parsing: source),
            style: style,
            engine: .isolated(),
            attachmentStore: AttachmentStore(),
            mathRenderer: renderer,
        )
        controller.displayScale = scale
        controller.updateLayout(width: width)
        controller.showArea(CGRect(x: 0, y: 0, width: width, height: 5000))
        // The formulas that are not rendered immediately arrive one after the other.
        for _ in 0 ..< 50 {
            try await Task.sleep(for: .milliseconds(5))
            controller.updateLayout(width: width)
        }
        var environment = DrawingEnvironment(tint: .systemBlue, displayScale: scale)
        environment.drawAttachment = controller.attachments.draw
        let size = CGSize(width: width, height: controller.layout.size.height)
        let image = TestImage(
            size: CGSize(width: size.width + 32, height: size.height + 32),
            scale: scale,
            appearance: appearance,
            background: appearance == .dark ? CGColor(gray: 0.1, alpha: 1) : CGColor(gray: 1, alpha: 1),
        ) { context in
            context.translateBy(x: 16, y: 16)
            controller.layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: size), environment: environment)
        }
        image.write(to: URL(filePath: directory).appending(path: "math-\(name).png"))
    }
}
#endif
