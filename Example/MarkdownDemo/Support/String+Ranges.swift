import Foundation

extension String {
    /// Everything that matches a text, from the beginning to the end.
    ///
    /// The library works with `NSRange`, like the text views of the system.
    func ranges(
        of query: String,
        options: NSString.CompareOptions = [.caseInsensitive, .diacriticInsensitive],
    ) -> [NSRange] {
        let text = self as NSString
        var ranges: [NSRange] = []
        var start = 0
        while !query.isEmpty, start < text.length {
            let rest = NSRange(location: start, length: text.length - start)
            let range = text.range(of: query, options: options, range: rest, locale: .current)
            guard range.length > 0 else { break }
            ranges.append(range)
            start = NSMaxRange(range)
        }
        return ranges
    }
}
