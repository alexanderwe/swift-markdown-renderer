#if !os(watchOS) && !os(tvOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

@MainActor
struct CopyButtonTests {
    // MARK: - Private Properties
    private static let source = "Text\n\n```swift\nlet a = 1\n\nlet b = 2\n```\n\nEnd"

    #if canImport(UIKit)
    private let host = HostedTextView("")
    private var view: MarkdownTextView { host.textView }
    private var copiedText: String? { view.pasteboard.string }
    #else
    private let stage = TestStage("")
    private var view: MarkdownTextView { stage.view }
    private var copiedText: String? { view.pasteboard.string(forType: .string) }
    #endif

    /// How many buttons for copying assistive technologies find in a short document.
    private var spokenButtonCount: Int {
        #if canImport(UIKit)
        (0 ..< view.accessibilityElementCount())
            .compactMap { view.accessibilityElement(at: $0) as? UIAccessibilityElement }
            .flatMap { $0.accessibilityElements ?? [] }
            .count { $0 is UIKitCopyElement }
        #else
        view.accessibilityChildren()?.count { $0 is CopyAccessibilityElement } ?? 0
        #endif
    }

    // MARK: - Initializers
    init() {
        // The tests must not replace what the user has copied.
        view.pasteboard = .withUniqueName()
    }

    // MARK: - Methods
    #if canImport(UIKit)
    private func scroll(to y: CGFloat) { host.scroll(to: y) }
    private func press(_ button: CopyButton) { button.sendActions(for: .primaryActionTriggered) }
    private func layOut() { host.window.layoutIfNeeded() }
    #else
    private func scroll(to y: CGFloat) { stage.scroll(to: y) }
    private func press(_ button: CopyButton) { button.performClick(nil) }
    private func layOut() { stage.window.layoutIfNeeded() }
    #endif

    private func show(_ source: String, animated: Bool = false) {
        view.setDocument(MarkdownDocument(parsing: source), animated: animated)
        layOut()
    }

    @Test("Copies the code as it is written in the source")
    func copiesTheCode() throws {
        show(Self.source)
        let button = try #require(view.copyButtons.values.first)
        #expect(view.copyButtons.count == 1 && button.superview === view)
        #expect(button.frame == view.controller.layout.decorations.first { $0.kind.isCopyButton }?.frame)
        press(button)
        #expect(copiedText == "let a = 1\n\nlet b = 2")
    }

