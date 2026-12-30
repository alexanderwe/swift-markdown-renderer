/// Tables that all platforms can use, also watchOS.
enum TestTables {
    // MARK: - Public Properties
    static let small = """
    | Planet | Moons | Discovered |
    |:-------|------:|:----------:|
    | Mars | 2 | 1877 |
    | Jupiter | 97 | 1610 |
    | Saturn | 274 | 1655 |
    """

    static let formatted = """
    | Syntax | Result | Notes |
    |--------|--------|-------|
    | `**text**` | **text** | Strong [link](https://example.com/strong) |
    | `*text*` | *text* | |
    | | ~~gone~~ | Footnote-like and `code` in a longer sentence that has to wrap |
    | `$x$` | $x^2 + 1$ | ![A cat](cat.png) |
    """

    static let wide = """
    | Name | Department | Location | Start date | Phone number | Notes |
    |:-----|:-----------|:---------|:----------:|-------------:|:------|
    | Robin Example | Research and Development | Hamburg | 2019-04-01 | +49 40 555 0100 | Works on Mondays, Tuesdays and \
    every other Friday, and answers messages on the days in between |
    | Kim Sample | Customer Support | Copenhagen | 2021-11-15 | +45 55 50 10 20 | None |
    | Sasha Placeholder | Finance | Vienna | 2016-02-01 | +43 1 555 0130 | Only by phone |
    """

    static let rightToLeft = """
    | الكوكب | الأقمار | الاكتشاف |
    |:-------|------:|:----------:|
    | المريخ | 2 | 1877 |
    | المشتري وهو أكبر الكواكب | 97 | 1610 |
    """

    // MARK: - Methods
    static func generated(rows: Int, columns: Int = 5) -> String {
        let words = ["Alpha", "Beta release", "Gamma", "Delta and more", "Epsilon", "Zeta"]
        let header = "| " + (0 ..< columns).map { "Column \($0)" }.joined(separator: " | ") + " |"
        let line = "|" + String(repeating: "---|", count: columns)
        let body = (0 ..< rows).map { row in
            "| " + (0 ..< columns).map { "\(words[(row + $0) % words.count]) \(row)" }.joined(separator: " | ") + " |"
        }
        return ([header, line] + body).joined(separator: "\n")
    }
}
