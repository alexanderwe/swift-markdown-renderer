import CoreGraphics
import Foundation
import Testing
import UniformTypeIdentifiers
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
struct ImageAnimationTests {
    /// Works like the example in the documentation.
    private struct DirectoryLoader: MarkdownImageLoader {
        // MARK: - Public Properties
        let directory: URL

        // MARK: - Private Properties
        private let loader = {
            var loader = MarkdownRemoteImageLoader()
            loader.allowedSchemes = ["file"]
            return loader
        }()

        // MARK: - Methods
        func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
            guard url.scheme == "app" else { throw .unsupportedURL }
            return try await loader.image(for: directory.appending(component: url.lastPathComponent))
        }
    }

    // MARK: - Private Properties
    /// Three frames with a delay of 40, 0 and 500 milliseconds that are shown twice. The system cannot write such files.
    private static let webP = """
    UklGRq4AAABXRUJQVlA4WAoAAAASAAAAAAAAAAAAQU5JTQYAAAAAAAAAAgBBTk1GJgAAAAAAAAAAAAAAAAAAACgAAABWUDhMDQAAAC8AAAAQBx\
    AREYiI/gcAQU5NRiYAAAAAAAAAAAAAAAAAAAAAAAAAVlA4TA0AAAAvAAAAEAcQERGIiP4HAEFOTUYmAAAAAAAAAAAAAAAAAAAA9AEAAFZQOEwN\
    AAAALwAAABAHEBERiIj+BwA=
    """

    /// Two frames without an end.
    private static let avif = """
    AAAALGZ0eXBhdmlzAAAAAGF2aXNhdmlmbXNmMWlzbzhtaWYxbWlhZk1BMUIAAAD5bWV0YQAAAAAAAAAvaGRscgAAAAAAAAAAcGljdAAAAAAAAA\
    AAAAAAAFBpY3R1cmVIYW5kbGVyAAAAAA5waXRtAAAAAAABAAAAHmlsb2MAAAAARAAAAQABAAAAAQAAA/YAAAAkAAAAKGlpbmYAAAAAAAEAAAAa\
    aW5mZQIAAAAAAQAAYXYwMUNvbG9yAAAAAGppcHJwAAAAS2lwY28AAAAUaXNwZQAAAAAAAAAQAAAAEAAAABBwaXhpAAAAAAMICAgAAAAMYXYxQ4\
    EADAAAAAATY29scm5jbHgAAgACAAIAAAAAF2lwbWEAAAAAAAAAAQABBAECgwQAAALJbW9vdgAAAGxtdmhkAAAAAAAAAAAAAAAAAAAD6AAAAMgA\
    AQAAAQAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAl\
    V0cmFrAAAAaHRraGQBAAADAAAAAAAAAAAAAAAAAAAAAAAAAAEAAAAAf/////////8AAAAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAB\
    AAAAAAAAAAAAAAAAAABAAAAAABAAAAAQAAAAAAAkZWR0cwAAABxlbHN0AAAAAQAAAAEAAADIAAAAAAABAAAAAAHBbWRpYQAAACBtZGhkAAAAAA\
    AAAAAAAAAAAAAoAAAACABVxAAAAAAAL2hkbHIAAAAAAAAAAHBpY3QAAAAAAAAAAAAAAABQaWN0dXJlSGFuZGxlcgAAAAFqbWluZgAAABR2bWhk\
    AAAAAQAAAAAAAAAAAAAAJGRpbmYAAAAcZHJlZgAAAAAAAAABAAAADHVybCAAAAABAAABKnN0YmwAAACcc3RzZAAAAAAAAAABAAAAjGF2MDEAAA\
    AAAAAAAQAAAAAAAAAAAAAAAAAAAAAAEAAQAEgAAABIAAAAAAAAAAEXTGF2YzYzLjI0LjEwMCBsaWJzdnRhdjEAAAAAAAAAAAAY//8AAAAMYXYx\
    Q4EADAAAAAAKZmllbAEAAAAAEHBhc3AAAAABAAAAAQAAABBjY3N0AAAAAHwAAAAAAAAYc3R0cwAAAAAAAAABAAAAAgAABAAAAAAUc3RzcwAAAA\
    AAAAABAAAAAQAAAA5zZHRwAAAAACAYAAAAHHN0c2MAAAAAAAAAAQAAAAEAAAACAAAAAQAAABxzdHN6AAAAAAAAAAAAAAACAAAAJAAAABIAAAAU\
    c3RjbwAAAAAAAAABAAAD9gAAAD5tZGF0CgoCAAAFTP/Gr5AEMhYQAJaAEECCAAAQAFwKoLw/gxrW8YRAMhAwAgAAAAA7GAAABAAgAHsY
    """

    // MARK: - Methods
    private func load(
        _ file: Data,
        loader: MarkdownRemoteImageLoader = MarkdownRemoteImageLoader(),
    ) async throws -> MarkdownLoadedImage {
        try await loader.image(for: #require(URL(string: "data:application/octet-stream;base64,\(file.base64EncodedString())")))
    }

    // MARK: Files
    @Test("Files with several frames move", arguments: [UTType.gif, .png])
    func filesWithSeveralFramesMove(type: UTType) async throws {
        let image = try await load(TestFile.animation(type: type, delays: [0.04, 0.2, 0.5]))
        let animation = try #require(image.animation)
        #expect(zip(animation.durations, [0.04, 0.2, 0.5]).allSatisfy { abs($0 - $1) < 0.001 })
        #expect(animation.durations.count == 3 && animation.loopCount == nil)
        #expect(image.size == CGSize(width: 40, height: 20))
        #expect(image.cgImage.color(x: 5, y: 3)[0] > 200)
    }

    #if !os(watchOS)
    /// There, the system cannot read any WebP files.
    @Test("WebP files move")
    func webPFilesMove() async throws {
        let file = try #require(Data(base64Encoded: Self.webP))
        let animation = try #require(try await load(file).animation)
        #expect(animation.durations == [0.04, 0.1, 0.5] && animation.loopCount == 2)
    }
    #endif

    @Test("AVIF files move")
    func avifFilesMove() async throws {
        let file = try #require(Data(base64Encoded: Self.avif))
        let animation = try #require(try await load(file).animation)
        #expect(animation.durations.count == 2 && animation.loopCount == nil)
    }

    @Test("Images with one frame and files with several pages do not move")
    func otherFilesDoNotMove() async throws {
        #expect(try await load(TestFile.image(width: 40, height: 20, type: .gif)).animation == nil)
        #expect(try await load(TestFile.image(width: 40, height: 20, type: .tiff, frameCount: 3)).animation == nil)
    }

    @Test("Frames without a delay are visible for as long as in browsers")
    func framesWithoutADelay() async throws {
        let animation = try #require(try await load(TestFile.animation(delays: [0, 0.01, 0.02])).animation)
        #expect(animation.durations == [0.1, 0.1, 0.02])
    }

    @Test("An app can turn animations off, and very large images never move")
    func animationsCanBeTurnedOff() async throws {
        let file = TestFile.animation()
        var loader = MarkdownRemoteImageLoader()
        loader.loadsAnimations = false
        #expect(try await load(file, loader: loader).animation == nil)
        loader.loadsAnimations = true
        loader.maximumPixelLength = 40
        #expect(try await load(file, loader: loader).animation != nil)
        loader.maximumPixelLength = 20
        let image = try await load(file, loader: loader)
        #expect(image.animation == nil && image.size == CGSize(width: 40, height: 20))
    }

    @Test("The loader of an app can pass on files it has found")
    func filesOfAnotherLoaderMove() async throws {
        let directory = URL.temporaryDirectory.appending(component: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try TestFile.animation().write(to: directory.appending(component: "ball.gif"))
        let image = try await DirectoryLoader(directory: directory).image(for: #require(URL(string: "app:ball.gif")))
        #expect(image.animation?.durations.count == 3)
    }

    // MARK: Frames
    @Test("Shows the frames as often as the file says")
    func repeatsTheFrames() async throws {
        let limited = try #require(try await load(TestFile.animation(loopCount: 2)).animation)
        let steps = sequence(first: 0) { limited.step(after: $0) }
        #expect(Array(steps.prefix(100)) == [0, 1, 2, 3, 4, 5])
        let endless = try #require(try await load(TestFile.animation(loopCount: 0)).animation)
        #expect(Array(sequence(first: 0) { endless.step(after: $0) }.prefix(7)) == [0, 1, 2, 0, 1, 2, 0])
    }

    @Test("A frame has the size it needs on screen")
    func framesAreScaled() async throws {
        let animation = try #require(try await load(TestFile.animation()).animation)
        let original = try #require(await ImageDecoder.shared.frame(at: 0, of: animation))
        #expect(original.width == 40 && original.height == 20)
        let scaled = try #require(await ImageDecoder.shared.frame(at: 3, of: animation, size: CGSize(width: 100, height: 50)))
        #expect(scaled.width == 100 && scaled.height == 50)
        // The fourth step is the first frame again, and it is not upside down.
        #expect(scaled.color(x: 50, y: 5)[0] > 200 && scaled.color(x: 50, y: 45)[2] > 200)
        let second = try #require(await ImageDecoder.shared.frame(at: 1, of: animation))
        #expect(second.color(x: 5, y: 3)[1] > 200)
    }
}
