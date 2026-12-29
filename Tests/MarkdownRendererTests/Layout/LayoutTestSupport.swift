#if !os(watchOS)
import CoreGraphics
import Foundation
import ImageIO
import MarkdownCore
import SwiftUI
import UniformTypeIdentifiers
@testable import MarkdownRenderer

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

enum TestAppearance: Sendable {
    case light
    case dark

    @MainActor
    func perform(_ body: () -> Void) {
        #if canImport(UIKit)
        UITraitCollection(userInterfaceStyle: self == .dark ? .dark : .light).performAsCurrent(body)
        #else
        NSAppearance(named: self == .dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance(body)
        #endif
    }
}

extension DrawingEnvironment {
    static let test = DrawingEnvironment(tint: .systemBlue, displayScale: 2)
}

/// A drawing whose pixels can be examined.
struct TestImage {
    // MARK: - Public Properties
    let width: Int
    let height: Int
    let scale: CGFloat
    let pixels: [UInt8]
    let cgImage: CGImage?

    var inkBounds: CGRect {
        bounds { _, _, _, alpha in alpha > 60 }
    }

    // MARK: - Initializers
    @MainActor
    init(
        size: CGSize,
        scale: CGFloat = 2,
        appearance: TestAppearance = .light,
        background: CGColor? = nil,
        draw: (CGContext) -> Void,
    ) {
        let width = max(1, Int((size.width * scale).rounded(.up)))
        let height = max(1, Int((size.height * scale).rounded(.up)))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        var image: CGImage?
        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            ) else { return }
            if let background {
                context.setFillColor(background)
                context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            }
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: scale, y: -scale)
            appearance.perform { draw(context) }
            image = context.makeImage()
        }
        self.width = width
        self.height = height
        self.scale = scale
        self.pixels = pixels
        self.cgImage = image
    }

    // MARK: - Methods
    /// The smallest area that contains all pixels for which the closure returns `true`, in points.
    func bounds(where matches: (_ red: UInt8, _ green: UInt8, _ blue: UInt8, _ alpha: UInt8) -> Bool) -> CGRect {
        var bounds = CGRect.null
        for y in 0 ..< height {
            for x in 0 ..< width {
                let offset = (y * width + x) * 4
                guard matches(pixels[offset], pixels[offset + 1], pixels[offset + 2], pixels[offset + 3]) else { continue }
                bounds = bounds.union(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        return bounds.applying(CGAffineTransform(scaleX: 1 / scale, y: 1 / scale))
    }

    func write(to url: URL) {
        guard let cgImage,
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return }
        CGImageDestinationAddImage(destination, cgImage, nil)
        CGImageDestinationFinalize(destination)
    }
}

extension LayoutRequest {
    /// - Parameter style: By default, all platforms use the same font size. The body font of tvOS is much larger.
    init(
        _ source: String,
        width: CGFloat = 360,
        style: RenderStyle = RenderStyle(font: .system(size: 17)),
        attachments: AttachmentSizes = [:],
    ) {
        self.init(
            document: MarkdownDocument(parsing: source),
            width: width,
            style: style,
            attachments: attachments,
            visibleRect: CGRect(x: 0, y: 0, width: width, height: 800),
        )
    }
}

extension LayoutEngine {
    /// An engine that shares nothing with other tests.
    static func isolated() -> LayoutEngine {
        LayoutEngine(cache: LayoutCache())
    }

    func finishedLayout(_ request: LayoutRequest, reusing previous: DocumentLayout = .empty) -> DocumentLayout {
        layout(request, reusing: previous, budget: .seconds(60))
    }
}

enum TestDocuments {
    // MARK: - Public Properties
    static let everything = """
    # Heading with `code` and *emphasis*

    A paragraph with **bold**, *italic*, ***both***, ~~deleted~~ and `inline code` that is long enough to wrap onto \
    another line, with a [link to a page](https://example.com) and a footnote[^1].

    ## Lists

    - First item
    - Second item with `code`
      - Nested item that is a little longer so that it has to wrap at the edge
        - Third level
    - [x] Done
    - [ ] Open

    1. One
    2. Two

       A second paragraph in the item.
    3. Three

    > A quote with *emphasis*
    >
    > > and a nested quote
    >
    > ```swift
    > let quoted = true
    > ```

    ```swift
    func greet(_ name: String) -> String {
    \t"Hello, \\(name)! This line is so long that it cannot fit into the available width."
    }

    ```

    ---

    | Name | Value |
    |------|------:|
    | `a` | 1 |
    | **b** | 2 |

    An image ![A cat on a sofa](cat.png) in the text.

    <div>Raw *HTML*</div>

    A line\\
    and another one after a <b>hard</b> break.

    [^1]: The footnote with a [link](https://example.com/2).
    """

    static let rightToLeft = """
    # عنوان مع `code`

    هذه فقرة طويلة باللغة العربية تحتوي على كلمة SwiftUI وعلى `inline code` وعلى [رابط](https://example.com) في منتصف النص.

    - العنصر الأول
    - العنصر الثاني
      - عنصر متداخل

    1. واحد
    2. اثنان

    > اقتباس قصير

    ```swift
    let code = "left to right"
    ```
    """

    static let scripts = """
    中文段落包含一些文字，用来测试没有空格的换行是否正确，并且估计的高度应该接近真实的高度。

    日本語の段落です。`コード`も含まれています。

    한국어 문단도 있습니다. 단어 단위로 줄이 바뀌어야 합니다.

    Emoji 👩‍👩‍👧 and 👍🏽 and flags 🇩🇪🇯🇵, combining e\u{301} a\u{308}\u{301} and Zalgo t\u{334}\u{321}e\u{335}\u{322}x\u{336}t.

    Mixed שלום עולם and English, then مرحبا again.

    ไทยไม่มีช่องว่างระหว่างคำ और हिन्दी भी
    """

    static let oddities = """
    `code first` and then text, also a very long `code span that has to be wrapped because it does not fit on one line`.

    -

    - `a`

    ```
    ```

    ```


    ```

    &#8291;

    ![](empty.png)

    [`linked code`](https://example.com) and [**bold *both* link**](https://example.com/b)

    120. Large number
    121. Next

    AVeryLongWordWithoutAnyBreakOpportunityThatIsWiderThanTheAvailableWidthOfTheDocument
    """

    static let all = [everything, rightToLeft, scripts, oddities, ""]

    // MARK: - Methods
    /// Text with the usual mix of short and long paragraphs, headings, lists and code. The same for every call.
    static func long(paragraphs: Int) -> String {
        var words = WordGenerator()
        return (0 ..< paragraphs).map { index in
            switch index % 10 {
            case 0: "## \(words.sentence(length: 2 ... 6))"
            case 4: (0 ..< 3).map { _ in "- \(words.sentence(length: 3 ... 25))" }.joined(separator: "\n")
            case 7: "```swift\nlet value\(index) = compute(\(index))\nprint(value\(index))\n```"
            default: (0 ... index % 4).map { _ in words.sentence(length: 5 ... 30) }.joined(separator: " ")
            }
        }.joined(separator: "\n\n")
    }
}

/// Produces sentences without meaning whose words are as long as in real English text.
private struct WordGenerator {
    // MARK: - Private Properties
    private static let words = """
    the of and to a in is that for it as was with be by on not he this are or his from at which but have an they you were \
    their one all we can has there been if more when will would who so no value request response each because different \
    document layout engine example function between however implementation through performance several another without \
    important information available configuration while during application text small large quickly understanding
    """.split(whereSeparator: \.isWhitespace)

    private var state: UInt64 = 42

    // MARK: - Methods
    mutating func sentence(length: ClosedRange<Int>) -> String {
        let count = length.lowerBound + next(length.count)
        var result = (0 ..< count).map { _ in
            let word = Self.words[next(Self.words.count)]
            return switch next(40) {
            case 0: "**\(word)**"
            case 1: "*\(word)*"
            case 2: "`\(word)`"
            case 3: "[\(word)](https://example.com)"
            case 4: "\(word),"
            default: String(word)
            }
        }.joined(separator: " ")
        result = result.prefix(1).uppercased() + result.dropFirst()
        return result + "."
    }

    /// A linear congruential generator, because the documents must not change between test runs.
    private mutating func next(_ limit: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((state >> 33) % UInt64(limit))
    }
}

extension LayoutDecoration.Kind {
    var isCodeBackground: Bool {
        if case .codeBackground = self { true } else { false }
    }

    var isCopyButton: Bool {
        if case .copyButton = self { true } else { false }
    }
}
#endif
