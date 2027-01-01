import CoreGraphics
import Foundation
import ImageIO
import Synchronization
import Testing
import UniformTypeIdentifiers
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
struct RemoteImageLoaderTests {
    // MARK: - Private Properties
    private var loader = MarkdownRemoteImageLoader(session: StubServer.session)

    private static let file = TestFile.image(width: 40, height: 20)

    /// Formats that are common on websites.
    private static let formats: [UTType] = {
        let formats: [UTType] = [.png, .jpeg, .gif, .tiff, .bmp]
        #if os(watchOS)
        // The system cannot write HEIC files, so there is none to test with.
        return formats
        #else
        return formats + [.heic]
        #endif
    }()

    // MARK: - Methods
    /// Returns the kind of error for a URL, or `nil` if there is an image.
    private func failure(_ url: URL) async -> String? {
        do throws(MarkdownImageError) {
            _ = try await loader.image(for: url)
            return nil
        } catch {
            return switch error {
            case .unsupportedURL: "unsupportedURL"
            case let .loadingFailed(error as URLError): "loadingFailed \(error.code.rawValue)"
            case .loadingFailed: "loadingFailed"
            case .invalidData: "invalidData"
            case .cancelled: "cancelled"
            }
        }
    }

    private func failure(_ code: URLError.Code) -> String {
        "loadingFailed \(code.rawValue)"
    }

    // MARK: Images
    @Test("An image has one point per pixel, unless the name says something else", arguments: [
        ("photo.png", CGFloat(1)), ("photo@2x.png", 2), ("photo@3x.png", 3), ("photo%402x.png", 2), ("2x.png", 1), ("", 1),
    ])
    func theNameDeterminesTheScale(name: String, scale: CGFloat) async throws {
        let image = try await loader.image(for: StubServer.url(StubAnswer(data: Self.file), name: name))
        #expect(image.cgImage.width == 40 && image.cgImage.height == 20)
        #expect(image.size == CGSize(width: 40 / scale, height: 20 / scale))
    }

    @Test("Formats that are common on websites are supported", arguments: formats)
    func commonFormatsAreSupported(type: UTType) async throws {
        let file = TestFile.image(width: 40, height: 20, type: type)
        let image = try await loader.image(for: StubServer.url(StubAnswer(data: file)))
        #expect(image.size == CGSize(width: 40, height: 20))
    }

    @Test("A large image is scaled down in memory, but keeps its size in points")
    func largeImagesAreScaledDown() async throws {
        let file = TestFile.image(width: 6000, height: 3000, type: .jpeg)
        let image = try await loader.image(for: StubServer.url(StubAnswer(data: file), name: "photo@2x.jpg"))
        #if os(watchOS)
        #expect(image.cgImage.width == 1024 && image.cgImage.height == 512)
        #else
        #expect(image.cgImage.width == 2048 && image.cgImage.height == 1024)
        #endif
        #expect(image.size == CGSize(width: 3000, height: 1500))
    }

    @Test("A photo is turned the way the camera was held")
    func theOrientationIsRespected() async throws {
        let file = TestFile.image(width: 40, height: 20, type: .jpeg, orientation: .right)
        let image = try await loader.image(for: StubServer.url(StubAnswer(data: file)))
        #expect(image.size == CGSize(width: 20, height: 40))
        // The red half was at the top and is on the right after turning the image clockwise.
        let (left, right) = (image.cgImage.color(x: 3, y: 20), image.cgImage.color(x: 16, y: 20))
        #expect(right[0] > 200 && right[2] < 60)
        #expect(left[2] > 200 && left[0] < 60)
    }

    @Test("An animated image shows its first frame")
    func animatedImagesShowTheirFirstFrame() async throws {
        let file = TestFile.image(width: 40, height: 20, type: .gif, frameCount: 3)
        let image = try await loader.image(for: StubServer.url(StubAnswer(data: file)))
        #expect(image.cgImage.color(x: 5, y: 3)[0] > 200)
    }

    // MARK: Addresses
    @Test("Only secure connections are used, unless the app allows others")
    func onlySecureConnectionsAreUsed() async throws {
        let url = StubServer.url(StubAnswer(data: Self.file), scheme: "http")
        #expect(await failure(url) == "unsupportedURL")
        #expect(StubServer.requestCount(for: url) == 0)

        var loader = loader
        loader.allowedSchemes.insert("http")
        #expect(try await loader.image(for: url).cgImage.width == 40)
    }

