/// Sources that are difficult to parse in pieces.
enum TestDocuments {
    /// Documents that combine many features.
    static let mixed = [chat, footnotes, references, nestedLists, codeBlocks, tables, math, html, unicode]

    /// Short documents for special cases. Every prefix of them is parsed, too.
    static let short = [
        // Paragraphs that turn into something else.
        "para\n---\nnext", "para\n===\n\nnext", "a\n-", "a\n- b", "a\n1. b", "a\n2. b", "a\n#", "a\n# b", "a\n#b\nc",
        "para\n```\ncode", "para\n``` x``` y\nz", "a\n***\nb", "a\n* * *\nb", "a\n    b\nc", "# a\n    b\nc",
        "a\n\n    b\n\n    c\nd",
        // Lists that become loose and lazy continuation lines.
        "- a\n- b\n\n- c\n\nd", "- a\n\n  b\n- c", "- a\nlazy\n- b", "> a\nlazy\n\nb", "> - a\nlazy\n> - b", "- a\n\n\n  b\n\nc",
        "1. a\n   - b\n\n     c\n2. d", "- a\n    - b\n        - c\n\n            d", "-\n  a\n-\n\n  b",
        "- a\n+ b\n* c\n1. d\n1) e",
        "-\ta\n\n\tb\n\n\t\tc", "- [ ] a\n- [x] b\n- [y] c", "- a\n  > b\n  > - c\nd\n\ne", ">\ta\n>\t\tb",
        // Fences.
        "```\na\n\nb", "```\na\n```\nb", "~~~ swift\n```\n~~~\n```\nb", "- ```\n  a\n\n  b\nc", "> ```\n> a\nb\n```\nc",
        "````\n```\n````\na",
        // Definitions that arrive after the text.
        "[a] b\n\nc\n\n[a]: /x", "[a]\n\n[a]: /x\n\nb\n\n[a]: /y\n\n[A]", "[a]\n\nb\n\n[a]:\n/x\n'title\nmore'\n\nc",
        "[a]\n\n> [a]: /x\n\nb",
        "[a]: /x\n[b]: /y\nc [a] [b]\n\n[a]\n\nd [b]", "[a]\n\n[a]: /x 'title' no\n\n[a]: /y", "[a][ẞ]\n\nb\n\n[ss]: /x",
        "[a]: <b\\>c> \"d\\\"e&amp;\"\n\nb\n\n[a]",
        "x\n\n![a][b]\n\ny\n\n[b]: </a b> (c)", "[^a]\n\nb\n\n[^a]: c", "[^a]: b\n\nc[^a]\n\nd",
        "[^a]\n\n[^a]: b\n\n[^A]: c\n\nd[^A]",
        "a[^b] c[^d]\n\n[^d]: e[^f]\n\n    g\n\n[^f]: h\n\ni[^f] j[^b]\n\n[^b]: k", "- a[^b]\n\n  [^b]: c\n\nd[^b]",
        "[^a]: b\n[^c]: d\ne[^c]",
        "[^a]\n\n[b]: x\n    [^a]: /y\n\nc [^a]",
        // Tables.
        "| a | b |\n|---|:-:|\n| c | d |\n\ne", "text\n| a | b |\n|---|---|\n| c | d |\nx\n\ne",
        "> x\n> | a |\n> |---|\n> | b |\n\nc",
        "- x\n  | a | b |\n  |---|---|\n  | c | d |\n- y", "a | b\n--|--\nc | d\n\n# e", "| a |\n| b |\n|---|\n| c |",
        "para\n    | a | b |\n|---|---|\n\nb",
        "para\n2. a | b\n|---|---|\n\nb",
        "| a |\n|---|\n> b\n\nc", "| a |\n|---|\n\n| b |\n|---|\n| c |",
        // HTML.
        "<div>\n*a*\n\n*b*\n</div>\n\nc", "<!-- a\n\nb -->\nc", "<pre>\n\na\n</pre>\nb\n\nc", "<b>\na\n\nb", "a <b\nc> d\n\ne",
        // Formulas.
        "$$\na\n\nb\n$$\n\nc", "a $$ b\n\nc\n\n# d\n\ne $$ f", "$a\nb$ c\n\nd", "$a\n- b$\n\nc", "$a\n\nb$ c",
        "- a\n$$\nb\n\nc\n$$\n- d",
        "> $$\n> a\n>\n> b\n> $$\n\nc",
        "> $$\n> a\n\nb $$ c\n\nd", "- $$\n  a\n  $$\n\n  b\n- c", "\\[\na\n\nb\n\\]\n\nc", "\\( a\nb \\) c\n\n\\(d",
        "| $a|b$ | c |\n|---|---|\n| $$d|e$$ | \\(f|g\\) |\n\nh",
        "`a $b` c$\n\n`d\n\n$e$", "`` a ` $b$\n\nc $d$ `` e", "```\n$a$\n\n$$\n```\n\n$b$", "    $a\n    b$\n\nc",
        "a\n\n    $b\n    c$\n\nd",
        "$1 and $2\n\n$a$1 $b$",
        "[$a$]: /x\n\n[$a$] $b$\n\nc", "[b\n$a$]: /x\n\n[b $a$] $b$\n\nc", "[^$a$]: b $c$\n\nd[^$a$] $e$",
        "[a](http://x?$b$) $c$ http://y?$d$ $e$\n\nf",
        "$$\na\n=\nb\n$$\nc", "$$\na\n```\n$$\n```\n\n$b$",
        // Line endings and characters that need special treatment.
        "a\r\nb\r\n\r\n- c\r\n- d\r\n\r\ne", "a\rb\r\rc\r\r    d", "a\r\n\r\n```\r\nb\r\n\r\nc\r\n```\r\nd", "\u{FEFF}# a\n\nb",
        "a\n\n\u{FEFF}# b\n\nc\n\n\u{FEFF}d",
        "\u{FEFF}", "a\u{0}b\n\n\u{1}c\u{2} \u{1B}[0m\n\n`\u{3}`\n\nd",
        "x^[a](b)\n\n^[c]: d\n\n^[c] e", "\n\n\n", " ", "", "a\n\n\n\n", "e\u{301} 👩‍👩‍👧 *f*\n\n🇩🇪 g", "a\\", "a\\\nb  \nc",
        "&amp; &am\n\n&#35;",
    ]

