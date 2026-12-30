import Foundation
import os
import Synchronization
import UniformTypeIdentifiers

/// Receives the data of an image, and stops as soon as it is clear that it cannot be shown.
struct ImageDownload {
    private final class Delegate: NSObject, URLSessionDataDelegate {
        // MARK: - Private Properties
        private let download: ImageDownload
        private let continuation: AsyncThrowingStream<Data, any Error>.Continuation
        private let byteCount = Mutex(0)

        // MARK: - Initializers
        init(download: ImageDownload, continuation: AsyncThrowingStream<Data, any Error>.Continuation) {
            self.download = download
            self.continuation = continuation
        }

        // MARK: - Methods
        func urlSession(
            _: URLSession,
            task _: URLSessionTask,
            willPerformHTTPRedirection _: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void,
        ) {
            if let url = request.url, download.request.allowsRedirect(to: url) { return completionHandler(request) }
            download.log("The server redirects to an address that is not allowed.")
            continuation.finish(throwing: MarkdownImageError.unsupportedURL)
            completionHandler(nil)
        }

        func urlSession(
            _: URLSession,
            dataTask _: URLSessionDataTask,
            didReceive response: URLResponse,
            completionHandler: @escaping (URLSession.ResponseDisposition) -> Void,
        ) {
            do {
                try download.check(response)
                completionHandler(.allow)
            } catch {
                continuation.finish(throwing: error)
                completionHandler(.cancel)
            }
        }

        /// A server does not have to announce the size, and can also send more than that.
        ///
        /// The bytes are counted as they arrive, because the task that collects them can have to wait for a free thread.
        func urlSession(_: URLSession, dataTask task: URLSessionDataTask, didReceive data: Data) {
            let total = byteCount.withLock { count in
                count += data.count
                return count
            }
            guard total <= download.request.maximumByteCount else {
                download.logSize()
                continuation.finish(throwing: URLError(.dataLengthExceedsMaximum))
                return task.cancel()
            }
            continuation.yield(data)
        }

        func urlSession(_: URLSession, task _: URLSessionTask, didCompleteWithError error: (any Error)?) {
            continuation.finish(throwing: error)
        }
    }

    // MARK: - Public Properties
    let request: MarkdownImageRequest

    // MARK: - Methods
    /// Cancelling the task stops the download.
    func data(from session: URLSession) async throws(MarkdownImageError) -> Data {
        let (chunks, continuation) = AsyncThrowingStream.makeStream(of: Data.self)
        let task = session.dataTask(with: request.url)
        // The convenience methods of the session return either all data at the end, or every byte on its own.
        task.delegate = Delegate(download: self, continuation: continuation)
        task.resume()
        defer { task.cancel() }

        var data = Data()
        do {
            for try await chunk in chunks { data += chunk }
        } catch let error as MarkdownImageError {
            throw error
        } catch {
            guard !Task.isCancelled else { throw .cancelled }
            log(error)
            throw .loadingFailed(error)
        }
        // If the task is cancelled, the stream ends without an error, and the data is incomplete.
        guard !Task.isCancelled else { throw .cancelled }
        return data
    }

    private func check(_ response: URLResponse) throws(MarkdownImageError) {
        if let response = response as? HTTPURLResponse, !(200 ..< 300).contains(response.statusCode) {
            log("The server answered with the status \(response.statusCode).")
            throw .loadingFailed(URLError(.badServerResponse))
        }
        guard response.expectedContentLength <= request.maximumByteCount else {
            logSize()
            throw .loadingFailed(URLError(.dataLengthExceedsMaximum))
        }
        guard response.canBeImage else {
            log("The server sends the type \(response.mimeType ?? ""), which is not a supported image.")
            throw .invalidData
        }
    }

    private func logSize() {
        log("The file has more than \(request.maximumByteCount) bytes.")
    }

    /// The description can contain the name of the server, which is a part of the text.
    private func log(_ error: any Error) {
        let error = error as NSError
        Logger.images.error("""
        The download failed with the error \(error.code, privacy: .public) of \(error.domain, privacy: .public). \
        \(error.localizedDescription, privacy: .private) \(request.url.logDescription, privacy: .private)
        """)
    }

    private func log(_ message: String) {
        Logger.images.error("\(message, privacy: .public) \(request.url.logDescription, privacy: .private)")
    }
}

extension URLResponse {
    /// Whether the type of the content permits an image. The data itself has the last word, but there is no reason to download
    /// a website or a video.
    fileprivate var canBeImage: Bool {
        // Many servers send no type, a general one or one that does not exist.
        guard let mimeType, let type = UTType(mimeType: mimeType), !type.isDynamic, type != .data else { return true }
        // SVG is an image and a text.
        return type.conforms(to: .image) && !type.conforms(to: .text)
    }
}
