import Foundation
import MarkdownRendererTreeSitter
import Synchronization

/// A mistake in the rules of a language. The tests make sure that there is none.
package enum SyntaxQueryError: Error, Equatable {
    case missingFile(String)
    case invalidRule(offset: Int, excerpt: String)
    case unknownCapture(String)
    case unknownCondition(String)
}

/// The rules that decide which part of a syntax tree gets which kind.
///
/// They are written in the query language of Tree-sitter, with these additions:
///
/// - The name of a capture is a ``SyntaxToken/Kind``, or `plain` for code within something else, such as a string.
///   `embedded.CSS` is a part in another language.
/// - A later rule wins over an earlier one for the same part, and an inner part wins over the one that contains it.
/// - Because regular expressions are slow, there are only simple conditions: `#any-of?` compares with a list of words,
///   `#capitalized?` is true for names like `Color`, `#uppercase?` for names like `MAX_SIZE`, and `#prefix?` compares the
///   beginning.
final class SyntaxQuery: Sendable {
    /// What a capture stands for.
    enum Capture: Sendable, Hashable {
        case token(SyntaxToken.Kind)
        case plain
        case embedded(SyntaxLanguage)

        init?(name: String) {
            if let kind = SyntaxToken.Kind(rawValue: name) {
                self = .token(kind)
            } else if name == "plain" {
                self = .plain
            } else if name.hasPrefix("embedded."), let language = SyntaxLanguage(rawValue: String(name.dropFirst(9))) {
                self = .embedded(language)
            } else {
                return nil
            }
        }
    }

    private enum Condition: Sendable {
        case anyOf(Set<[UInt16]>, maximumLength: Int)
        case capitalized
        case uppercase
        case prefix([UInt16])

        func isMet(by text: ArraySlice<UInt16>) -> Bool {
            switch self {
            case let .anyOf(words, maximumLength): text.count <= maximumLength && words.contains(Array(text))
            case .capitalized: text.first.map(Self.isUppercase) ?? false
            case .uppercase: text.count > 1 && text.first.map(Self.isUppercase) ?? false && !text
                .contains(where: Self.isLowercase)
            case let .prefix(prefix): text.starts(with: prefix)
            }
        }

        private static func isUppercase(_ character: UInt16) -> Bool { 0x41 ... 0x5A ~= character }
        private static func isLowercase(_ character: UInt16) -> Bool { 0x61 ... 0x7A ~= character }
    }

    // MARK: - Public Properties
    /// Only read after the initializer, which Tree-sitter allows on several threads.
    nonisolated(unsafe) let pointer: OpaquePointer

    // MARK: - Private Properties
    private let captures: [Capture]
    /// The conditions for each rule, and the capture they belong to.
    private let conditions: [[(capture: UInt32, condition: Condition)]]

    private static let queries = Mutex<[SyntaxLanguage: SyntaxQuery]>([:])

    // MARK: - Initializers
    init(_ source: String, language: SyntaxLanguage) throws(SyntaxQueryError) {
        var (offset, error) = (UInt32(0), TSQueryErrorNone)
        guard let pointer = markdown_ts_query_new(
            language.parser, source, UInt32(source.utf8.count), &offset, &error,
        ) else {
            let excerpt = source.utf8.dropFirst(Int(offset)).prefix(60)
            throw .invalidRule(offset: Int(offset), excerpt: String(decoding: excerpt, as: UTF8.self))
        }
        self.pointer = pointer
        do {
            self.captures = try Self.captures(of: pointer)
            self.conditions = try Self.conditions(of: pointer)
        } catch {
            markdown_ts_query_delete(pointer)
            throw error
        }
    }

    deinit {
        markdown_ts_query_delete(pointer)
    }

