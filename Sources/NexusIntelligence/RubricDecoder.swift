// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Turns a model's scoring reply, which is untrusted, into a `RubricResult` (M5).
///
/// **The reply's shape.** Exactly one JSON object (RFC 8259) and nothing else:
///
///     {"criteria":[{"id":"<criterion id>","level":"<level id>","evidence":"<quote>","improvement":"<text>"}]}
///
/// - The object has exactly one field, `criteria`, a list. Each item is an object with exactly the
///   four fields `id`, `level`, `evidence` and `improvement`, each a string, in any order.
/// - Whitespace (space, tab, line feed, carriage return) may surround the object and its tokens.
/// - **One code fence is tolerated.** The reply may be wrapped in one fence whose opening line is
///   exactly three backticks and `json`, followed by a line break, and whose closing line is exactly
///   three backticks at the very end. Any other fence, such as one without `json`, with `JSON`, with
///   text before it or after it, or unclosed, is rejected. Models often add this fence although the
///   prompt asks for none; it changes nothing about the object inside.
///
/// **Rejected as a whole** (`RubricResult.notScored`, so no criterion shows a level): an empty reply,
/// one longer than `maximumOutputBytes`, anything that is not one JSON object (prose before or after
/// it included), a field name repeated in one object, other or missing fields, a value that is not a
/// string where a string is required (numbers, true, false and null included), a criterion id the
/// rubric does not have, the same criterion twice, and nesting deeper than the format.
///
/// **"Not scored" for one criterion**, the others unaffected: a criterion the reply leaves out (never
/// a guessed level), a level that is not one of that criterion's level ids (exact and case-sensitive),
/// evidence that is empty, shorter or longer than `EvidenceGrounding` allows, or not in the answer,
/// and an improvement that is empty, longer than `maximumImprovementCharacters`, holds a hidden
/// character (`hasHiddenCharacters`) or states a score (`statesAScore`). The checks run in this
/// order, and the first that fails is reported.
public enum RubricDecoder {
    /// The longest reply read, in UTF-8 bytes. A full reply for four criteria at their longest is
    /// about 3 KB before escapes; anything much longer is not a reply in this format.
    public static let maximumOutputBytes = 16_384
    /// The longest improvement, in characters after collapsing whitespace.
    public static let maximumImprovementCharacters = 300

    /// The four fields of every item, and nothing else.
    static let entryFields: Set<String> = ["id", "level", "evidence", "improvement"]

    /// Decodes a reply to `request`, checking every quote against the answer as the model received
    /// it (`RubricScoringRequest.sentAnswer`).
    public static func decode(_ output: String, for request: RubricScoringRequest) -> RubricResult {
        decode(output, criteria: request.criteria, answer: request.sentAnswer)
    }

    /// Decodes `output` against `criteria`, checking every quote against `answer`.
    public static func decode(_ output: String, criteria: [RubricCriterion], answer: String) -> RubricResult {
        let entries: [String: Entry]
        do {
            entries = try readEntries(output, criteria: criteria)
        } catch let problem as RubricOutputProblem {
            return .notScored(problem)
        } catch {
            return .notScored(.invalidJSON)
        }
        let passage = EvidenceGrounding.Passage(normalised: EvidenceGrounding.normalized(answer))
        let results = criteria.map { criterion in
            CriterionResult(criterion: criterion,
                            outcome: outcome(for: criterion, entry: entries[criterion.id], answer: passage))
        }
        return .scored(results)
    }

    /// One item of the reply, its fields still unchecked.
    struct Entry {
        let level: String
        let evidence: String
        let improvement: String
    }

