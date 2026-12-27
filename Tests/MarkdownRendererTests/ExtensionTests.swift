import Foundation
import Testing
@testable import MarkdownRenderer

struct ExtensionTests {
    private struct FailingLoader: MarkdownImageLoader {
        func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
            guard url.scheme == "https" else { throw .unsupportedURL }
            do {
                throw URLError(.notConnectedToInternet)
            } catch {
                throw .loadingFailed(error)
            }
        }
    }

    @Test("Errors of an image loader keep their type behind an existential")
    func typedImageErrors() async throws {
        let loader: any MarkdownImageLoader = FailingLoader()
        let file = try #require(URL(string: "file:///image.png"))
        do {
            _ = try await loader.image(for: file)
            Issue.record("Expected an error")
        } catch {
            // Compiles only because the type of the error is known.
            guard case .unsupportedURL = error else {
                Issue.record("Unexpected error: \(error)")
                return
            }
        }
    }
}
