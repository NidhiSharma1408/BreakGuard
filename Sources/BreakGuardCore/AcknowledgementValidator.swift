import Foundation

/// Checks that an emergency acknowledgement is a real attempt at writing.
public struct AcknowledgementValidator {
    /// Developer-configurable minimum length.
    public var minimumCharacters = 120
    public var minimumSentences = 2
    public var minimumWords = 15
    public var minimumDistinctWords = 10

    public init() {}

    public struct Result: Equatable {
        public var characters: Int
        /// What still has to change, or nil if the text is acceptable.
        public var problem: String?
        public var isValid: Bool { problem == nil }
    }

    public func check(_ text: String) -> Result {
        // Collapse whitespace so padding with spaces doesn't count.
        let clean = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let count = clean.count

        func fail(_ message: String) -> Result { Result(characters: count, problem: message) }

        if count < minimumCharacters {
            return fail("Keep writing: \(minimumCharacters - count) more characters needed.")
        }
        if hasFiller(clean) {
            return fail("Please write real words rather than repeated characters.")
        }
        let words = Self.words(clean)
        if words.count < minimumWords || Set(words).count < minimumDistinctWords {
            return fail("Please explain in your own words, without repeating the same ones.")
        }
        let sentences = clean.split(whereSeparator: { ".!?।。".contains($0) })
            .filter { Self.words(String($0)).count >= 4 }
        if sentences.count < minimumSentences {
            return fail("Please write at least \(minimumSentences) full sentences.")
        }
        return Result(characters: count, problem: nil)
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased()
            .split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
            .filter { $0.contains(where: \.isLetter) }
    }

    private func hasFiller(_ text: String) -> Bool {
        var run = 0
        var previous: Character?
        for c in text.lowercased() {
            run = c == previous ? run + 1 : 1
            previous = c
            if run >= 5 { return true }
        }
        return text.split(separator: " ").contains { $0.count > 40 }
    }
}