    @Test("Files and unknown addresses are refused", arguments: [
        "file:///System/Library/CoreServices/DefaultDesktop.heic", "ftp://example.com/a.png", "images/a.png",
        "javascript:alert(1)",
    ])
    func otherAddressesAreRefused(address: String) async throws {
        #expect(try await failure(#require(URL(string: address))) == "unsupportedURL")
    }

    @Test("Files are shown if the app allows it")
    func filesAreShownIfTheAppAllowsIt() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString)@2x.png")
        try Self.file.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(await failure(url) == "unsupportedURL")

        var loader = MarkdownRemoteImageLoader()
        loader.allowedSchemes.insert("file")
        #expect(try await loader.image(for: url).size == CGSize(width: 20, height: 10))
    }

    @Test("An address can contain the image itself")
    func addressesCanContainAnImage() async throws {
        let url = try #require(URL(string: "data:image/png;base64,\(Self.file.base64EncodedString())"))
        #expect(try await MarkdownRemoteImageLoader().image(for: url).size == CGSize(width: 40, height: 20))
        let text = try #require(URL(string: "data:text/plain,Hello"))
        await #expect(throws: MarkdownImageError.self) { try await MarkdownRemoteImageLoader().image(for: text) }
    }

    @Test("The shorthand for embedded images shows them, and never asks a server")
    func theShorthandForEmbeddedImagesNeverAsksAServer() async throws {
        var tests = self
        tests.loader = .embedded
        let image = try #require(URL(string: "data:image/png;base64,\(Self.file.base64EncodedString())"))
        #expect(try await tests.loader.image(for: image).size == CGSize(width: 40, height: 20))
        for address in ["https://example.com/a.png", "http://example.com/a.png", "file:///a.png"] {
            #expect(try await tests.failure(#require(URL(string: address))) == "unsupportedURL")
        }
        #expect(MarkdownRemoteImageLoader.remote == MarkdownRemoteImageLoader())
    }

    @Test("Redirects are followed, but not to other kinds of addresses")
    func redirectsKeepTheirScheme() async {
        let target = StubServer.url(StubAnswer(data: Self.file))
        #expect(await failure(StubServer.url(StubAnswer(redirect: target))) == nil)

        let insecure = StubServer.url(StubAnswer(data: Self.file), scheme: "http")
        #expect(await failure(StubServer.url(StubAnswer(redirect: insecure))) == "unsupportedURL")
        #expect(StubServer.requestCount(for: insecure) == 0)
    }

    @Test("A server cannot redirect to a file, even if the app allows files")
    func serversCannotRedirectToFiles() async {
        var tests = self
        tests.loader.allowedSchemes.insert("file")
        let url = StubServer.url(StubAnswer(redirect: URL(filePath: "/System/Library/CoreServices/DefaultDesktop.heic")))
        #expect(await tests.failure(url) == "unsupportedURL")
    }

    // MARK: Hostile and broken answers
    @Test("An image with too many pixels is refused, however small the file is", arguments: [
        (100_000, 100_000), (2_147_483_647, 2_147_483_647), (50_000_001, 1), (0, 10),
    ] as [(UInt32, UInt32)])
    func hugeImagesAreRefused(width: UInt32, height: UInt32) async {
        let file = TestFile.png(claimingWidth: width, height: height)
        #expect(file.count < 1000)
        #expect(await failure(StubServer.url(StubAnswer(data: file))) == "invalidData")
    }

    @Test("The limit for pixels can be changed")
    func theLimitForPixelsCanBeChanged() async {
        let url = StubServer.url(StubAnswer(data: Self.file))
        #expect(await failure(url) == nil)
        var tests = self
        tests.loader.maximumPixelCount = 40 * 20 - 1
        #expect(await tests.failure(url) == "invalidData")
    }

    @Test("The download stops at the maximum size, also without an announcement")
    func endlessAnswersAreStopped() async throws {
        var tests = self
        tests.loader.maximumByteCount = 1_000_000
        let endless = StubServer.url(StubAnswer(data: Data(count: 100_000), repetitions: 50))
        #expect(await tests.failure(endless) == failure(.dataLengthExceedsMaximum))
        while !StubServer.isStopped(endless) { try await Task.sleep(for: .milliseconds(5)) }

        // The session itself waits for the first bytes before it passes on the headers of an image.
        let announced = StubServer.url(StubAnswer(headers: ["Content-Length": "2000000"], data: Data(count: 10)))
        #expect(await tests.failure(announced) == failure(.dataLengthExceedsMaximum))
    }

    @Test("Websites, vector graphics and documents are refused before they are downloaded", arguments: [
        "text/html; charset=utf-8", "image/svg+xml", "application/pdf", "video/mp4", "application/json",
    ])
    func otherTypesAreRefused(type: String) async {
        #expect(await failure(StubServer.url(StubAnswer(headers: ["Content-Type": type], isStuck: true))) == "invalidData")
    }

    @Test("The data counts if the type is general or wrong", arguments: [
        "application/octet-stream", "binary/octet-stream", "image/jpg", "image/gif", "nonsense",
    ])
    func generalTypesAreAccepted(type: String) async {
        #expect(await failure(StubServer.url(StubAnswer(headers: ["Content-Type": type], data: Self.file))) == nil)
    }

    @Test("A JPEG file that refines its image again and again is refused", arguments: [(45, true), (55, false)])
    func excessiveScansAreRefused(count: Int, isAccepted: Bool) async throws {
        let file = TestFile.image(width: 40, height: 20, type: .jpeg)
        // The last scan of the file, repeated before its end.
        let start = try #require(file.range(of: Data([0xFF, 0xDA]), options: .backwards)).lowerBound
        let scan = file[start ..< file.count - 2]
        let crafted = file.dropLast(2) + (1 ..< count).flatMap { _ in scan } + file.suffix(2)
        #expect(JPEGScans.areExcessive(in: crafted) == !isAccepted)
        if !isAccepted { #expect(await failure(StubServer.url(StubAnswer(data: crafted))) == "invalidData") }
        // Phones append a video to the image, which can contain any bytes.
        let video = Data((0 ..< 500).flatMap { _ in [0xFF, 0xDA] as [UInt8] })
        #expect(!JPEGScans.areExcessive(in: file + video))
    }

    @Test("Data that is not an image is refused, whatever the server says", arguments: [
        Data(), Data("Hello".utf8), Data(count: 5000), Data("%PDF-1.7\n1 0 obj\n<<>>\nendobj\n".utf8),
        Data(#"<svg xmlns="http://www.w3.org/2000/svg" width="9" height="9"/>"#.utf8), file.prefix(20), file.dropFirst(4),
    ])
    func brokenDataIsRefused(data: Data) async {
        #expect(await failure(StubServer.url(StubAnswer(headers: ["Content-Type": "image/png"], data: data))) == "invalidData")
    }

    @Test("Errors of the server and the connection are reported")
    func errorsAreReported() async {
        #expect(await failure(StubServer.url(StubAnswer(status: 404, data: Self.file))) == failure(.badServerResponse))
        #if !os(watchOS)
        // After an error, watchOS sends the request again without the stub, so another error of the real network would arrive.
        #expect(await failure(StubServer.url(StubAnswer(error: URLError(.timedOut)))) == failure(.timedOut))
        #endif
    }

    // MARK: Sessions of an app
    @Test("An app can download the files with its own type")
    func appsCanDownloadTheFiles() async throws {
        let client = StubClient { request throws(MarkdownImageError) in
            guard request.url.path() == "/photo@2x.gif" else { throw .loadingFailed(URLError(.badServerResponse)) }
            return TestFile.animation()
        }
        var tests = self
        tests.loader = MarkdownRemoteImageLoader(session: client)
        let url = try #require(URL(string: "https://example.com/photo@2x.gif"))
        #expect(try await tests.loader.image(for: url).size == CGSize(width: 20, height: 10))
        let missing = try #require(URL(string: "https://example.com/missing.gif"))
        #expect(await tests.failure(missing) == failure(.badServerResponse))
        #expect(await client.requests.map(\.url) == [url, missing])
    }

    @Test("The limits also apply to the session of an app")
    func theLimitsApplyToOtherSessions() async throws {
        let client = StubClient { _ in Data(count: 101) }
        var tests = self
        tests.loader = MarkdownRemoteImageLoader(session: client)
        let url = try #require(URL(string: "https://example.com/a.png"))
        #expect(await tests.failure(url) == "invalidData")
        tests.loader.maximumByteCount = 100
        #expect(await tests.failure(url) == failure(.dataLengthExceedsMaximum))
        #expect(await client.requests.map(\.maximumByteCount) == [20_000_000, 100])
        #expect(try await tests.failure(#require(URL(string: "http://example.com/a.png"))) == "unsupportedURL")
        #expect(await client.requests.count == 2)
    }

    @Test("The session of an app only gets addresses of servers")
    func otherSessionsAreOnlyAskedForServers() async throws {
        let client = StubClient { _ in Data() }
        let loader = MarkdownRemoteImageLoader(session: client)
        let url = try #require(URL(string: "data:image/png;base64,\(Self.file.base64EncodedString())"))
        #expect(try await loader.image(for: url).cgImage.width == 40)
        #expect(await client.requests.isEmpty)
    }

    @Test("The session of an app can ask whether a redirect is allowed", arguments: [
        ("https://example.com/b.png", true), ("HTTPS://example.com/b.png", true), ("http://example.com/b.png", false),
        ("file:///b.png", false), ("data:image/png;base64,", false), ("b.png", false),
    ])
    func otherSessionsCanCheckRedirects(address: String, isAllowed: Bool) async throws {
        let client = StubClient { _ in Self.file }
        var loader = MarkdownRemoteImageLoader(session: client)
        loader.allowedSchemes.insert("file")
        _ = try await loader.image(for: #require(URL(string: "https://example.com/a.png")))
        let request = try #require(await client.requests.first)
        #expect(try request.allowsRedirect(to: #require(URL(string: address))) == isAllowed)
    }

    @Test("An image that is cancelled can be loaded later, whatever the session of an app says")
    func otherSessionsCanBeCancelled() async throws {
        let client = StubClient { _ throws(MarkdownImageError) in
            do {
                try await Task.sleep(for: .seconds(100))
                return Data()
            } catch {
                throw .loadingFailed(error)
            }
        }
        var tests = self
        tests.loader = MarkdownRemoteImageLoader(session: client)
        let url = try #require(URL(string: "https://example.com/a.png"))
        let task = Task { [tests] in await tests.failure(url) }
        while await client.requests.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
        task.cancel()
        #expect(await task.value == "cancelled")
    }

    // MARK: Tasks
    @Test("Cancelling the task stops the download")
    func cancellingStopsTheDownload() async throws {
        let url = StubServer.url(StubAnswer(isStuck: true))
        let task = Task { await failure(url) }
        while StubServer.requestCount(for: url) == 0 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(!StubServer.isStopped(url))
        task.cancel()
        #expect(await task.value == "cancelled")
        while !StubServer.isStopped(url) { try await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("A text with many images only loads a few of them at the same time")
    func onlyAFewImagesAreLoadedAtTheSameTime() async throws {
        let counts = Mutex((running: 0, maximum: 0))
        let client = StubClient { _ throws(MarkdownImageError) in
            counts.withLock { $0 = ($0.running + 1, max($0.maximum, $0.running + 1)) }
            try? await Task.sleep(for: .milliseconds(2))
            counts.withLock { $0.running -= 1 }
            return Self.file
        }
        let loader = MarkdownRemoteImageLoader(session: client)
        let widths = try await withThrowingTaskGroup(of: Int.self) { group in
            for index in 0 ..< 50 {
                let url = try #require(URL(string: "https://example.com/\(index).png"))
                group.addTask { try await loader.image(for: url).cgImage.width }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        #expect(widths == Array(repeating: 40, count: 50))
        #expect(counts.withLock(\.maximum) <= 8)
    }

    @Test("Images that wait can be cancelled, and the latest one comes first")
    func waitingImagesCanBeCancelled() async throws {
        let limit = ImageLoadingLimit(maximumCount: 1)
        let order = Mutex<[Int]>([])
        #expect(await limit.begin())
        var tasks: [Task<Bool, Never>] = []
        for index in 0 ..< 4 {
            tasks.append(Task {
                guard await limit.begin() else { return false }
                order.withLock { $0.append(index) }
                limit.end()
                return true
            })
            while limit.waitingCount <= index { try await Task.sleep(for: .milliseconds(1)) }
        }
        tasks[2].cancel()
        #expect(await !tasks[2].value)
        limit.end()
        for (index, task) in tasks.enumerated() { #expect(await task.value == (index != 2)) }
        #expect(order.withLock(\.self) == [3, 1, 0])
        #expect(await limit.begin())
    }

    @Test("Loaders with equal settings share their images")
    func loadersWithEqualSettingsAreEqual() {
        #expect(MarkdownRemoteImageLoader() == MarkdownRemoteImageLoader())
        #expect(loader != MarkdownRemoteImageLoader())
        var other = loader
        other.maximumPixelLength = 100
        #expect(other != loader)

        let client = StubClient { _ in Data() }
        #expect(MarkdownRemoteImageLoader(session: client) == MarkdownRemoteImageLoader(session: client))
        #expect(MarkdownRemoteImageLoader(session: client) != MarkdownRemoteImageLoader(session: StubClient { _ in Data() }))
        #expect(MarkdownRemoteImageLoader(session: client) != loader)
        #expect(MarkdownRemoteImageLoader(session: StubServer.session) == loader)
    }
}
