import Foundation

/// Counts how often a JPEG file goes over its image.
///
/// A progressive file starts with a blurry version and refines it with every scan. About ten are common, but there is no limit.
/// Since each scan touches every pixel, a file of three megabytes can keep a processor busy for minutes.
enum JPEGScans {
    // MARK: - Private Properties
    private static let maximumCount = 50

    // MARK: - Methods
    /// Whether a file has far more scans than any program would write.
    static func areExcessive(in file: Data) -> Bool {
        file.withUnsafeBytes { bytes in
            var (count, position) = (0, 0)
            while let marker = marker(in: bytes, from: position) {
                position = marker.end
                switch marker.code {
                // These have no content: a byte of the image that looks like a marker, the beginning, and the points from which
                // a damaged image can continue.
                case 0x00, 0x01, 0xD0 ... 0xD8: continue
                // The end. Cameras append other data after it, such as a video.
                case 0xD9: return false
                case 0xDA:
                    count += 1
                    if count > maximumCount { return true }
                default: break
                }
                guard position + 1 < bytes.count else { return false }
                position += Int(bytes[position]) << 8 | Int(bytes[position + 1])
            }
            return false
        }
    }

    private static func marker(in bytes: UnsafeRawBufferPointer, from start: Int) -> (code: UInt8, end: Int)? {
        guard start < bytes.count, let base = bytes.baseAddress,
              let match = memchr(base + start, 0xFF, bytes.count - start) else { return nil }
        // Any number of these bytes can come before the code.
        var position = UnsafeRawPointer(match) - base
        while position < bytes.count, bytes[position] == 0xFF { position += 1 }
        return position < bytes.count ? (bytes[position], position + 1) : nil
    }
}