    // MARK: - Methods
    /// Returns the rules for a language. Creating them takes a moment, so this only happens once.
    static func query(for language: SyntaxLanguage) throws(SyntaxQueryError) -> SyntaxQuery {
        if let query = queries.withLock({ $0[language] }) { return query }
        var source = ""
        for name in language.queries {
            guard let url = Bundle.module.url(forResource: name, withExtension: "scm"),
                  let rules = try? String(contentsOf: url, encoding: .utf8)
            else { throw .missingFile(name) }
            source += rules
        }
        let query = try SyntaxQuery(source, language: language)
        queries.withLock { $0[language] = query }
        return query
    }

    func capture(at index: UInt32) -> Capture {
        captures[Int(index)]
    }

    /// Whether all conditions of a rule are met.
    ///
    /// - Parameter text: Returns the text of a capture.
    func isValid(_ match: TSQueryMatch, text: (TSNode) -> ArraySlice<UInt16>) -> Bool {
        let conditions = conditions[Int(match.pattern_index)]
        guard !conditions.isEmpty else { return true }
        let captures = UnsafeBufferPointer(start: match.captures, count: Int(match.capture_count))
        return conditions.allSatisfy { index, condition in
            captures.allSatisfy { $0.index != index || condition.isMet(by: text($0.node)) }
        }
    }

    // MARK: Reading the rules
    private static func captures(of query: OpaquePointer) throws(SyntaxQueryError) -> [Capture] {
        var result: [Capture] = []
        for index in 0 ..< markdown_ts_query_capture_count(query) {
            var length: UInt32 = 0
            let name = string(markdown_ts_query_capture_name_for_id(query, index, &length), length: length)
            guard let capture = Capture(name: name) else { throw .unknownCapture(name) }
            result.append(capture)
        }
        return result
    }

    private static func conditions(
        of query: OpaquePointer,
    ) throws(SyntaxQueryError) -> [[(capture: UInt32, condition: Condition)]] {
        var result: [[(capture: UInt32, condition: Condition)]] = []
        for pattern in 0 ..< markdown_ts_query_pattern_count(query) {
            var count: UInt32 = 0
            let steps = UnsafeBufferPointer(
                start: markdown_ts_query_predicates_for_pattern(query, pattern, &count),
                count: Int(count),
            )
            var conditions: [(capture: UInt32, condition: Condition)] = []
            for steps in steps.split(separator: TSQueryPredicateStepTypeDone, by: \.type) {
                var words = steps.filter { $0.type == TSQueryPredicateStepTypeString }.map { step in
                    var length: UInt32 = 0
                    return string(markdown_ts_query_string_value_for_id(query, step.value_id, &length), length: length)
                }
                let name = words.isEmpty ? "" : words.removeFirst()
                guard let capture = steps.first(where: { $0.type == TSQueryPredicateStepTypeCapture })?.value_id,
                      let condition = condition(name, words: words.map { Array($0.utf16) })
                else { throw .unknownCondition(name) }
                conditions.append((capture, condition))
            }
            result.append(conditions)
        }
        return result
    }

    private static func condition(_ name: String, words: [[UInt16]]) -> Condition? {
        switch name {
        case "any-of?": .anyOf(Set(words), maximumLength: words.map(\.count).max() ?? 0)
        case "capitalized?": .capitalized
        case "uppercase?": .uppercase
        case "prefix?": words.first.map(Condition.prefix)
        default: nil
        }
    }

    private static func string(_ pointer: UnsafePointer<CChar>?, length: UInt32) -> String {
        pointer.map { pointer in
            pointer.withMemoryRebound(to: UInt8.self, capacity: Int(length)) {
                String(decoding: UnsafeBufferPointer(start: $0, count: Int(length)), as: UTF8.self)
            }
        } ?? ""
    }
}

extension Sequence {
    fileprivate func split<Value: Equatable>(separator: Value, by value: (Element) -> Value) -> [[Element]] {
        var result: [[Element]] = [[]]
        for element in self {
            if value(element) == separator { result.append([]) } else { result[result.count - 1].append(element) }
        }
        return result.filter { !$0.isEmpty }
    }
}
