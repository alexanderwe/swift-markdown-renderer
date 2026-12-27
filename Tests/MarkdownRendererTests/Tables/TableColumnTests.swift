#if !os(watchOS)
import CoreGraphics
import Testing
@testable import MarkdownRenderer

struct TableColumnTests {
    private func column(_ natural: CGFloat, minimum: CGFloat = 40, smallest: CGFloat = 20) -> TableColumn {
        TableColumn(natural: natural, minimum: min(natural, minimum), smallest: min(natural, smallest))
    }

    @Test("A table that fits is only as wide as its content", arguments: [nil, 200] as [CGFloat?])
    func aTableThatFits(limit: CGFloat?) {
        #expect([column(50), column(250)].widths(fitting: 300, limit: limit) == [50, 250])
        #expect([TableColumn]().widths(fitting: 300, limit: limit) == [])
    }

    @Test("Shrinking takes the space from the columns with long texts")
    func shrinkingIsFair() {
        let widths = [column(50), column(900), column(400)].widths(fitting: 300, limit: nil)
        #expect(widths.reduce(0, +) == 300)
        #expect(widths[0] == 50)
        // The longer text gets more space, but not in proportion to its length.
        #expect(widths[1] > widths[2] && widths[1] < 2 * widths[2])
    }

    @Test("Words are only divided if there is no other way")
    func wordsStayWhole() {
        let columns = [column(200, minimum: 120), column(900, minimum: 50), column(100, minimum: 90)]
        let widths = columns.widths(fitting: 270, limit: nil)
        #expect(widths.reduce(0, +) == 270)
        #expect(zip(widths, columns).allSatisfy { $0 >= $1.minimum })

        // The longest text gets the most space, but never more than its words need.
        let narrow = columns.widths(fitting: 130, limit: nil)
        #expect(narrow.reduce(0, +) == 130)
        #expect(narrow[1] == 50 && narrow[0] > narrow[2] && narrow[2] >= 20)

        // A column that is too narrow for a letter is of no use.
        #expect(columns.widths(fitting: 10, limit: nil) == [20, 20, 20])
    }

    @Test("A table that scrolls limits its columns, but does not divide words that fit on the screen")
    func scrollingLimitsTheColumns() {
        let columns = [column(80), column(900), column(700, minimum: 280), column(700, minimum: 500)]
        #expect(columns.widths(fitting: 360, limit: 250) == [80, 250, 280, 360])
    }

    @Test("Limited columns use the space that is left")
    func limitedColumnsUseTheSpace() {
        let widths = [column(80), column(900)].widths(fitting: 360, limit: 250)
        #expect(widths == [80, 280])
    }
}
#endif
