#if Math && (os(iOS) || os(macOS) || os(visionOS))
import Foundation

/// A thread whose stack is large enough for every formula.
///
/// SwiftMath calls itself for every group in a formula. If that uses up the stack, the app crashes, and nothing can catch it.
/// The usual stack of 512 KB is only enough for 24 fractions inside of each other.
enum LargeStack {
    // MARK: - Private Properties
    /// A formula that only consists of braces needs the most. At twice the ``LaTeXTranslator/maximumLength``, which a translated
    /// formula can have, it is 42 MB in a debug build of SwiftMath 1.8.1. Memory that is not used does not count, so a usual
    /// formula does not need more than on any other thread.
    private static let size = 96 << 20

    // MARK: - Methods
    /// Waits until `body` has finished.
    ///
    /// - Returns: `false` if the system could not create a thread.
    static func run(_ body: () -> Void) -> Bool {
        withoutActuallyEscaping(body) { body in
            var body = body
            var attributes = pthread_attr_t()
            pthread_attr_init(&attributes)
            defer { pthread_attr_destroy(&attributes) }
            pthread_attr_setstacksize(&attributes, size)
            // The main thread can be waiting.
            pthread_attr_set_qos_class_np(&attributes, QOS_CLASS_USER_INTERACTIVE, 0)
            var thread: pthread_t?
            return withUnsafeMutablePointer(to: &body) { body in
                let error = pthread_create(&thread, &attributes, { body in
                    autoreleasepool { body.assumingMemoryBound(to: (() -> Void).self).pointee() }
                    return nil
                }, body)
                guard error == 0, let thread else { return false }
                return pthread_join(thread, nil) == 0
            }
        }
    }
}
#endif
