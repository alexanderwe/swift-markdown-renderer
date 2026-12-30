/// Documents that all platforms can use, also watchOS.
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

    static let inlineHTML = """
    # H<sub>2</sub>O and E = mc<sup>2</sup>

    Water is H<sub>2</sub>O, an area is 10 m<sup>2</sup>, and x<sup>y<sup>2</sup></sup> is nested. The lines above and below \
    a subscript such as CO<sub>2</sub> should have about the same distance as all of the others in this paragraph.

    Press <kbd>Cmd</kbd> + <kbd>Shift</kbd> + <kbd>P</kbd>, or use `code`, <sup>`raised`</sup> and <sub>`lowered`</sub> code.

    <u>Underlined with **bold** and a [link](https://example.com)</u>, <b>bold</b>, <i>italic</i> and <s>deleted</s>.<br>A new \
    line<br><br>and one after an empty line

    <br>

    | Step | Instructions |
    |------|:------------:|
    | 1<br>2<br>3 | Open the settings<br>and choose <kbd>Reset</kbd> |
    | x<sub>1</sub> | One line |

    - مرحبا<br>H<sub>2</sub>O <kbd>Cmd</kbd>
    """

    static let all = [everything, rightToLeft, scripts, oddities, inlineHTML, ""]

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