    /// The reply's items by criterion id, or the reason the whole reply is rejected.
    static func readEntries(_ output: String, criteria: [RubricCriterion]) throws -> [String: Entry] {
        guard output.utf8.count <= maximumOutputBytes else {
            throw RubricOutputProblem.tooLarge
        }
        let body = try unfenced(Array(output.unicodeScalars))
        guard let first = body.first(where: { !StrictJSON.isWhitespace($0) }) else {
            throw RubricOutputProblem.empty
        }
        guard first == "{" else {
            throw RubricOutputProblem.notAnObject
        }
        let top = try StrictJSON.parse(body)
        guard case .object(let members) = top else {
            throw RubricOutputProblem.notAnObject
        }
        guard members.count == 1, members[0].key == "criteria" else {
            throw RubricOutputProblem.unexpectedKeys
        }
        guard case .array(let items) = members[0].value else {
            throw RubricOutputProblem.criteriaNotAList
        }
        let known = Set(criteria.map(\.id))
        var entries: [String: Entry] = [:]
        for item in items {
            guard case .object(let fields) = item else {
                throw RubricOutputProblem.entryNotAnObject
            }
            // The reader has already refused a field name repeated in one object.
            guard Set(fields.map(\.key)) == entryFields else {
                throw RubricOutputProblem.entryKeys
            }
            var text: [String: String] = [:]
            for field in fields {
                guard case .string(let value) = field.value else {
                    throw RubricOutputProblem.notText(field.key)
                }
                text[field.key] = value
            }
            let id = text["id", default: ""]
            guard known.contains(id) else {
                throw RubricOutputProblem.unknownCriterion(id)
            }
            guard entries[id] == nil else {
                throw RubricOutputProblem.duplicateCriterion(id)
            }
            entries[id] = Entry(level: text["level", default: ""], evidence: text["evidence", default: ""],
                                improvement: text["improvement", default: ""])
        }
        return entries
    }

    /// The reply without its one tolerated fence, or the reply itself when it has none.
    static func unfenced(_ scalars: [Unicode.Scalar]) throws -> ArraySlice<Unicode.Scalar> {
        var start = scalars.startIndex
        var end = scalars.endIndex
        while start < end && StrictJSON.isWhitespace(scalars[start]) {
            start += 1
        }
        while end > start && StrictJSON.isWhitespace(scalars[end - 1]) {
            end -= 1
        }
        let text = scalars[start..<end]
        let tick: Unicode.Scalar = "`"
        guard text.starts(with: [tick, tick, tick]) else {
            return text
        }
        let opener = Array("```json".unicodeScalars)
        guard text.starts(with: opener) else {
            throw RubricOutputProblem.badFence
        }
        var bodyStart = start + opener.count
        if bodyStart < end && scalars[bodyStart] == "\r" {
            bodyStart += 1
        }
        guard bodyStart < end, scalars[bodyStart] == "\n" else {
            throw RubricOutputProblem.badFence
        }
        bodyStart += 1
        let closer = Array("\n```".unicodeScalars)
        // The closer's line break must come after the opener's, not be the same one.
        guard end - closer.count >= bodyStart, text.suffix(closer.count).elementsEqual(closer) else {
            throw RubricOutputProblem.badFence
        }
        return scalars[bodyStart..<(end - closer.count)]
    }

    /// One criterion's level, or why it is not scored. Checks run in the order listed in the type's
    /// documentation, and the first that fails is reported.
    static func outcome(for criterion: RubricCriterion, entry: Entry?, answer: EvidenceGrounding.Passage)
        -> CriterionOutcome {
        guard let entry else {
            return .notScored(.missing)
        }
        guard let level = criterion.levels.first(where: { $0.id == entry.level }) else {
            return .notScored(.levelNotInRubric)
        }
        let quote = EvidenceGrounding.normalized(entry.evidence)
        if let problem = EvidenceGrounding.problem(with: quote, in: answer) {
            return .notScored(problem)
        }
        let improvement = EvidenceGrounding.normalized(entry.improvement)
        guard !improvement.isEmpty else {
            return .notScored(.improvementEmpty)
        }
        guard improvement.count <= maximumImprovementCharacters else {
            return .notScored(.improvementTooLong)
        }
        guard !hasHiddenCharacters(improvement) else {
            return .notScored(.improvementHasHiddenCharacters)
        }
        guard !statesAScore(improvement) else {
            return .notScored(.improvementStatesScore)
        }
        return .scored(RubricScore(level: level, evidence: quote, improvement: improvement))
    }

