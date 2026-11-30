// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// A per-character estimate of how many tokens a local model needs for some text.
///
/// Rules:
/// - A digit, a symbol, a newline or tab, and any space that does not join a following
///   word each cost one token.
/// - A non-ASCII character costs its UTF-8 length.
/// - A word-like run of ASCII letters costs one token per three letters. Word-like means
///   lowercase, capitalised, or an acronym of up to 6 letters, at most 16 letters long.
/// - A camelCase or PascalCase identifier of up to 48 letters is counted word by word, if
///   every word has at least three letters (`fetchUserProfile`, `HTTPServer`).
/// - Any other run of letters costs one token per letter.
///
/// Measured against `qwen3-coder:30b` through Ollama 0.34.2 on 2026-11-30 (see
/// docs/INFERENCE.md, "Local context budgets"):
/// - The estimate was at or above the real count for English, snake_case and camelCase
///   code, numbers, Hindi, Chinese, Cyrillic, Arabic, emoji, URLs, base64 and symbol-heavy
///   text.
/// - It came to about half the one-token-per-byte count for English and snake_case code.
///   For camelCase code and constant names it was closer to the byte count.
/// - Random lowercase "words" were under-counted, at about 65% of the real count.
/// - Hex hashes and long digit strings were under by up to 2%, which the template reserve
///   covers.
///
/// An under-count fails safely. A prompt longer than the whole window is refused by Ollama
/// (local requests set `truncate: false`). A smaller under-count leaves less room for the
/// answer, which then stops at the window's end and is reported as `answerLimitReached`.
enum TokenEstimate {
    static func tokens(in text: String) -> Int {
        var counter = Counter()
        for scalar in text.unicodeScalars {
            counter.add(scalar)
        }
        return counter.finish()
    }

    private struct Counter {
        private var total = 0
        private var spaces = 0
        private var run: [UInt8] = []

        mutating func add(_ scalar: Unicode.Scalar) {
            let value = scalar.value
            if isLetter(value) {
                flushSpaces(beforeLetter: true)
                run.append(UInt8(value))
                return
            }
            flushRun()
            if value == 32 {
                spaces += 1
                return
            }
            flushSpaces(beforeLetter: false)
            total += Self.utf8Length(value)
        }

        mutating func finish() -> Int {
            flushRun()
            flushSpaces(beforeLetter: false)
            return total
        }

        private mutating func flushRun() {
            guard !run.isEmpty else { return }
            total += LetterRun.tokens(run)
            run.removeAll(keepingCapacity: true)
        }

        /// One space joins the next word's token. Any other run of spaces costs at least one
        /// token, and long runs one per four spaces.
        private mutating func flushSpaces(beforeLetter: Bool) {
            guard spaces > 0 else { return }
            let extra = beforeLetter ? spaces - 1 : spaces
            total += (extra + 3) / 4
            spaces = 0
        }

        private func isLetter(_ value: UInt32) -> Bool {
            (65...90).contains(value) || (97...122).contains(value)
        }

        private static func utf8Length(_ value: UInt32) -> Int {
            switch value {
            case ..<0x80: return 1
            case ..<0x800: return 2
            case ..<0x10000: return 3
            default: return 4
            }
        }
    }

    /// The cost of a run of ASCII letters.
    enum LetterRun {
        static func tokens(_ letters: [UInt8]) -> Int {
            let whole = wordCost(letters[...])
            if whole < letters.count || letters.count == 1 {
                return whole
            }
            guard letters.count <= 48 else { return letters.count }
            let words = splitCamelCase(letters)
            guard words.count > 1, words.allSatisfy({ $0.count >= 3 }) else { return letters.count }
            return words.reduce(0) { $0 + wordCost($1) }
        }

        /// One token per three letters for a word-like run, else one per letter.
        static func wordCost(_ letters: ArraySlice<UInt8>) -> Int {
            let count = letters.count
            guard count > 0 else { return 0 }
            let uppercase = letters.map(isUpper)
            let allLower = !uppercase.contains(true)
            let shortAcronym = !uppercase.contains(false) && count <= 6
            let capitalised = count > 1 && uppercase[0] && !uppercase.dropFirst().contains(true)
            let wordLike = count <= 16 && (allLower || shortAcronym || capitalised)
            return wordLike ? (count + 2) / 3 : count
        }

        /// Splits at case changes: `fetchUserProfile` into fetch, User, Profile, and
        /// `HTTPServer` into HTTP, Server.
        static func splitCamelCase(_ letters: [UInt8]) -> [ArraySlice<UInt8>] {
            var words: [ArraySlice<UInt8>] = []
            var index = 0
            while index < letters.count {
                var end = index
                if isUpper(letters[index]) {
                    while end < letters.count && isUpper(letters[end]) {
                        end += 1
                    }
                    if end < letters.count && end - index > 1 {
                        // An acronym followed by a word: the last capital starts the word.
                        words.append(letters[index..<(end - 1)])
                        index = end - 1
                        end = index + 1
                    } else if end < letters.count {
                        end = index + 1
                    } else {
                        words.append(letters[index..<end])
                        index = end
                        continue
                    }
                }
                while end < letters.count && !isUpper(letters[end]) {
                    end += 1
                }
                words.append(letters[index..<end])
                index = end
            }
            return words
        }

        private static func isUpper(_ letter: UInt8) -> Bool {
            (65...90).contains(letter)
        }
    }
}
