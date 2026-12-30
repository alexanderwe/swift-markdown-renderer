#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
import UIKit
@testable import MarkdownRenderer

/// Views of the app in a UIKit text view.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct UIKitCustomBlockTests {
    @Observable
    final class Model {
        var height: CGFloat = 100
    }

    private struct ResizableDiagram: View {
        // MARK: - Public Properties
        let model: Model
        let isFirst: Bool

        // MARK: - Subviews
        var body: some View {
            Color.red.frame(width: 100, height: isFirst ? model.height : 100)
        }
    }

    // MARK: - Private Properties
    /// Text and diagrams of 100 points in turn.
    private static let diagrams = (0 ..< 100).map { "Text \($0)\n\n```a\ndiagram \($0)\n```" }.joined(separator: "\n\n")

    // MARK: - Methods
    private func host(_ source: String) -> HostedTextView {
        let host = HostedTextView(source)
        host.textView.font = .systemFont(ofSize: 17)
        host.textView.setBlockView(for: .codeBlock(language: "a")) { _ in Color.red.frame(width: 100, height: 100) }
        host.window.layoutIfNeeded()
        return host
    }

    /// The controllers of the views in the text.
    private func children(of controller: UIViewController?) -> [UIViewController] {
        controller?.children ?? []
    }

    @Test("Shows views only near the visible area")
    func showsViewsOnlyNearTheVisibleArea() async {
        let host = host(Self.diagrams)
        await host.wait { host.textView.controller.layout.isComplete }
        #expect(!host.textView.customBlockViews.isEmpty && host.textView.customBlockViews.count < 15)
        for step in 1 ... 40 {
            host.scroll(to: CGFloat(step) * 90)
            #expect(host.textView.customBlockViews.count < 15)
            #expect(children(of: host.window.rootViewController).count == host.textView.customBlockViews.count)
            let visible = host.textView.convert(host.scrollView.bounds, from: host.scrollView)
            for unit in host.textView.controller.layout.units
                where unit.key.identity.customBlock != nil && unit.frame.intersects(visible)
            {
                #expect(host.textView.customBlockViews.contains { $0.frame == unit.frame })
                #expect(unit.frame.height == 100)
            }
        }
    }

    @Test("Text on screen stays where it is when a view above changes its size")
    func textStaysWhenAViewAboveChanges() async throws {
        let model = Model()
        let host = HostedTextView(Self.diagrams)
        host.textView.font = .systemFont(ofSize: 17)
        host.textView.setBlockView(for: .codeBlock(language: "a")) { block in
            ResizableDiagram(model: model, isFirst: block.content.code == "diagram 0")
        }
        await host.wait { host.textView.controller.layout.isComplete }
        host.scroll(to: 140)
        let unit = try #require(host.textView.controller.layout.units.first { $0.frame.minY > 140 })
        func position() -> CGFloat {
            let frame = host.textView.controller.layout.units.first { $0.id == unit.id }?.frame ?? .zero
            return host.textView.convert(frame, to: host.window).minY
        }
        let before = position()
        let height = host.textView.frame.height
        model.height = 180
        await host.wait { host.textView.frame.height == height + 80 }
        #expect(host.textView.frame.height == height + 80)
        #expect(position() == before && host.scrollView.contentOffset.y == 220)
    }

    // MARK: View controllers
    @Test("The view belongs to the view controller around the text, also after it has moved to another one")
    func theViewBelongsToTheRightController() throws {
        let host = host("Text\n\n```a\n1\n```")
        let root = try #require(host.window.rootViewController)
        #expect(children(of: root).count == 1 && children(of: root).first?.view == host.textView.customBlockViews.first)

        // To another controller in the same window without leaving it.
        let child = UIViewController()
        root.addChild(child)
        root.view.addSubview(child.view)
        child.didMove(toParent: root)
        child.view.addSubview(host.scrollView)
        host.textView.setNeedsLayout()
        host.window.layoutIfNeeded()
        #expect(children(of: child).count == 1 && children(of: root) == [child])

        // To another window.
        let window = UIWindow.withoutScene()
        window.frame = host.window.frame
        window.rootViewController = UIViewController()
        window.isHidden = false
        window.rootViewController?.view.addSubview(host.scrollView)
        window.layoutIfNeeded()
        #expect(children(of: child).isEmpty && children(of: window.rootViewController).count == 1)

        host.scrollView.removeFromSuperview()
        #expect(children(of: window.rootViewController).isEmpty && host.textView.customBlockViews.isEmpty)
    }

    // MARK: Accessibility
    @Test("The view is read at its place between the text")
    func theViewIsReadAtItsPlace() {
        let code = (0 ..< 500).map { "line \($0)" }.joined(separator: "\n")
        let host = host("Before\n\n- ```a\n  one\n  ```\n\nBetween\n\n```a\n\(code)\n```\n\nAfter")
        let view = host.textView
        #expect(view.accessibilityElementCount() == 5)
        let elements = (0 ..< 5).map { view.accessibilityElement(at: $0) }
        let blocks = elements.compactMap { $0 as? CustomBlockElement }
        #expect(blocks
            .count == 2 && elements[1] as? CustomBlockElement === blocks[0] && elements[3] as? CustomBlockElement === blocks[1])
        #expect(blocks.map(\.accessibilityLabel) == ["•", nil])
        #expect(blocks.map { $0.accessibilityElements?.first as? UIView } == view.customBlockViews)
        #expect(blocks.allSatisfy { $0.accessibilityFrame.height == 100 })
        #expect(blocks.map { view.index(ofAccessibilityElement: $0) } == [1, 3])
        #expect(view.accessibilityElement(at: 1) as? CustomBlockElement === blocks[0])
    }

    @Test("A view that is far away is created when VoiceOver asks for it")
    func aViewFarAwayCanBeReached() async throws {
        let host = host(Self.diagrams)
        await host.wait { host.textView.controller.layout.isComplete }
        let count = host.textView.accessibilityElementCount()
        let last = try #require(host.textView.accessibilityElement(at: count - 1) as? CustomBlockElement)
        let content = try #require(last.accessibilityElements?.first as? UIView)
        #expect(content.superview === host.textView && content.frame.minY > 5000)
    }

    #if os(tvOS)

    // MARK: Focus
    @Test("The remote reaches a view as a whole if nothing in it can get the focus")
    func theRemoteReachesTheView() {
        let host = HostedTextView("One\n\n```a\n1\n```\n\n```b\n1\n```")
        host.textView.setBlockView(for: .codeBlock(language: "a")) { _ in Color.red.frame(height: 100) }
        host.textView.setBlockView(for: .codeBlock(language: "b")) { _ in Button("Press") {} }
        host.window.layoutIfNeeded()
        let items = host.textView.focusItems(in: host.textView.bounds)
        #expect(items.compactMap { $0 as? UIKitFocusItem }.count == 2)
        #expect(items.count > 2)
    }
    #else

    // MARK: Selection
    @Test("A selection contains the whole view or nothing of it")
    func aSelectionContainsTheWholeView() throws {
        let host = host("Before\n\n```a\none\ntwo\n```\n\nAfter")
        host.textView.prepareForTouches()
        let selectionView = try #require(host.textView.selectionView)
        let frame = try #require(host.textView.customBlockViews.first?.frame)
        func select(to y: CGFloat) -> NSRange? {
            let end = selectionView.closestPosition(to: CGPoint(x: 30, y: y))
            selectionView.selectedTextRange = end.flatMap { selectionView.textRange(
                from: selectionView.beginningOfDocument,
                to: $0,
            ) }
            return host.textView.selectedRange
        }
        #expect(select(to: frame.minY + 10) == NSRange(location: 0, length: 7))
        #expect(select(to: frame.maxY - 10) == NSRange(location: 0, length: 14))
        #expect(host.textView.controller.customBlocks.isSelected(at: 0))
        host.textView.selectedRange = nil
        #expect(!host.textView.controller.customBlocks.isSelected(at: 0))
        // Otherwise the view would not get its touches.
        let views = host.textView.subviews
        let index = try #require(views.firstIndex(of: selectionView))
        #expect(host.textView.customBlockViews.allSatisfy { views.firstIndex(of: $0).map { $0 > index } == true })
    }
    #endif
}
#endif