    /// Whether `text` holds a control or format character (general categories Cc, Cf, Zl and Zp).
    /// Format characters include the bidirectional overrides and isolates, which would reorder the
    /// text the page shows, and invisible ones such as U+200B and U+FEFF. Joiners (U+200C, U+200D)
    /// are format characters too, so an improvement with an emoji sequence is refused as well.
    ///
    /// `outcome` calls it on the normalised improvement, so two kinds never reach it from a reply:
    /// line and paragraph separators (Zl, Zp), which are whitespace and already collapsed, and a mark
    /// or joiner that follows whitespace in the same character, which `EvidenceGrounding.normalized`
    /// drops with the whitespace. Neither is shown. The check still covers them for any other caller.
    static func hasHiddenCharacters(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator:
                return true
            default:
                return false
            }
        }
    }

    /// Whether an improvement states a score, which the page does not show (provisional, with the
    /// owner's decision on numbers). A heuristic that fails safe, as "Not scored":
    /// - a mark out of 5, 10 or 100, in digits or words, such as "3/5", "7/10", "4 out of 5" or
    ///   "four out of five", unless "of" follows, as in "1/10 of the traffic";
    /// - one of the words score, scored, scores, scoring, rating, rated, grade, graded, grades or
    ///   level, then a number from 1 to 99, decimals included, or a number word from one to ten,
    ///   directly or after ":" or "=" and up to two of "of", "is", "at", "to", "as", "a" and "an",
    ///   such as "score: 4", "rated as a 2", "a rating of 4.5", "raise the level to 3" or "a score of
    ///   three";
    /// - a letter grade, a capital A to F with an optional "+" or "-", after any of those words except
    ///   level, in the same way, such as "grade: B+" or "rated as a C", or after "a", "an" or "the"
    ///   and before grade, score or rating, such as "an A grade";
    /// - a star (U+2605, U+2606 or U+2B50) anywhere.
    ///
    /// Other numbers are kept: "a rate limit of 100", "24/7", "a 50/50 split", "TLS 1.3", "an F1 score
    /// of 0.82" (below 1), "a credit score of 600" (three digits) and "A score threshold" (no article
    /// before the letter). Known false alarms: "level 2 support" reads as a level, "two out of five
    /// replicas" as a mark, and "the scores of A and B" as a letter grade.
    static func statesAScore(_ text: String) -> Bool {
        // Multi-line literals ignore their whitespace.
        let mark = #/
            \b (?: \d+ (?: \. \d+ )? | one | two | three | four | five | six | seven | eight | nine | ten )
            \s* (?: \/ | out \s+ of ) \s* (?: 5 | 10 | 100 | five | ten | (?: a \s+ | one \s+ )? hundred )
            \b (?! \s* of \b )
            /#
        let scoreWord = #/
            \b (?: score[ds]? | scoring | rating | rated | grade[ds]? | level ) \b
            [\s:=]* (?: (?: of | is | at | to | as | an? ) \s+ ){0,2}
            (?: [1-9] \d? (?: \. \d+ )? | one | two | three | four | five | six | seven | eight | nine | ten ) \b
            /#
        // The letter is matched case-sensitively, so the article "a" is never read as a grade.
        let gradeAfter = #/
            (?i: \b (?: score[ds]? | scoring | rating | rated | grade[ds]? ) \b
            [\s:=]* (?: (?: of | is | at | to | as | an? ) \s+ ){0,2} )
            [A-F] [+\-]? (?! [A-Za-z0-9+\-] )
            /#
        let gradeBefore = #/
            (?i: \b (?: an? | the ) \s+ ) [A-F] [+\-]? \s+ (?i: grade | score | rating ) \b
            /#
        let stars: Set<Unicode.Scalar> = ["\u{2605}", "\u{2606}", "\u{2B50}"]
        return text.contains(mark.ignoresCase()) || text.contains(scoreWord.ignoresCase())
            || text.contains(gradeAfter) || text.contains(gradeBefore)
            || text.unicodeScalars.contains(where: stars.contains)
    }
}