    @Test("Copies a long block completely, although most of it is not on screen")
    func copiesLongBlocks() throws {
        let code = (0 ..< 3000).map { "    line \($0)" }.joined(separator: "\n")
        show("```\n\(code)\n```")
        try press(#require(view.copyButtons.values.first))
        #expect(copiedText == code)
    }

    @Test("While a message is received, the button stays the same and copies what is there")
    func copiesReceivedCode() throws {
        show("```swift\n", animated: true)
        #expect(view.copyButtons.isEmpty)
        show("```swift\nlet a", animated: true)
        let button = try #require(view.copyButtons.values.first)
        show("```swift\nlet a = 1\nlet b", animated: true)
        #expect(view.copyButtons.values.first === button)
        press(button)
        #expect(copiedText == "let a = 1\nlet b")
    }

    @Test("The button shows for a moment that the code was copied")
    func confirmsCopying() async throws {
        show(Self.source)
        let button = try #require(view.copyButtons.values.first)
        #expect(!button.isConfirming)
        press(button)
        #expect(button.isConfirming)
        // Another update of the layout does not end it.
        show(Self.source + " and more")
        #expect(view.copyButtons.values.first === button && button.isConfirming)
        for _ in 0 ..< 500 where button.isConfirming { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!button.isConfirming)
    }

    @Test("Buttons only exist near the visible area")
    func buttonsAreRemoved() {
        show((0 ..< 200).map { "```\ncode \($0)\n```" }.joined(separator: "\n\n"))
        let first = Set(view.copyButtons.keys)
        #expect(!first.isEmpty && first.count < 60)
        scroll(to: 6000)
        #expect(!view.copyButtons.isEmpty && first.isDisjoint(with: view.copyButtons.keys))
        #expect(view.subviews.count { $0 is CopyButton } == view.copyButtons.count)
    }

    @Test("A style can hide the button")
    func stylesHideTheButton() {
        show(Self.source)
        view.codeBlockStyle = .plain
        layOut()
        #expect(view.copyButtons.isEmpty && !view.subviews.contains { $0 is CopyButton })
        view.codeBlockStyle = .automatic
        layOut()
        #expect(view.copyButtons.count == 1)
    }

    @Test("A block with a view of the app has no button, but the others keep theirs")
    func customBlocksHaveNoButton() {
        show("```a\ndiagram\n```\n\n```swift\ncode\n```")
        #expect(view.copyButtons.count == 2)
        view.setBlockView(for: .codeBlock(language: "a")) { _ in Color.red.frame(height: 50) }
        layOut()
        let (diagram, code) = (view.document.segments[0].id.block, view.document.segments[1].id.block)
        #expect(Set(view.copyButtons.keys) == [code])
        #expect(view.subviews.count { $0 is CopyButton } == 1)
        // Not even the space for the header is left.
        #expect(view.controller.layout.units[0].frame == CGRect(x: 0, y: 0, width: view.bounds.width, height: 50))
        #expect(!view.controller.layout.decorations.contains { $0.frame.minY < 50 })
        #expect(spokenButtonCount == 1)

        view.removeBlockView(for: .codeBlock(language: "a"))
        layOut()
        #expect(Set(view.copyButtons.keys) == [diagram, code] && spokenButtonCount == 2)
    }

    #if canImport(UIKit)
    @Test("The button receives the touches in front of the text, in an area that is large enough for a finger")
    func theButtonReceivesTouches() throws {
        view.font = .systemFont(ofSize: 12)
        show(Self.source)
        let button = try #require(view.copyButtons.values.first)
        #expect(button.frame.height < 44)
        // The first touch adds the view for selecting text, which covers everything.
        #expect(view.hitTest(CGPoint(x: button.frame.midX, y: button.frame.midY), with: nil) === button)
        #expect(view.selectionView != nil)
        #expect(view.hitTest(CGPoint(x: button.frame.midX, y: button.frame.midY - 21), with: nil) === button)
        #expect(view.hitTest(CGPoint(x: button.frame.midX, y: button.frame.midY - 23), with: nil) !== button)
    }

    @Test("VoiceOver finds a button before the code and can press it, also if the block is not on screen")
    func voiceOverFindsTheButton() throws {
        show(Self.source + String(repeating: "\n\nText", count: 100) + "\n\n```\nlast\n```")
        func parts(at index: Int) throws -> [UIAccessibilityElement] {
            let unit = try #require(view.accessibilityElement(at: index) as? UIAccessibilityElement)
            return try #require(unit.accessibilityElements as? [UIAccessibilityElement])
        }
        let first = try parts(at: 1)
        #expect(first.count == 2 && first[0].accessibilityTraits == .button)
        #expect(first[0].accessibilityLabel == "Copy Code")
        #expect(first[0].accessibilityFrame.size == view.copyButtons.values.first?.frame.size)
        let button = try #require(view.copyButtons.values.first)
        #expect(button.accessibilityHitTest(CGPoint(x: 5, y: 5), event: nil) as? UIKitCopyElement === first[0])
        let last = try parts(at: view.accessibilityElementCount() - 1)
        #expect(last.count == 2 && last[0].accessibilityActivate())
        #expect(copiedText == "last")
        view.codeBlockStyle = .plain
        layOut()
        #expect(try parts(at: 1).count == 1)
    }
    #else
    @Test("The button receives the clicks in front of the text")
    func theButtonReceivesClicks() throws {
        show(Self.source)
        let button = try #require(view.copyButtons.values.first)
        let point = view.convert(CGPoint(x: button.frame.midX, y: button.frame.midY), to: view.superview)
        #expect(view.hitTest(point) === button)
    }

    @Test("VoiceOver finds a button before the code and can press it, also if the block is not on screen")
    func voiceOverFindsTheButton() throws {
        show(Self.source + String(repeating: "\n\nText", count: 100) + "\n\n```\nlast\n```")
        let children = try #require(view.accessibilityChildren())
        let buttons = children.compactMap { $0 as? CopyAccessibilityElement }
        #expect(buttons.count == 2 && children[1] as? CopyAccessibilityElement === buttons[0])
        #expect(buttons[0].accessibilityLabel() == "Copy Code" && buttons[0].accessibilityRole() == .button)
        let frame = buttons[0].accessibilityFrame()
        #expect(frame.size == view.copyButtons.values.first?.frame.size)
        #expect(view.accessibilityHitTest(CGPoint(x: frame.midX, y: frame.midY)) as? CopyAccessibilityElement === buttons[0])
        #expect(buttons[1].accessibilityPerformPress() && copiedText == "last")
        view.codeBlockStyle = .plain
        layOut()
        #expect(view.accessibilityChildren()?.contains { $0 is CopyAccessibilityElement } == false)
    }
    #endif
}
#endif