    /// Pieces of syntax to combine at random.
    static let syntax = [
        "a", "b", "é", "👩‍👩‍👧", "5", " ", " ", "  ", "    ", "\t", "\n", "\n", "\n", "\n\n", "\n\n", "\r\n", "\r", "\u{0}", "\u{1}",
        "\u{FEFF}",
        "*", "**", "_", "~~", "`", "``", "```", "\n```\n", "~~~", "$", "$", "$$", "$$", "\\(", "\\)", "\\[", "\\]", "\\",
        "[", "]", "(", ")", "!", "^", "^[", "'", "\"", ":", "[a]", "[b][a]", "\n[a]: /x", "\n[a]: /y 't", "[^a]", "[^b]",
        "\n[^a]: ",
        "\n[^b]: ",
        "> ", "\n> ", "- ", "\n- ", "\n  ", "+ ", "1. ", "\n2) ", "[ ] ", "# ", "\n# ", "---", "\n---\n", "\n===", "=", "-",
        "|", "a|b", "\n|-|", "\n|-|-|\n", "<", "<b>", "</b>", "<sub>", "</sub>", "<kbd>", "</kbd>", "<br>", "<!--", "-->",
        "<div>",
        "\n<pre>", "</pre>", "&amp;", "www.a.b",
        "http://a.b",
        "x@y.z",
    ]

