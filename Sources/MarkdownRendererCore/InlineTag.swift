/// An HTML tag within text that has a meaning. All other tags are shown as they are written.
enum InlineTag: Equatable {
    enum Element: CaseIterable {
        case emphasis
        case strong
        case strikethrough
        case underline
        case `subscript`
        case superscript
        case keyboardInput
    }

    case lineBreak
    /// The associated name is the one in the source, because it has to be the same in the closing tag.
    case opening(Element, name: String)
    case closing(Element, name: String)

    // MARK: - Private Properties
    private static let lineBreakName = "br"

    private static let elements: [String: Element] = [
        "em": .emphasis, "i": .emphasis,
        "strong": .strong, "b": .strong,
        "del": .strikethrough, "s": .strikethrough, "strike": .strikethrough,
        "ins": .underline, "u": .underline,
        "sub": .subscript,
        "sup": .superscript,
        "kbd": .keyboardInput,
    ]

    private static let maximumNameLength = elements.keys.map(\.utf8.count).max() ?? 0

    // MARK: - Initializers
    /// - Parameter html: A complete tag. Its attributes are ignored.
    init?(_ html: some Collection<UInt8>) {
        let (isClosing, name, _) = Self.split(html)
        if name == Self.lineBreakName, !isClosing {
            self = .lineBreak
        } else if let element = Self.elements[name] {
            self = isClosing ? .closing(element, name: name) : .opening(element, name: name)
        } else {
            return nil
        }
    }

    // MARK: - Methods
    /// Whether a text that starts with `<` and has no `>` can become one of the tags.
    ///
    /// Attributes are not considered, because `a <b and c` would otherwise disappear while it is received.
    static func isBeginning(_ html: some Collection<UInt8>) -> Bool {
        let (_, name, rest) = split(html)
        guard !rest.isEmpty else {
            return lineBreakName.hasPrefix(name) || elements.keys.contains { $0.hasPrefix(name) }
        }
        return (name == lineBreakName || elements[name] != nil) && rest.allSatisfy { " \t\r\n/".utf8.contains($0) }
    }

    /// Returns the name in lower case and everything behind it.
    private static func split<HTML: Collection<UInt8>>(
        _ html: HTML,
    ) -> (isClosing: Bool, name: String, rest: HTML.SubSequence) {
        var rest = html.dropFirst()
        let isClosing = rest.first == UInt8(ascii: "/")
        if isClosing { rest = rest.dropFirst() }
        // Longer names belong to other tags, however long they are.
        let name = rest.prefix(maximumNameLength + 1).prefix { byte in
            (UInt8(ascii: "a") ... UInt8(ascii: "z")).contains(byte | 0x20) || (0x30 ... 0x39).contains(byte)
                || byte == UInt8(ascii: "-")
        }
        return (isClosing, String(decoding: name, as: UTF8.self).lowercased(), rest[name.endIndex...])
    }
}
