import Foundation
import Synchronization

/// Limits how many images are downloaded and decoded at the same time.
///
/// A text can contain hundreds of images. Without a limit, all of their files could be in memory while they wait for the
/// ``ImageDecoder``.
final class ImageLoadingLimit: Sendable {
    private enum Admission {
        case granted
        case cancelled
        case waiting
    }

    private struct State {
        var runningCount = 0
        var waiting: [(id: UUID, continuation: CheckedContinuation<Bool, Never>)] = []
    }

    // MARK: - Public Properties
    static let remote = ImageLoadingLimit(maximumCount: standardCount)
    /// Images that need no server do not have to wait for slow ones.
    static let local = ImageLoadingLimit(maximumCount: standardCount)

    var waitingCount: Int { state.withLock(\.waiting.count) }

    // MARK: - Private Properties
    private static let standardCount = {
        #if os(watchOS)
        3
        #else
        8
        #endif
    }()

    private let maximumCount: Int
    private let state = Mutex(State())

    // MARK: - Initializers
    init(maximumCount: Int) {
        self.maximumCount = maximumCount
    }

    // MARK: - Methods
    /// Waits until there is room for another image. Call ``end()`` when it is finished.
    ///
    /// The latest image comes first. While somebody scrolls, it is the one that is most likely still visible.
    ///
    /// - Returns: `false` if the task was cancelled. In this case, ``end()`` must not be called.
    func begin() async -> Bool {
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let admission: Admission = state.withLock { state in
                    guard !Task.isCancelled else { return .cancelled }
                    guard state.runningCount == maximumCount else {
                        state.runningCount += 1
                        return .granted
                    }
                    state.waiting.append((id, continuation))
                    return .waiting
                }
                if admission != .waiting { continuation.resume(returning: admission == .granted) }
            }
        } onCancel: {
            let continuation = state.withLock { state in
                state.waiting.firstIndex { $0.id == id }.map { state.waiting.remove(at: $0).continuation }
            }
            continuation?.resume(returning: false)
        }
    }

    func end() {
        let next = state.withLock { state in
            // The next image takes over the place of this one.
            let next = state.waiting.popLast()
            if next == nil { state.runningCount -= 1 }
            return next?.continuation
        }
        next?.resume(returning: true)
    }
}