    static let chat = """
    # Quicksort

    Here's the **idea**: pick a *pivot*, then partition. It runs in $O(n \\log n)$ on average, but costs `O(n²)` in the worst case.
    It was published by [Tony Hoare](https://en.wikipedia.org/wiki/Tony_Hoare "Wikipedia") in 1961.

    1. Choose a pivot:
       - the first element, or
       - a random one
         ```swift
         let pivot = values.randomElement()!
         ```
    2. Partition the rest.

       $$
       T(n) = T(k) + T(n - k - 1)
       - \\Theta(n)
       $$

    3. Recurse.

    > **Note:** The recursion depth can reach *n*.
    > > Use a ~~queue~~ stack.
    Lazy line.

    | Case | Time | Space |
    |:-----|:----:|------:|
    | Best | $n \\log n$ | `log n` |
    | Worst | **n²** | n |

    ![Diagram](https://example.com/a.png "A diagram") Visit https://example.com/?a=1&b=2 or mail@example.com.

    ---

    - [x] Explain
    - [ ] Benchmark

    Do you want to see a benchmark next? 👩‍💻
    """

    static let footnotes = """
    First[^1], second[^note] and unknown[^nothing].

    [^1]: The first footnote.

    Text between the definitions[^2] repeats the first[^1].

    [^note]: A long footnote

        with a second paragraph

        - and a list

    > Quoted[^3]

    [^3]: Refers to another one[^4].

    - Item

      [^2]: Inside of a list.

    [^4]: Last
    [^unused]: Nobody refers to this one.
    """

    static let references = """
    See the [guide][], the [API reference][api], [guide] and [missing].

    # [Guide]

    ![Logo][logo]

    - [api]
    - `[api]` and [not *one*][api]

    [guide]: https://example.com/guide "The guide"
    [API]: <https://example.com/api reference>
        'A long
    title'

    Then [guide] again, and [later].

    [guide]: https://example.com/other

    > [logo]: logo.png

    [later]: https://example.com/later
    """

    static let nestedLists = """
    - One
      - Two
        1. Three
        2. Four

           Paragraph in four

        3. Five
    - Six

      > Quote in six
      continued lazily
    * Other list
    + Another list

    10. Ten
    11. Eleven
        - Twelve

    Text

        indented code

        more code
    """

    static let codeBlocks = """
    ```python
    if values[0]:
        return ("$PATH", r"\\(x\\)")


    # Not a heading
    ```
    Text directly after it.
    ~~~
    ```
    still code
    ~~~

    1. ```
       in a list
       ```
       text
    2. ```
       never closed
    end of the list

    ```sh
    never closed either
    - $a$
    """

    static let tables = """
    Prices are $5 and $10 today.
    | Name | Price |
    |------|------:|
    | A \\| B | $5 |
    | `C` | $10 | dropped |
    | D |

    No table | here
    ----

    | a | b |
    |---|
    | still text |
    """

    static let math = """
    Inline $a_1 * b_1 * c$, \\(x_1 \\ne x_2\\) and display $$\\sum_{i=1}^n i$$ in text.

    $$
    \\begin{aligned}
    a &= b \\\\

    c &= d
    \\end{aligned}
    $$

    \\[ E = mc^2 \\]

    Costs $5, or 5$. Escaped \\$x$ and `$code$`.

    Unclosed $$ here

    - Item with
      $$
      x + y
      $$
      and text

    > \\[
    > a
    >
    > b
    > \\]
    """

    static let html = """
    <details>
    <summary>More *text*</summary>

    Some **bold** text with <kbd>⌘</kbd> and <!-- a comment -->.

    </details>

    <!--
    # Not a heading

    $x$
    -->
    After
    """

    static let unicode = """
    # Überschrift 🎉

    Zażółć *gęślą* jaźń, 你好**世界**。 e\u{301}\u{301} and 👨‍👩‍👧‍👦🇩🇪.

    عربي **نص** و $x$

    - ☑️ `👍🏽`

    | 👩‍🚀 | ñ |
    |---|---|
    | \u{1F1E9}\u{1F1EA} | n\u{303} |
    """
}