/// A strict JSON reader for the reply (RFC 8259). It reads one value and keeps the order of an
/// object's fields. Unlike JSONSerialization it rejects a field name repeated in one object, which
/// would otherwise keep only one of the two values, and it limits nesting. Numbers, true, false and
/// null are recognised only so that they can be rejected as "not text" by name.
enum StrictJSON {
    indirect enum Value: Equatable {
        case object([Member])
        case array([Value])
        case string(String)
        case number
        case boolean
        case null
    }

    struct Member: Equatable {
        let key: String
        let value: Value
    }

    /// The reply's object is depth 1, its list depth 2, an item depth 3, and a value inside an item
    /// depth 4. A list or object at depth 4 is read so that it can be named as "not text".
    static let maximumDepth = 4

    static func isWhitespace(_ scalar: Unicode.Scalar) -> Bool {
        scalar == " " || scalar == "\t" || scalar == "\n" || scalar == "\r"
    }

    /// The one value in `scalars`, with nothing but whitespace around it.
    static func parse(_ scalars: ArraySlice<Unicode.Scalar>) throws -> Value {
        var reader = Reader(scalars: Array(scalars))
        let value = try reader.value(depth: 0)
        reader.skipWhitespace()
        guard reader.atEnd else {
            throw RubricOutputProblem.textAfterObject
        }
        return value
    }

    private struct Reader {
        let scalars: [Unicode.Scalar]
        var index = 0

        var atEnd: Bool {
            index >= scalars.count
        }

        mutating func skipWhitespace() {
            while !atEnd && StrictJSON.isWhitespace(scalars[index]) {
                index += 1
            }
        }

        mutating func value(depth: Int) throws -> Value {
            skipWhitespace()
            guard !atEnd else {
                throw RubricOutputProblem.invalidJSON
            }
            switch scalars[index] {
            case "{":
                return try object(depth: depth + 1)
            case "[":
                return try array(depth: depth + 1)
            case "\"":
                return .string(try string())
            case "t":
                try literal("true")
                return .boolean
            case "f":
                try literal("false")
                return .boolean
            case "n":
                try literal("null")
                return .null
            case "-", "0"..."9":
                try number()
                return .number
            default:
                throw RubricOutputProblem.invalidJSON
            }
        }

        private mutating func object(depth: Int) throws -> Value {
            guard depth <= StrictJSON.maximumDepth else {
                throw RubricOutputProblem.tooDeep
            }
            index += 1
            var members: [Member] = []
            var keys: Set<String> = []
            skipWhitespace()
            if !atEnd && scalars[index] == "}" {
                index += 1
                return .object(members)
            }
            while true {
                skipWhitespace()
                guard !atEnd, scalars[index] == "\"" else {
                    throw RubricOutputProblem.invalidJSON
                }
                let key = try string()
                guard keys.insert(key).inserted else {
                    throw RubricOutputProblem.duplicateKey(key)
                }
                skipWhitespace()
                guard !atEnd, scalars[index] == ":" else {
                    throw RubricOutputProblem.invalidJSON
                }
                index += 1
                members.append(Member(key: key, value: try value(depth: depth)))
                skipWhitespace()
                guard !atEnd else {
                    throw RubricOutputProblem.invalidJSON
                }
                if scalars[index] == "," {
                    index += 1
                    continue
                }
                guard scalars[index] == "}" else {
                    throw RubricOutputProblem.invalidJSON
                }
                index += 1
                return .object(members)
            }
        }

        private mutating func array(depth: Int) throws -> Value {
            guard depth <= StrictJSON.maximumDepth else {
                throw RubricOutputProblem.tooDeep
            }
            index += 1
            var items: [Value] = []
            skipWhitespace()
            if !atEnd && scalars[index] == "]" {
                index += 1
                return .array(items)
            }
            while true {
                items.append(try value(depth: depth))
                skipWhitespace()
                guard !atEnd else {
                    throw RubricOutputProblem.invalidJSON
                }
                if scalars[index] == "," {
                    index += 1
                    continue
                }
                guard scalars[index] == "]" else {
                    throw RubricOutputProblem.invalidJSON
                }
                index += 1
                return .array(items)
            }
        }

