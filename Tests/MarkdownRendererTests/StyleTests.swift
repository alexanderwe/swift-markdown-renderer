import SwiftUI
import Testing
@testable import MarkdownRenderer

struct StyleTests {
    private struct CustomTableStyle: MarkdownTableStyle {
        // MARK: - Public Properties
        var tint: Color

        // MARK: - Methods
        func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
            MarkdownTableAppearance(border: .separator, cornerRadius: 12, rowSeparator: .separator)
        }

        func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
            MarkdownTableCellAppearance(background: configuration.isHeader ? tint : nil)
        }
    }

    // MARK: - Private Properties
    /// macOS has a single text size.
    private static var ignoresDynamicType: Bool {
        #if os(macOS)
        true
        #else
        false
        #endif
    }

    // MARK: - Methods
    @Test("Styles with different table styles are different cache keys")
    func stylesWithDifferentTableStylesAreDifferentCacheKeys() {
        var first = RenderStyle()
        var second = first
        #expect(first == second)
        #expect(first.hashValue == second.hashValue)

        first.tableStyle = CustomTableStyle(tint: .red)
        second.tableStyle = CustomTableStyle(tint: .blue)
        #expect(first != second)

        second.tableStyle = CustomTableStyle(tint: .red)
        #expect(first == second)
        #expect(first.hashValue == second.hashValue)
    }

    @Test("Styles created from equal environments share one cache entry")
    func stylesCreatedFromEqualEnvironmentsShareOneCacheEntry() {
        // SwiftUI returns different hash values for equal font contexts, so they must not reach the key.
        let styles = Set((0 ..< 200).map { _ in RenderStyle() })
        #expect(styles.count == 1)
    }

    @Test("Dynamic Type and font modifiers change the cache key")
    func dynamicTypeAndFontModifiersChangeTheCacheKey() {
        let fixedSize = Font.custom("Georgia", fixedSize: 17)
        #expect(RenderStyle(font: fixedSize, dynamicTypeSize: .large) != RenderStyle(font: fixedSize, dynamicTypeSize: .xSmall)
            || Self.ignoresDynamicType)
        #expect(RenderStyle(font: .body) != RenderStyle(font: .body.bold()))
    }

    @Test("Uses the font of the environment")
    func usesTheFontOfTheEnvironment() {
        // All platforms have this font. Its size is fixed, because watchOS scales others at the standard text size, too.
        let style = RenderStyle(font: .custom("HelveticaNeue", fixedSize: 21))
        #expect(CTFontCopyPostScriptName(style.bodyFont.ctFont) as String == "HelveticaNeue")
        #expect(style.bodyFont.pointSize == 21)
    }
}
