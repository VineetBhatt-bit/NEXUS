// Copyright (c) 2026 Vineet Bhatt
// The item checks of TEMPLATE_FORMAT.md, "Item checks". Every shape here is written from Appendix A's definitions,
// never from the redaction code, so a change to the code cannot change the corpus.

import Foundation

/// The seven item checks, in the order they run.
enum ItemCheck: Int, CaseIterable, Comparable {
    case fourCharacter = 1
    case exampleLine = 2
    case contextValue = 3
    case category = 4
    case spanEdge = 5
    case normalForm = 6
    case noRepeat = 7

    static func < (left: ItemCheck, right: ItemCheck) -> Bool {
        left.rawValue < right.rawValue
    }

    var name: String {
        switch self {
        case .fourCharacter:
            return "1 four-character rule"
        case .exampleLine:
            return "2 example lines"
        case .contextValue:
            return "3 context values"
        case .category:
            return "4 category checks"
        case .spanEdge:
            return "5 span edges"
        case .normalForm:
            return "6 NFC"
        case .noRepeat:
            return "7 no repeats"
        }
    }
}

enum ItemChecks {
    /// The first check the item fails, in the order listed, or nil. Item check 7 (no repeats) needs the items made
    /// before, so the generator runs it.
    static func firstFailure(_ item: GeneratedItem, template: Template) -> ItemCheck? {
        if !passesFourCharacterRule(item) {
            return .fourCharacter
        }
        if !passesExampleLines(item, templateCategory: template.category) {
            return .exampleLine
        }
        if !passesContextValues(item) {
            return .contextValue
        }
        if !passesCategoryChecks(item, templateCategory: template.category) {
            return .category
        }
        if !passesSpanEdges(item) {
            return .spanEdge
        }
        if !isNFC(item) {
            return .normalForm
        }
        return nil
    }

    // MARK: - 1. The 4-character rule

    static func passesFourCharacterRule(_ item: GeneratedItem) -> Bool {
        let mask = Array("[redacted]".unicodeScalars)
        for span in item.spans {
            let value = item.scalars[span.start..<span.end].filter { $0 != "\n" }
            let size = min(4, value.count)
            guard size > 0 else {
                continue
            }
            let runs = Set(windows(Array(value), size: size).map { $0.map(\.value) })
            let before = item.scalars[..<span.start].filter { $0 != "\n" }
            let after = item.scalars[span.end...].filter { $0 != "\n" }
            for side in [Array(before), Array(after)] {
                if windows(side, size: size).contains(where: { runs.contains($0.map(\.value)) }) {
                    return false
                }
            }
            let lowerRuns = Set(runs.map { $0.map(asciiLower) })
            if windows(mask, size: size).contains(where: { lowerRuns.contains($0.map(\.value)) }) {
                return false
            }
        }
        return true
    }

    private static func windows(_ scalars: [Unicode.Scalar], size: Int) -> [ArraySlice<Unicode.Scalar>] {
        guard scalars.count >= size else {
            return []
        }
        return (0...(scalars.count - size)).map { scalars[$0..<$0 + size] }
    }

    private static func asciiLower(_ value: UInt32) -> UInt32 {
        (65...90).contains(value) ? value + 32 : value
    }

    // MARK: - 2. Example lines

    /// Categories whose secret spans must not touch an example line.
    static func mustAvoidExampleLines(_ category: String) -> Bool {
        if category == "GAP-ASSIGN-EXAMPLE-LINE" {
            return false
        }
        let prefixes = ["PII-PHONE-", "GAP-EMAIL-", "GAP-PHONE-", "ASSIGN-", "GAP-ASSIGN-"]
        let named = [
            "PII-EMAIL", "GAP-OCR-DIGIT-NAME", "GAP-OCR-SPLIT-NAME", "GAP-WEAK-PLAINWORD", "GAP-DATALINE-CAPITALISED"
        ]
        return named.contains(category) || prefixes.contains { category.hasPrefix($0) }
    }

    /// True when a line, after leading spaces and tabs, starts with an example prefix, ignoring case.
    static func isExampleLine(_ line: ArraySlice<Unicode.Scalar>) -> Bool {
        let trimmed = line.drop { $0 == " " || $0 == "\t" }.map { asciiLower($0.value) }
        let prefixes = ["input:", "output:", "example", "explanation:"].map { $0.unicodeScalars.map(\.value) }
        return prefixes.contains { trimmed.starts(with: $0) }
    }

