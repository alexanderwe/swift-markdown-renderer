#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Tests the images of the view for watchOS.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct StackedImageTests {
    private func host(_ source: String, loader: (any MarkdownImageLoader)?) -> HostedView<some View> {
        HostedView(StackedDocument(document: MarkdownDocument(parsing: source)).markdownImageLoader(loader))
    }

    private func height(_ host: HostedView<some View>, width: CGFloat = 200) -> CGFloat {
        host.size(fitting: CGSize(width: width, height: 1000)).height
    }

    @Test("An image has a placeholder until it was loaded, and is there at once the next time")
    func anImageHasAPlaceholderUntilItWasLoaded() async {
        let loader = StubImageLoader(size: CGSize(width: 400, height: 100))
        let source = "![A cat](\(UUID()).png)"
        let first = host(source, loader: loader)
        // The space from the theme is 240 × 160 and scaled down to the width.
        #expect(abs(height(first) - 160 * 200 / 240) < 1)
        await first.wait { height(first) == 50 }
        #expect(height(first) == 50)
        #expect(height(host(source, loader: loader)) == 50)
        #expect(loader.requests.count == 1)
    }

    @Test("The description takes the place of an image that fails or is turned off")
    func theDescriptionTakesThePlaceOfAnImage() async {
        let failing = StubImageLoader(result: .failure(.invalidData))
        let host = host("![A cat](\(UUID()).png)", loader: failing)
        await host.wait { height(host) < 40 }
        #expect(height(host) < 40)
        #expect(height(self.host("![A cat](cat.png)", loader: nil)) == height(host))
        // An app that has not chosen a loader sees the same.
        let untouched = HostedView(StackedDocument(document: MarkdownDocument(parsing: "![A cat](cat.png)")))
        #expect(height(untouched) == height(host))
        // Only images that stand alone are loaded.
        let loader = StubImageLoader()
        let text = self.host("Look ![A cat](cat.png)", loader: loader)
        #expect(height(text) < 40)
        #expect(loader.requests.isEmpty)
    }

    @Test("The images that were not used for the longest time are released first")
    func theCacheIsLimited() async throws {
        let cache = StackedImageCache()
        let loader = StubImageLoader(size: CGSize(width: 500, height: 500))
        // Each of them needs 4 MB.
        let image = try await loader.image(for: URL(filePath: "/a.png"))
        let keys = (0 ..< 4).map { StackedImageCache.Key(loader: loader, source: "\($0)") }
        keys.forEach { cache.insert(image, for: $0) }
        #expect(keys.map { cache.image(for: $0) != nil } == [false, false, true, true])
    }
}
#endif