        /// A string token: unescaped control characters, unknown escapes and unpaired surrogates are
        /// rejected.
        private mutating func string() throws -> String {
            index += 1
            var result = String.UnicodeScalarView()
            while true {
                guard !atEnd else {
                    throw RubricOutputProblem.invalidJSON
                }
                let scalar = scalars[index]
                index += 1
                switch scalar {
                case "\"":
                    return String(result)
                case "\\":
                    result.append(try escape())
                default:
                    guard scalar.value >= 0x20 else {
                        throw RubricOutputProblem.invalidJSON
                    }
                    result.append(scalar)
                }
            }
        }

        private mutating func escape() throws -> Unicode.Scalar {
            guard !atEnd else {
                throw RubricOutputProblem.invalidJSON
            }
            let marker = scalars[index]
            index += 1
            switch marker {
            case "\"", "\\", "/":
                return marker
            case "b":
                return "\u{08}"
            case "f":
                return "\u{0C}"
            case "n":
                return "\n"
            case "r":
                return "\r"
            case "t":
                return "\t"
            case "u":
                let unit = try hexUnit()
                if (0xDC00...0xDFFF).contains(unit) {
                    throw RubricOutputProblem.invalidJSON
                }
                if (0xD800...0xDBFF).contains(unit) {
                    guard index + 1 < scalars.count, scalars[index] == "\\", scalars[index + 1] == "u" else {
                        throw RubricOutputProblem.invalidJSON
                    }
                    index += 2
                    let low = try hexUnit()
                    guard (0xDC00...0xDFFF).contains(low) else {
                        throw RubricOutputProblem.invalidJSON
                    }
                    let combined = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00)
                    guard let scalar = Unicode.Scalar(combined) else {
                        throw RubricOutputProblem.invalidJSON
                    }
                    return scalar
                }
                guard let scalar = Unicode.Scalar(unit) else {
                    throw RubricOutputProblem.invalidJSON
                }
                return scalar
            default:
                throw RubricOutputProblem.invalidJSON
            }
        }

        private mutating func hexUnit() throws -> UInt32 {
            guard index + 4 <= scalars.count else {
                throw RubricOutputProblem.invalidJSON
            }
            var unit: UInt32 = 0
            for _ in 0..<4 {
                guard let digit = Self.hexValue(scalars[index]) else {
                    throw RubricOutputProblem.invalidJSON
                }
                unit = unit * 16 + digit
                index += 1
            }
            return unit
        }

        private static func hexValue(_ scalar: Unicode.Scalar) -> UInt32? {
            switch scalar {
            case "0"..."9":
                return scalar.value - 48
            case "a"..."f":
                return scalar.value - 87
            case "A"..."F":
                return scalar.value - 55
            default:
                return nil
            }
        }

        private mutating func literal(_ word: String) throws {
            for expected in word.unicodeScalars {
                guard !atEnd, scalars[index] == expected else {
                    throw RubricOutputProblem.invalidJSON
                }
                index += 1
            }
        }

        /// A number token by RFC 8259's grammar: an optional minus, an integer without leading zeros,
        /// an optional fraction and an optional exponent.
        private mutating func number() throws {
            if !atEnd && scalars[index] == "-" {
                index += 1
            }
            guard !atEnd else {
                throw RubricOutputProblem.invalidJSON
            }
            if scalars[index] == "0" {
                index += 1
            } else if ("1"..."9").contains(scalars[index]) {
                skipDigits()
            } else {
                throw RubricOutputProblem.invalidJSON
            }
            if !atEnd && scalars[index] == "." {
                index += 1
                try requireDigits()
            }
            if !atEnd && (scalars[index] == "e" || scalars[index] == "E") {
                index += 1
                if !atEnd && (scalars[index] == "+" || scalars[index] == "-") {
                    index += 1
                }
                try requireDigits()
            }
        }

        private mutating func requireDigits() throws {
            guard !atEnd, ("0"..."9").contains(scalars[index]) else {
                throw RubricOutputProblem.invalidJSON
            }
            skipDigits()
        }

        private mutating func skipDigits() {
            while !atEnd && ("0"..."9").contains(scalars[index]) {
                index += 1
            }
        }
    }
}