    /// Each line's range of scalar offsets, the line break excluded.
    static func lineRanges(_ scalars: [Unicode.Scalar]) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        var start = 0
        for (index, scalar) in scalars.enumerated() where scalar == "\n" {
            ranges.append(start..<index)
            start = index + 1
        }
        ranges.append(start..<scalars.count)
        return ranges
    }

    static func passesExampleLines(_ item: GeneratedItem, templateCategory: String) -> Bool {
        let lines = lineRanges(item.scalars)
        // The two POL categories are judged by template, since their spans are untagged or tagged PII-PHONE-*;
        // a GAP-ASSIGN-EXAMPLE-LINE span is judged by its own category, tagged or not.
        let policyOnExample = ["POL-EXAMPLE-EMAIL", "POL-EXAMPLE-PHONE"].contains(templateCategory)
        for span in item.spans {
            if policyOnExample || span.category == "GAP-ASSIGN-EXAMPLE-LINE" {
                guard let line = lines.first(where: { $0.contains(span.start) || $0.upperBound == span.start }),
                      isExampleLine(item.scalars[line]) else {
                    return false
                }
            }
            guard span.kind == .secret, mustAvoidExampleLines(span.category) else {
                continue
            }
            let touched = lines.filter { $0.lowerBound < span.end && span.start <= $0.upperBound }
            if touched.contains(where: { isExampleLine(item.scalars[$0]) }) {
                return false
            }
        }
        return true
    }

    // MARK: - 3. Context values

    /// The categories whose spans hold context values (item check 3).
    static func holdsContextValue(_ category: String) -> Bool {
        if category.hasPrefix("CRED-") || category.hasPrefix("ASSIGN-") || category == "TOK-BEARER" {
            return true
        }
        guard category.hasPrefix("GAP-") else {
            return false
        }
        let excludedPrefixes = ["GAP-PHONE-", "GAP-EMAIL-", "GAP-ID-", "GAP-TOK-", "GAP-WEBHOOK-", "GAP-PEM-"]
        let excluded = [
            "GAP-JWT-UNSECURED", "GAP-JWE", "GAP-BEARER-PLAIN", "GAP-AADHAAR-UNGROUPED", "GAP-UPI-NAMED",
            "GAP-CARD-19-GROUPED"
        ]
        return !excluded.contains(category) && !excludedPrefixes.contains { category.hasPrefix($0) }
    }

    static func passesContextValues(_ item: GeneratedItem) -> Bool {
        for span in item.spans where holdsContextValue(span.category) {
            let value = item.text(of: span)
            if !isContextValueAllowed(value, category: span.category) {
                return false
            }
        }
        return true
    }

    static let tokenMarkers = [
        "ghp_", "gho_", "ghu_", "ghs_", "ghr_", "github_pat_", "sk-", "sk_live_", "sk_test_", "rk_live_", "rk_test_",
        "gsk_", "hf_", "glpat-", "AIza", "npm_", "pypi-", "SG.", "hvs.", "hvb.", "ya29.", "GOCSPX-", "AKIA", "ASIA",
        "xox", "eyJ", "hooks.slack.com", "discord.com/api", "discordapp.com/api"
    ]

    static func isContextValueAllowed(_ value: String, category: String) -> Bool {
        if containsTokenMarker(value) || hasLongDigitRun(value) || hasIbanShape(value) || hasEmailShape(value) {
            return false
        }
        let referenceOrPlaceholder = isReference(value) || isPlaceholder(value)
        return category == "GAP-ASSIGN-REFERENCE-LOOKALIKE" ? referenceOrPlaceholder : !referenceOrPlaceholder
    }

    /// 3.1: a token marker, case as written; `wa.me/` in any case; `bot` followed by a digit.
    static func containsTokenMarker(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        for marker in tokenMarkers where contains(scalars, Array(marker.unicodeScalars)) {
            return true
        }
        let lowered = scalars.map { Unicode.Scalar(asciiLower($0.value)) ?? $0 }
        if contains(lowered, Array("wa.me/".unicodeScalars)) {
            return true
        }
        return botFollowedByDigit(scalars)
    }

    private static func botFollowedByDigit(_ scalars: [Unicode.Scalar]) -> Bool {
        let bot = Array("bot".unicodeScalars)
        guard scalars.count > 3 else {
            return false
        }
        return (0..<(scalars.count - 3)).contains { Array(scalars[$0..<$0 + 3]) == bot && isDigit(scalars[$0 + 3]) }
    }

    static func contains(_ scalars: [Unicode.Scalar], _ part: [Unicode.Scalar]) -> Bool {
        guard !part.isEmpty, scalars.count >= part.count else {
            return false
        }
        return (0...(scalars.count - part.count)).contains { Array(scalars[$0..<$0 + part.count]) == part }
    }

    /// 3.2: 8 or more digits joined only by spaces, `-`, `.`, `(`, `)` or `+`, with no letter or `_` directly before
    /// the first digit or after the last.
    static func hasLongDigitRun(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        let joiners: Set<Unicode.Scalar> = [" ", "-", ".", "(", ")", "+"]
        var index = 0
        while index < scalars.count {
            guard isDigit(scalars[index]) else {
                index += 1
                continue
            }
            // A maximal run: groups of contiguous digits linked only by joiners. A shorter run may start at any
            // group's first digit and end at any group's last, where a joiner gives it a boundary.
            var groups: [(first: Int, last: Int)] = []
            var cursor = index
            while cursor < scalars.count {
                if isDigit(scalars[cursor]) {
                    let groupStart = cursor
                    while cursor < scalars.count && isDigit(scalars[cursor]) {
                        cursor += 1
                    }
                    groups.append((groupStart, cursor - 1))
                } else if joiners.contains(scalars[cursor]) {
                    var lookahead = cursor
                    while lookahead < scalars.count && joiners.contains(scalars[lookahead]) {
                        lookahead += 1
                    }
                    guard lookahead < scalars.count, isDigit(scalars[lookahead]) else {
                        break
                    }
                    cursor = lookahead
                } else {
                    break
                }
            }
            let runFirst = groups[0].first
            let runLast = groups[groups.count - 1].last
            let openBefore = !isLetterOrUnderscore(runFirst > 0 ? scalars[runFirst - 1] : nil)
            let openAfter = !isLetterOrUnderscore(runLast + 1 < scalars.count ? scalars[runLast + 1] : nil)
            // The widest allowed sub-run holds the most digits.
            let firstGroup = openBefore ? 0 : 1
            let lastGroup = openAfter ? groups.count - 1 : groups.count - 2
            if firstGroup <= lastGroup {
                let digits = groups[firstGroup...lastGroup].reduce(0) { $0 + $1.last - $1.first + 1 }
                if digits >= 8 {
                    return true
                }
            }
            index = runLast + 1
        }
        return false
    }

    /// 3.3: 2 upper-case letters, 2 digits, then 11 to 30 upper-case letters or digits, optionally in groups joined
    /// by single spaces, with no letter, digit or `_` directly before or after.
    static func hasIbanShape(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        guard scalars.count >= 15 else {
            return false
        }
        for start in 0...(scalars.count - 4) {
            if start > 0 && isWordScalar(scalars[start - 1]) {
                continue
            }
            guard isUpper(scalars[start]), isUpper(scalars[start + 1]),
                  isDigit(scalars[start + 2]), isDigit(scalars[start + 3]) else {
                continue
            }
            // Every point where the shape could end is tried, not only the longest extension.
            var cursor = start + 4
            var count = 0
            while cursor < scalars.count && count < 30 {
                if isUpper(scalars[cursor]) || isDigit(scalars[cursor]) {
                    count += 1
                    cursor += 1
                    let after = cursor < scalars.count ? scalars[cursor] : nil
                    if count >= 11 && !(after.map(isWordScalar) ?? false) {
                        return true
                    }
                } else if scalars[cursor] == " ", cursor + 1 < scalars.count,
                          isUpper(scalars[cursor + 1]) || isDigit(scalars[cursor + 1]) {
                    cursor += 1
                } else {
                    break
                }
            }
        }
        return false
    }

    /// 3.4: an email shape: a letter, digit or `_`; then letters, digits or `. _ % + -`; up to 2 spaces or tabs,
    /// `@`, up to 2 spaces or tabs; then dot-separated labels of letters, digits and `-`; then `.` and 2 or more
    /// letters. A linear scan around each `@`, so a long value costs no more than its length.
    static func hasEmailShape(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        for (at, scalar) in scalars.enumerated() where scalar == "@" {
            if hasEmailLocalPart(scalars, before: at) && hasEmailDomain(scalars, after: at) {
                return true
            }
        }
        return false
    }

    private static func isBlank(_ scalar: Unicode.Scalar) -> Bool {
        scalar == " " || scalar == "\t"
    }

    /// Before the `@`: all the spaces and tabs there, at most 2, and directly before them a run of local-part
    /// scalars that holds a letter, digit or `_`, where the shape can start.
    private static func hasEmailLocalPart(_ scalars: [Unicode.Scalar], before at: Int) -> Bool {
        let localPunctuation: Set<Unicode.Scalar> = [".", "%", "+", "-"]
        var index = at - 1
        var blanks = 0
        while index >= 0 && isBlank(scalars[index]) {
            blanks += 1
            index -= 1
        }
        guard blanks <= 2 else {
            return false
        }
        while index >= 0 && (isWordScalar(scalars[index]) || localPunctuation.contains(scalars[index])) {
            if isWordScalar(scalars[index]) {
                return true
            }
            index -= 1
        }
        return false
    }

    /// After the `@`: all the spaces and tabs there, at most 2, then one or more non-empty labels each followed by
    /// `.`, and after one of those dots 2 letters.
    private static func hasEmailDomain(_ scalars: [Unicode.Scalar], after at: Int) -> Bool {
        var index = at + 1
        var blanks = 0
        while index < scalars.count && isBlank(scalars[index]) {
            blanks += 1
            index += 1
        }
        guard blanks <= 2 else {
            return false
        }
        func isLabelScalar(_ scalar: Unicode.Scalar) -> Bool {
            isLetter(scalar) || isDigit(scalar) || scalar == "-"
        }
        while true {
            let labelStart = index
            while index < scalars.count && isLabelScalar(scalars[index]) {
                index += 1
            }
            guard index > labelStart, index < scalars.count, scalars[index] == "." else {
                return false
            }
            index += 1
            if index + 1 < scalars.count && isLetter(scalars[index]) && isLetter(scalars[index + 1]) {
                return true
            }
        }
    }

    /// Appendix A's R: a reference.
    static func isReference(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        if value == "?" {
            return true
        }
        for part in ["${", "$(", "{{", "\\(", "{}"] where contains(scalars, Array(part.unicodeScalars)) {
            return true
        }
        if value.contains(#/\{(?:[0-9]+|[A-Za-z_][A-Za-z0-9_]*)\}/#.matchingSemantics(.unicodeScalar)) {
            return true
        }
        if scalars.count >= 2, ["$", "@", ":"].contains(scalars[0]), isWordScalar(scalars[1]) {
            return true
        }
        if scalars.count >= 2, scalars[0] == "%", isLetter(scalars[1]) || scalars[1] == "(" {
            return true
        }
        return false
    }

    /// Appendix A's P: a placeholder.
    static func isPlaceholder(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        if scalars.first == "<" && scalars.last == ">" && scalars.count >= 2 {
            return true
        }
        if contains(scalars, Array("...".unicodeScalars)) || scalars.contains("\u{2026}") {
            return true
        }
        if scalars.count >= 3 && (scalars.allSatisfy { $0 == "x" || $0 == "X" } || scalars.allSatisfy { $0 == "*" }) {
            return true
        }
        let lowered = String(String.UnicodeScalarView(scalars.map { Unicode.Scalar(asciiLower($0.value)) ?? $0 }))
        let words = [
            "changeme", "change_me", "change-me", "placeholder", "todo", "[redacted]", "token", "jwt", "apikey",
            "api_key", "accesstoken", "access_token"
        ]
        if words.contains(where: { Array($0.unicodeScalars) == Array(lowered.unicodeScalars) }) {
            return true
        }
        let upperName = #/(?:MY_|YOUR_)?[A-Z0-9_]*(?:TOKEN|KEY|SECRET|JWT|PASSWORD)[A-Z0-9_]*/#
        if value.wholeMatch(of: upperName.matchingSemantics(.unicodeScalar)) != nil {
            return true
        }
        let lowerScalars = Array(lowered.unicodeScalars)
        if lowerScalars.starts(with: Array("your".unicodeScalars)) {
            let next = lowerScalars.count > 4 ? lowerScalars[4] : nil
            return next == nil || ["-", "_", " ", "<"].contains(next)
        }
        return false
    }

    // MARK: - 4. Category checks

    static func passesCategoryChecks(_ item: GeneratedItem, templateCategory: String) -> Bool {
        if templateCategory.hasPrefix("ORD-") {
            if cardRows(item.scalars).contains(where: Checksums.isPaymentCard) {
                return false
            }
        }
        if templateCategory == "POL-CARD-ROW-LIKE" {
            for span in item.spans {
                // The span is exactly one card row of the item: its digits and separators and nothing else, with
                // no digit directly before or after it in the item.
                let digitBefore = span.start > 0 && isDigit(item.scalars[span.start - 1])
                let digitAfter = span.end < item.scalars.count && isDigit(item.scalars[span.end])
                guard !digitBefore, !digitAfter, let row = exactCardRow(Array(item.scalars[span.start..<span.end])),
                      Checksums.isPaymentCard(row) else {
                    return false
                }
            }
        }
        let categories = Set(item.spans.map(\.category))
        let text = item.scalars
        let cardCategories: Set<String> = ["PII-CARD-4X4", "PII-CARD-4-6-X", "PII-CARD-PLAIN"]
        if !categories.isDisjoint(with: cardCategories) && Labels.hasCardLabel(text) {
            return false
        }
        if !categories.isDisjoint(with: Labels.unlabelledPhoneCategories) && Labels.hasPhoneLabel(text) {
            return false
        }
        let aadhaarCategories: Set<String> = ["PII-AADHAAR", "GAP-AADHAAR-UNGROUPED"]
        if !categories.isDisjoint(with: aadhaarCategories) && Labels.hasAadhaarLabel(text) {
            return false
        }
        for span in item.spans where span.category == "TOK-BEARER" && !isHiddenBearerValue(item.text(of: span)) {
            return false
        }
        for span in item.spans where span.category == "GAP-BEARER-PLAIN" && !isPlainBearerValue(item.text(of: span)) {
            return false
        }
        return true
    }

    /// Every card row: four groups of 4 digits joined by one repeated separator (one space, two spaces or `-`),
    /// with no digit directly before or after it.
    static func cardRows(_ scalars: [Unicode.Scalar]) -> [[Int]] {
        var rows: [[Int]] = []
        let separators: [[Unicode.Scalar]] = [[" ", " "], [" "], ["-"]]
        var start = 0
        while start < scalars.count {
            defer {
                start += 1
            }
            guard isDigit(scalars[start]), start == 0 || !isDigit(scalars[start - 1]) else {
                continue
            }
            for separator in separators {
                if let row = cardRow(scalars, at: start, separator: separator) {
                    rows.append(row)
                    break
                }
            }
        }
        return rows
    }

    /// The digits, when `scalars` is exactly one card row and nothing else.
    static func exactCardRow(_ scalars: [Unicode.Scalar]) -> [Int]? {
        for separator in [[" ", " "], [" "], ["-"]] as [[Unicode.Scalar]] {
            if let row = cardRow(scalars, at: 0, separator: separator), scalars.count == 16 + 3 * separator.count {
                return row
            }
        }
        return nil
    }

    private static func cardRow(_ scalars: [Unicode.Scalar], at start: Int, separator: [Unicode.Scalar]) -> [Int]? {
        var cursor = start
        var digits: [Int] = []
        for group in 0..<4 {
            if group > 0 {
                guard cursor + separator.count <= scalars.count,
                      Array(scalars[cursor..<cursor + separator.count]) == separator else {
                    return nil
                }
                cursor += separator.count
            }
            for _ in 0..<4 {
                guard cursor < scalars.count, isDigit(scalars[cursor]) else {
                    return nil
                }
                digits.append(Int(scalars[cursor].value - 48))
                cursor += 1
            }
        }
        if cursor < scalars.count && isDigit(scalars[cursor]) {
            return nil
        }
        return digits
    }

    /// TOK-BEARER's hiding condition: not P, and either 12 or more hexadecimal digits with a digit and a letter, or at
    /// least 16 characters, G, and not a camel-case name (Appendix A).
    static func isHiddenBearerValue(_ value: String) -> Bool {
        guard !isPlaceholder(value) else {
            return false
        }
        let scalars = Array(value.unicodeScalars)
        let isHex = scalars.allSatisfy { isDigit($0) || ("a"..."f").contains($0) || ("A"..."F").contains($0) }
        if isHex && scalars.count >= 12 && scalars.contains(where: isDigit) && scalars.contains(where: isLetter) {
            return true
        }
        return scalars.count >= 16 && isGenerated(scalars) && !isCamelCaseName(value)
    }

    /// Appendix A's G: at least 8 characters, no whitespace, a letter, and a digit or both cases.
    static func isGenerated(_ scalars: [Unicode.Scalar]) -> Bool {
        guard scalars.count >= 8, !scalars.contains(where: { $0.properties.isWhitespace }) else {
            return false
        }
        let hasUpper = scalars.contains(where: isUpper)
        let hasLower = scalars.contains { ("a"..."z").contains($0) }
        return (hasUpper || hasLower) && (scalars.contains(where: isDigit) || (hasUpper && hasLower))
    }

    /// Appendix A's camel-case name: none of `. _ ~ + / = | % -`, at most one run of digits, and only capital-led
    /// words with 2 or more lower-case letters, runs of 2 or more capitals, and digits.
    static func isCamelCaseName(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        let punctuation: Set<Unicode.Scalar> = [".", "_", "~", "+", "/", "=", "|", "%", "-"]
        if scalars.contains(where: punctuation.contains) {
            return false
        }
        var digitRuns = 0
        var previousWasDigit = false
        for scalar in scalars {
            if isDigit(scalar) && !previousWasDigit {
                digitRuns += 1
            }
            previousWasDigit = isDigit(scalar)
        }
        guard digitRuns <= 1, !scalars.isEmpty else {
            return false
        }
        // A linear reading of "(capital-led word with 2+ lower-case letters | run of 2+ capitals | digits)+".
        // A run of capitals followed by lower-case letters gives its last capital to the word, so the capitals
        // before it must be none or at least two, and the word needs at least two lower-case letters.
        var index = 0
        while index < scalars.count {
            if isDigit(scalars[index]) {
                while index < scalars.count && isDigit(scalars[index]) {
                    index += 1
                }
                continue
            }
            guard isUpper(scalars[index]) else {
                return false
            }
            var capitals = 0
            while index < scalars.count && isUpper(scalars[index]) {
                capitals += 1
                index += 1
            }
            var lowers = 0
            while index < scalars.count && ("a"..."z").contains(scalars[index]) {
                lowers += 1
                index += 1
            }
            if lowers == 0 {
                guard capitals >= 2 else {
                    return false
                }
            } else {
                guard lowers >= 2, capitals - 1 != 1 else {
                    return false
                }
            }
        }
        return true
    }

    /// GAP-BEARER-PLAIN: only lower-case letters or only digits; a digit value is neither a 10-digit number starting
    /// with 6 to 9 nor a 13 to 19-digit number that passes the card acceptance.
    static func isPlainBearerValue(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        guard !scalars.isEmpty else {
            return false
        }
        if scalars.allSatisfy({ ("a"..."z").contains($0) }) {
            return true
        }
        guard scalars.allSatisfy(isDigit) else {
            return false
        }
        let digits = scalars.map { Int($0.value - 48) }
        if digits.count == 10 && (6...9).contains(digits[0]) {
            return false
        }
        return !((13...19).contains(digits.count) && Checksums.isPaymentCard(digits))
    }

    // PEM-PRIVATE-CUT's rule of check 4, that the item ends with the span's `⟧`, is checked on the template
    // (TemplateRules.checkCutPem, rule pemCutEnd), because no class can add text after the span.

    // MARK: - 5. Span edges

    static func passesSpanEdges(_ item: GeneratedItem) -> Bool {
        for span in item.spans where span.end < item.scalars.count {
            let next = item.scalars[span.end]
            if isWordScalar(next) || next == "-" {
                return false
            }
        }
        for token in item.tokenValues where token.lowerBound > 0 {
            let previous = item.scalars[token.lowerBound - 1]
            if isWordScalar(previous) || previous == "-" || previous == "." {
                return false
            }
        }
        return true
    }

    // MARK: - 6. NFC

    static func isNFC(_ item: GeneratedItem) -> Bool {
        let text = item.text
        return Array(text.precomposedStringWithCanonicalMapping.unicodeScalars) == item.scalars
    }

    // MARK: - Scalar classes (ASCII, as Appendix A's "letter" and "digit")

    static func isDigit(_ scalar: Unicode.Scalar) -> Bool {
        ("0"..."9").contains(scalar)
    }

    static func isUpper(_ scalar: Unicode.Scalar) -> Bool {
        ("A"..."Z").contains(scalar)
    }

    static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        isUpper(scalar) || ("a"..."z").contains(scalar)
    }

    /// A word character: a letter, a digit or `_`.
    static func isWordScalar(_ scalar: Unicode.Scalar) -> Bool {
        isLetter(scalar) || isDigit(scalar) || scalar == "_"
    }

    private static func isLetterOrUnderscore(_ scalar: Unicode.Scalar?) -> Bool {
        guard let scalar else {
            return false
        }
        return isLetter(scalar) || scalar == "_"
    }
}
