import CoreGraphics
import Foundation
import ImageIO
import MarkdownRenderer
import Synchronization
import UniformTypeIdentifiers

// The values are constants, so there is nothing to handle if one of them is missing.
// swiftlint:disable force_unwrapping

struct StubAnswer {
    var status = 200
    var headers: [String: String] = [:]
    var data = Data()
    /// How often the data is sent. If it is more than once, the answer never ends.
    ///
    /// The number has to be limited. The session keeps everything until it is read, so it would run out of memory if the reader
    /// had to wait. Real connections wait as well.
    var repetitions = 1
    /// Never sends anything after the headers.
    var isStuck = false
    var redirect: URL?
    var error: URLError?
}

/// Answers requests without a network. Every test uses addresses of its own, because all tests share the answers.
final class StubServer: URLProtocol {
    // MARK: - Public Properties
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubServer.self]
        return URLSession(configuration: configuration)
    }()

    // MARK: - Private Properties
    private static let answers = Mutex<[URL: StubAnswer]>([:])
    private static let requests = Mutex<[URL: Int]>([:])
    private static let stopped = Mutex<Set<URL>>([])

    private var answer = StubAnswer()
    private var sentCount = 0
    /// Changes on another thread than the one that sends the data.
    private let isStopped = Mutex(false)

    // MARK: - Methods
    /// Returns a new address with an answer.
    static func url(_ answer: StubAnswer, name: String = "image", scheme: String = "https") -> URL {
        let url = URL(string: "\(scheme)://\(UUID().uuidString.lowercased()).test/\(name)")!
        answers.withLock { $0[url] = answer }
        return url
    }

    static func requestCount(for url: URL) -> Int {
        requests.withLock { $0[url] ?? 0 }
    }

    static func isStopped(_ url: URL) -> Bool {
        stopped.withLock { $0.contains(url) }
    }

    override static func canInit(with _: URLRequest) -> Bool { true }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let client else { return }
        Self.requests.withLock { $0[url, default: 0] += 1 }
        guard let answer = Self.answers.withLock({ $0[url] }) else {
            return client.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
        }
        self.answer = answer
        if let error = answer.error {
            return client.urlProtocol(self, didFailWithError: error)
        }
        let status = answer.redirect == nil ? answer.status : 302
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: answer.headers)!
        if let redirect = answer.redirect {
            client.urlProtocol(self, wasRedirectedTo: URLRequest(url: redirect), redirectResponse: response)
            return client.urlProtocolDidFinishLoading(self)
        }
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        guard !answer.isStuck else { return }
        sendData()
    }

    @objc
    private func sendData() {
        guard !isStopped.withLock(\.self) else { return }
        client?.urlProtocol(self, didLoad: answer.data)
        sentCount += 1
        if answer.repetitions == 1 {
            client?.urlProtocolDidFinishLoading(self)
        } else if sentCount < answer.repetitions {
            perform(#selector(sendData), with: nil, afterDelay: 0)
        }
    }

    override func stopLoading() {
        isStopped.withLock { $0 = true }
        guard let url = request.url else { return }
        _ = Self.stopped.withLock { $0.insert(url) }
    }
}

/// Stands for the type an app uses for all of its requests.
actor StubClient: MarkdownImageSession {
    // MARK: - Public Properties
    private(set) var requests: [MarkdownImageRequest] = []

    // MARK: - Private Properties
    private let answer: @Sendable (MarkdownImageRequest) async throws(MarkdownImageError) -> Data

    // MARK: - Initializers
    init(answer: @escaping @Sendable (MarkdownImageRequest) async throws(MarkdownImageError) -> Data) {
        self.answer = answer
    }

    // MARK: - Methods
    func data(for request: MarkdownImageRequest) async throws(MarkdownImageError) -> Data {
        requests.append(request)
        return try await answer(request)
    }
}

/// Creates files that contain images.
enum TestFile {
    /// An image whose upper half is red and whose lower half is blue.
    static func image(
        width: Int,
        height: Int,
        type: UTType = .png,
        orientation: CGImagePropertyOrientation = .up,
        frameCount: Int = 1,
    ) -> Data {
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, frameCount, nil)!
        for index in 0 ..< frameCount {
            let image = index == 0 ? pixels(width: width, height: height) : pixels(width: width, height: height, isGreen: true)
            CGImageDestinationAddImage(
                destination,
                image,
                [kCGImagePropertyOrientation: orientation.rawValue] as CFDictionary,
            )
        }
        CGImageDestinationFinalize(destination)
        return data as Data
    }

    /// An image that moves. The first frame is red and blue, and all others are green.
    ///
    /// - Parameters:
    ///   - delays: How long the frames are visible, in seconds.
    ///   - loopCount: 0 stands for an animation without an end.
    static func animation(
        width: Int = 40,
        height: Int = 20,
        type: UTType = .gif,
        delays: [TimeInterval] = [0.02, 0.02, 0.02],
        loopCount: Int = 0,
    ) -> Data {
        let (dictionary, loopKey, delayKey) = type == .png
            ? (kCGImagePropertyPNGDictionary, kCGImagePropertyAPNGLoopCount, kCGImagePropertyAPNGDelayTime)
            : (kCGImagePropertyGIFDictionary, kCGImagePropertyGIFLoopCount, kCGImagePropertyGIFDelayTime)
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, delays.count, nil)!
        CGImageDestinationSetProperties(destination, [dictionary: [loopKey: loopCount]] as CFDictionary)
        for (index, delay) in delays.enumerated() {
            CGImageDestinationAddImage(
                destination,
                pixels(width: width, height: height, isGreen: index > 0),
                [dictionary: [delayKey: delay]] as CFDictionary,
            )
        }
        CGImageDestinationFinalize(destination)
        return data as Data
    }

    private static func pixels(width: Int, height: Int, isGreen: Bool = false) -> CGImage {
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
        )!
        context.setFillColor(isGreen ? CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1) : CGColor(
            srgbRed: 1,
            green: 0,
            blue: 0,
            alpha: 1,
        ))
        context.fill(CGRect(x: 0, y: height / 2, width: width, height: height - height / 2))
        context.setFillColor(isGreen ? CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1) : CGColor(
            srgbRed: 0,
            green: 0,
            blue: 1,
            alpha: 1,
        ))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
        return context.makeImage()!
    }

    /// A valid PNG file that promises an image of any size, although it only has a few bytes.
    static func png(claimingWidth width: UInt32, height: UInt32) -> Data {
        var file = image(width: 1, height: 1)
        // The signature has 8 bytes, the length and the name of the first chunk another 8.
        file.replaceSubrange(16 ..< 24, with: [width, height].flatMap { withUnsafeBytes(of: $0.bigEndian, Array.init) })
        let checksum = file[12 ..< 29].reduce(UInt32.max) { checksum, byte in
            (0 ..< 8).reduce(checksum ^ UInt32(byte)) { value, _ in value & 1 == 1 ? value >> 1 ^ 0xEDB8_8320 : value >> 1 }
        }
        file.replaceSubrange(29 ..< 33, with: withUnsafeBytes(of: (~checksum).bigEndian, Array.init))
        return file
    }
}

extension CGImage {
    /// The color of a pixel, counted from the top left corner.
    func color(x: Int, y: Int) -> [UInt8] {
        var pixel: [UInt8] = [0, 0, 0, 0]
        let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
        )
        context?.draw(self, in: CGRect(x: -x, y: y - height + 1, width: width, height: height))
        return pixel
    }
}
