#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct SelectionBindingTests {
    /// The state of an app. It counts how often the view changes the selection.
    @Observable
    final class Model {
        // MARK: - Public Properties
        var source: String
        var selection: NSRange? {
            didSet { changeCount += 1 }
        }

        @ObservationIgnored var changeCount = 0

        // MARK: - Initializers
        init(source: String = "Hello world", selection: NSRange? = nil) {
            self.source = source
            self.selection = selection
            changeCount = 0
        }
    }

    private struct Content: View {
        // MARK: - State Properties
        @Bindable var model: Model

        // MARK: - Subviews
        var body: some View {
            MarkdownView(model.source, isComplete: false)
                .markdownSelection($model.selection)
        }
    }

    /// Selects text like a person would, which the view reports to its delegate.
    private func select(_ range: NSRange?, in view: MarkdownTextView) {
        view.selectedRange = range
        view.delegate?.markdownTextViewDidChangeSelection(view)
    }

    @Test("The binding selects text from the beginning")
    func theBindingSelectsTextFromTheBeginning() throws {
        let range = NSRange(location: 6, length: 5)
        let host = HostedView(Content(model: Model(selection: range)))
        #expect(try #require(host.textView).selectedRange == range)
    }

    @Test("Changes of the binding reach the view and are not reported back")
    func changesOfTheBindingReachTheView() async throws {
        let model = Model()
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        model.selection = NSRange(location: 0, length: 5)
        await host.wait { view.selectedRange != nil }
        #expect(view.selectedRange == NSRange(location: 0, length: 5))
        model.selection = nil
        await host.wait { view.selectedRange == nil }
        #expect(view.selectedRange == nil)
        #expect(model.changeCount == 2)
    }

    @Test("Selecting text changes the binding once")
    func selectingTextChangesTheBindingOnce() async throws {
        let model = Model()
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        for length in 1 ... 5 {
            select(NSRange(location: 0, length: length), in: view)
            host.layOut()
            #expect(model.selection == NSRange(location: 0, length: length) && model.changeCount == length)
            #expect(view.selectedRange == model.selection)
        }
        select(nil, in: view)
        try await Task.sleep(for: .milliseconds(50))
        host.layOut()
        #expect(model.selection == nil && model.changeCount == 6 && view.selectedRange == nil)
    }

    @Test("A range behind the end selects what exists, and more when it arrives")
    func aRangeBehindTheEndSelectsWhatExists() async throws {
        let range = NSRange(location: 6, length: 8)
        let model = Model(source: "Hello wo", selection: range)
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        #expect(view.selectedRange == NSRange(location: 6, length: 2))
        model.source = "Hello world, how are you?"
        await host.wait { view.selectedRange == range }
        #expect(view.selectedRange == range)
        // The app asked for this range, so the view does not change it.
        #expect(model.selection == range && model.changeCount == 0)
    }

    @Test("Text that disappears is not selected anymore")
    func textThatDisappearsIsNotSelectedAnymore() async throws {
        let model = Model(selection: NSRange(location: 6, length: 5))
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        model.source = "Hello"
        await host.wait { model.selection == nil }
        #expect(model.selection == nil && view.selectedRange == nil && model.changeCount == 1)
    }

    @Test("Text that is appended does not change the selection")
    func textThatIsAppendedDoesNotChangeTheSelection() async throws {
        let model = Model()
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        select(NSRange(location: 0, length: 5), in: view)
        model.source += " and more"
        await host.wait { view.document.text.count > 12 }
        #expect(view.selectedRange == NSRange(location: 0, length: 5) && model.changeCount == 1)
    }

    @Test("A constant binding decides about the selection")
    func aConstantBindingDecidesAboutTheSelection() throws {
        let range = NSRange(location: 0, length: 5)
        let host = HostedView(MarkdownView("Hello world").markdownSelection(.constant(range)))
        let view = try #require(host.textView)
        select(NSRange(location: 6, length: 5), in: view)
        host.content = MarkdownView("Hello world!").markdownSelection(.constant(range))
        #expect(host.textView?.selectedRange == range)
    }
}
#endif
