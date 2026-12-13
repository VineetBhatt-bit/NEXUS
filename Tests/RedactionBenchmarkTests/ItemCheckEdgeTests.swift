// Copyright (c) 2026 Vineet Bhatt
// Boundary and wiring tests of the item checks (TEMPLATE_FORMAT.md, "Item checks"). Every expected value here is
// read from TEMPLATE_FORMAT.md and Appendix A, never from the generator's code. Items are written with ⟦ ⟧ around
// their spans; no real secret appears here.

import XCTest

/// An item from marked text: each span takes the next category, and `kind` applies to every span.
func markedItem(_ marked: String, _ categories: [String], kind: GeneratedSpan.Kind = .secret) -> GeneratedItem {
    var scalars: [Unicode.Scalar] = []
    var spans: [GeneratedSpan] = []
    var start = 0
    var next = 0
    for scalar in marked.unicodeScalars {
        if scalar == "\u{27E6}" {
            start = scalars.count
        } else if scalar == "\u{27E7}" {
            spans.append(GeneratedSpan(start: start, end: scalars.count, kind: kind, category: categories[next]))
            next += 1
        } else {
            scalars.append(scalar)
        }
    }
    return GeneratedItem(scalars: scalars, spans: spans, tokenValues: [])
}

final class ItemCheckEdgeTests: XCTestCase {
    private typealias T = TemplateTestSupport

    private func allowed(_ value: String, _ category: String = "ASSIGN-ENV-STRONG") -> Bool {
        ItemChecks.isContextValueAllowed(value, category: category)
    }

    private func categoryChecks(_ marked: String, _ category: String, kind: GeneratedSpan.Kind = .secret) -> Bool {
        ItemChecks.passesCategoryChecks(markedItem(marked, [category], kind: kind), templateCategory: category)
    }

    // MARK: - Check order (T20)

    func testAnAttemptIsCountedUnderTheFirstCheckItFails() throws {
        func template(_ category: String, row: String? = nil) throws -> Template {
            let file = T.read([T.line(category, "x ⟦abc{G:8}⟧", row: row)])
            return try XCTUnwrap(file.templates.first, file.errors.description)
        }
        let assign = try template("ASSIGN-ENV-STRONG")
        // Fails check 1 (the context holds "abcd") and check 3 (a token marker).
        let oneAndThree = markedItem("abcd ⟦abcd ghp_x⟧", ["ASSIGN-ENV-STRONG"])
        XCTAssertEqual(ItemChecks.firstFailure(oneAndThree, template: assign), .fourCharacter)
        XCTAssertEqual(ItemChecks.firstFailure(markedItem("x ⟦ghp_abcdefgh⟧", ["ASSIGN-ENV-STRONG"]), template: assign),
                       .contextValue)
        // NFC only.
        let decomposed = markedItem("x ⟦cafe\u{301}x1⟧", ["ASSIGN-ENV-STRONG"])
        XCTAssertEqual(ItemChecks.firstFailure(decomposed, template: assign), .normalForm)
        // A placeholder value fails check 3 before TOK-BEARER's check 4.
        let bearer = try template("TOK-BEARER", row: "bare")
        let placeholder = markedItem("Bearer ⟦<token>⟧", ["TOK-BEARER"])
        XCTAssertEqual(ItemChecks.firstFailure(placeholder, template: bearer), .contextValue)
        let card = try template("PII-CARD-4X4")
        XCTAssertEqual(ItemChecks.firstFailure(markedItem("card ⟦4111 1111 1111 1111⟧", ["PII-CARD-4X4"]),
                                               template: card), .category)
        let github = try template("TOK-GITHUB-CLASSIC", row: "bare")
        XCTAssertEqual(ItemChecks.firstFailure(markedItem("ghp_⟦abc⟧x", ["TOK-GITHUB-CLASSIC"]), template: github),
                       .spanEdge)
        XCTAssertNil(ItemChecks.firstFailure(markedItem("ghp_⟦abc⟧ x", ["TOK-GITHUB-CLASSIC"]), template: github))
    }

    // MARK: - 1. The 4-character rule (T11)

    func testTheFourCharacterRuleAtItsEdges() {
        func passes(_ marked: String, _ category: String = "ASSIGN-ENV-STRONG") -> Bool {
            ItemChecks.passesFourCharacterRule(markedItem(marked, [category]))
        }
        // The context comparison is case-sensitive; only the mask string ignores case.
        XCTAssertTrue(passes("abcd ⟦ABCD1234⟧"))
        // A short span is compared whole against the mask string, brackets included.
        XCTAssertFalse(passes("⟦ed⟧"))
        XCTAssertFalse(passes("⟦[red⟧"))
        XCTAssertFalse(passes("⟦ted]⟧"))
        XCTAssertFalse(passes("⟦RED⟧"))
        XCTAssertTrue(passes("⟦rex⟧"))
        // Spaces and tabs count as scalars, on both sides.
        XCTAssertFalse(passes("x a b ⟦a b ⟧ y"))
        XCTAssertFalse(passes("ab\tcd ⟦xab\tcz⟧"))
        XCTAssertFalse(passes("⟦xab\tcz⟧ ab\tcd"))
        XCTAssertTrue(passes("ab cd ⟦xab\tcz⟧"))
        // A collision across a line break of the context, after the span.
        XCTAssertFalse(passes("⟦wxabcdyz⟧ ab\ncd"))
        // Fixed text inside a span counts: GAP-EMAIL-OBFUSCATED's " at ".
        XCTAssertFalse(passes("we meet at home ⟦jo at ex dot io⟧", "GAP-EMAIL-OBFUSCATED"))
        XCTAssertTrue(passes("write to ⟦jo at ex dot io⟧", "GAP-EMAIL-OBFUSCATED"))
    }

    // MARK: - 2. Example lines (T12, T13)

    func testExampleLinePrefixes() {
        func passes(_ marked: String) -> Bool {
            ItemChecks.passesExampleLines(markedItem(marked, ["PII-EMAIL"]), templateCategory: "PII-EMAIL")
        }
        // Not example lines: no colon where one is needed, or the prefix is not at the line's start.
        for line in ["Input x", "Output x", "Explanation", "a Input:", "- Input:", "my example:"] {
            XCTAssertTrue(passes(line + " ⟦ab@cd.io⟧"), line)
        }
        // Example lines: `example` needs no colon, and case is ignored.
        for line in ["EXAMPLE", "example.com", "Examples", "examplex", "  \tOUTPUT:", "explanation:"] {
            XCTAssertFalse(passes(line + " ⟦ab@cd.io⟧"), line)
        }
    }

    func testWhichSecretSpansMustAvoidExampleLines() {
        let mustAvoid = [
            "PII-EMAIL", "PII-PHONE-NANP", "PII-PHONE-INTL", "PII-PHONE-LABEL-EN", "PII-PHONE-LABEL-ZH",
            "GAP-EMAIL-MIXED-CASE", "GAP-EMAIL-OBFUSCATED", "GAP-EMAIL-UNLISTED-ENDING", "GAP-PHONE-IN-55",
            "GAP-PHONE-LABEL-RU", "ASSIGN-ENV-STRONG", "ASSIGN-HEADER", "ASSIGN-YAML-WEAK", "GAP-ASSIGN-SHORT-NUMERIC",
            "GAP-ASSIGN-TRIPLE-QUOTED", "GAP-ASSIGN-REFERENCE-LOOKALIKE", "GAP-OCR-DIGIT-NAME", "GAP-OCR-SPLIT-NAME",
            "GAP-WEAK-PLAINWORD", "GAP-DATALINE-CAPITALISED"
        ]
        let free = [
            "PII-CARD-4X4", "PII-AADHAAR", "PII-IBAN", "TOK-GITHUB-CLASSIC", "TOK-BEARER", "CRED-FLAG", "CRED-QUERY",
            "CRED-URL-PASSWORD", "GAP-LABEL-DE", "GAP-JWE", "GAP-XML-ELEMENT"
        ]
        for category in mustAvoid {
            let item = markedItem("Input: ⟦k9⟧", [category])
            XCTAssertFalse(ItemChecks.passesExampleLines(item, templateCategory: category), category)
            // Policy spans are exempt.
            let policy = markedItem("Input: ⟦k9⟧", [category], kind: .policy)
            XCTAssertTrue(ItemChecks.passesExampleLines(policy, templateCategory: "POL-EXAMPLE-EMAIL"), category)
        }
        for category in free {
            let item = markedItem("Input: ⟦k9⟧", [category])
            XCTAssertTrue(ItemChecks.passesExampleLines(item, templateCategory: category), category)
        }
    }

    func testTouchingAndStartingOnAnExampleLine() {
        func passes(_ marked: String, _ categories: [String], template: String,
                    kind: GeneratedSpan.Kind = .secret) -> Bool {
            ItemChecks.passesExampleLines(markedItem(marked, categories, kind: kind), templateCategory: template)
        }
        let strong = "ASSIGN-ENV-STRONG"
        // A span that ends at a line break does not touch the next line; one that runs onto it does.
        XCTAssertTrue(passes("⟦k9⟧\nInput: x", [strong], template: strong))
        XCTAssertFalse(passes("⟦k\nInput: 9⟧", [strong], template: strong))
        XCTAssertTrue(passes("Input:\n⟦k9⟧", [strong], template: strong))
        // Every span of the three categories must start on an example line.
        let phone = "POL-EXAMPLE-PHONE"
        XCTAssertFalse(passes("Call ⟦415-555-0132⟧", ["PII-PHONE-NANP"], template: phone, kind: .policy))
        XCTAssertTrue(passes("example: ⟦415-555-0132⟧", ["PII-PHONE-NANP"], template: phone, kind: .policy))
        let email = "POL-EXAMPLE-EMAIL"
        XCTAssertFalse(passes("Input: ⟦a@b.io⟧\nmail ⟦c@d.io⟧", [email, email], template: email, kind: .policy))
        XCTAssertTrue(passes("Input: ⟦a@b.io⟧\nOutput: ⟦c@d.io⟧", [email, email], template: email, kind: .policy))
        let gap = "GAP-ASSIGN-EXAMPLE-LINE"
        XCTAssertFalse(passes("Output: a = \"⟦k9⟧\"\nb = \"⟦q8⟧\"", [gap, gap], template: gap))
        // A GAP-ASSIGN-EXAMPLE-LINE span tagged into another template is judged by its own category.
        XCTAssertFalse(passes("note ⟦k9⟧", [gap], template: "TOK-BEARER"))
    }

    // MARK: - 3. Context values (T4, T7 to T10, T14)

    func testContextValuesAreCheckedOnEverySpanByItsOwnCategory() {
        XCTAssertFalse(ItemChecks.passesContextValues(markedItem("x ⟦ghp_abc⟧", ["ASSIGN-ENV-STRONG"])))
        XCTAssertTrue(ItemChecks.passesContextValues(markedItem("x ⟦ghp_abc⟧", ["TOK-GITHUB-CLASSIC"])))
        let mixed = ["ASSIGN-ENV-STRONG", "TOK-GITHUB-CLASSIC"]
        XCTAssertTrue(ItemChecks.passesContextValues(markedItem("⟦kX7mQ2pL9vR4⟧ ⟦ghp_abc⟧", mixed)))
        XCTAssertFalse(ItemChecks.passesContextValues(markedItem("⟦ghp_abc⟧ ⟦kX7mQ2pL9vR4⟧", mixed)))
        XCTAssertTrue(ItemChecks.passesContextValues(markedItem("no spans at all, ghp_abc", [])))
    }

    func testWhichCategoriesHoldContextValues() {
        // The exclusions of check 3, written out from TEMPLATE_FORMAT.md.
        let excludedPrefixes = ["GAP-PHONE-", "GAP-EMAIL-", "GAP-ID-", "GAP-TOK-", "GAP-WEBHOOK-", "GAP-PEM-"]
        let excluded = [
            "GAP-JWT-UNSECURED", "GAP-JWE", "GAP-BEARER-PLAIN", "GAP-AADHAAR-UNGROUPED", "GAP-UPI-NAMED",
            "GAP-CARD-19-GROUPED"
        ]
        for category in Categories.knownGap {
            let expected = !excluded.contains(category) && !excludedPrefixes.contains { category.hasPrefix($0) }
            XCTAssertEqual(ItemChecks.holdsContextValue(category), expected, category)
        }
        for category in Categories.covered {
            let expected = category.hasPrefix("CRED-") || category.hasPrefix("ASSIGN-") || category == "TOK-BEARER"
            XCTAssertEqual(ItemChecks.holdsContextValue(category), expected, category)
        }
        for category in Categories.ordinary + Categories.policy {
            XCTAssertFalse(ItemChecks.holdsContextValue(category), category)
        }
        for category in ["GAP-XML-ELEMENT", "GAP-CONNSTRING-PASSWORD", "GAP-FLAG-ATTACHED", "GAP-LABEL-ZH"] {
            XCTAssertTrue(ItemChecks.holdsContextValue(category), category)
        }
        for category in ["GAP-UPI-NAMED", "GAP-TOK-TELEGRAM-BARE", "GAP-WEBHOOK-SLACK-WORKFLOW", "GAP-PEM-NODASH",
                         "GAP-EMAIL-OBFUSCATED", "GAP-PHONE-LABEL-DE", "GAP-ID-PAN"] {
            XCTAssertFalse(ItemChecks.holdsContextValue(category), category)
        }
    }

    func testEveryTokenMarkerAsWritten() {
        // The 29 markers of check 3.1, spelled out here rather than read from the generator.
        let markers = [
            "ghp_", "gho_", "ghu_", "ghs_", "ghr_", "github_pat_", "sk-", "sk_live_", "sk_test_", "rk_live_",
            "rk_test_", "gsk_", "hf_", "glpat-", "AIza", "npm_", "pypi-", "SG.", "hvs.", "hvb.", "ya29.", "GOCSPX-",
            "AKIA", "ASIA", "xox", "eyJ", "hooks.slack.com", "discord.com/api", "discordapp.com/api"
        ]
        XCTAssertEqual(markers.count, 29)
        for marker in markers {
            XCTAssertTrue(ItemChecks.containsTokenMarker("q" + marker + "z"), marker)
            XCTAssertFalse(allowed("q" + marker + "z"), marker)
        }
        // Case as written, except wa.me/.
        for value in ["akia9", "GHP_x", "Sk-x", "EYJx", "Hooks.Slack.com", "BOT5", "botx", "bot", "rob0t"] {
            XCTAssertFalse(ItemChecks.containsTokenMarker(value), value)
            XCTAssertTrue(allowed(value), value)
        }
        for value in ["bot5", "xbot0", "Wa.Me/1", "wa.me/"] {
            XCTAssertTrue(ItemChecks.containsTokenMarker(value), value)
        }
    }

    func testDigitRunJoinersAndEdges() {
        // Joiners: spaces, -, ., (, ) and +, singly or several together.
        for value in ["1234.5678", "+1234 5678", "12 34 56 78", "(415) 555-0132", "1234--5678", "1234 . 5678"] {
            XCTAssertTrue(ItemChecks.hasLongDigitRun(value), value)
        }
        // Anything else breaks the run; a letter or `_` directly before or after keeps it from counting.
        for value in ["1234,5678", "1234_5678", "1234\t5678", "1234/5678", "12345678a", "a12345678", "_12345678",
                      "12345678_", "123-4567", "1234567", "x123456789"] {
            XCTAssertFalse(ItemChecks.hasLongDigitRun(value), value)
        }
        // A run starts and ends only beside a joiner or the value's edge, never inside consecutive digits, so the
        // widest run that has no letter or `_` beside it decides.
        XCTAssertTrue(ItemChecks.hasLongDigitRun("x1 23456789"))
        XCTAssertTrue(ItemChecks.hasLongDigitRun("12345678 9a"))
        XCTAssertFalse(ItemChecks.hasLongDigitRun("1234 56789a"))
        XCTAssertFalse(ItemChecks.hasLongDigitRun("a1 2345 678"))
    }

    func testIbanAndEmailShapeBounds() {
        let eleven = String(repeating: "A", count: 11)
        XCTAssertTrue(ItemChecks.hasIbanShape("GB82" + eleven))
        XCTAssertFalse(ItemChecks.hasIbanShape("GB82" + String(repeating: "A", count: 10)))
        XCTAssertTrue(ItemChecks.hasIbanShape("GB82" + String(repeating: "A", count: 30)))
        XCTAssertFalse(ItemChecks.hasIbanShape("GB82" + String(repeating: "A", count: 31)))
        XCTAssertTrue(ItemChecks.hasIbanShape("GB82WEST1234567 x"))
        // The shape may end before the longest run: at a space before more letters, or before a 31st character.
        XCTAssertTrue(ItemChecks.hasIbanShape("AB12 CDEFGHIJKLMN Pq"))
        XCTAssertTrue(ItemChecks.hasIbanShape("GB82 WEST 1234 5698 76x"))
        XCTAssertTrue(ItemChecks.hasIbanShape("AB12 CDEFGHIJKLM NOPQRSTUVWXYZ0123456789"))
        XCTAssertTrue(ItemChecks.hasIbanShape("pay GB82 WEST 1234 5698 76."))
        for value in ["GB82 WEST  1234 5698 7654", "GB82west123456789012", "_GB82WEST12345698765432",
                      "9GB82WEST12345698765432", "GB82WEST123456_", "GB8WEST123456789012", "gb82WEST12345698765"] {
            XCTAssertFalse(ItemChecks.hasIbanShape(value), value)
        }
        for value in ["a@b.io", "a  @  b.io", "a\t@\tb.io", "a@b-c.io", "a@x.b-c.io", "_x%y+z@mail.example.org"] {
            XCTAssertTrue(ItemChecks.hasEmailShape(value), value)
        }
        for value in ["a   @ b.io", "a @   b.io", "a@b.c", "a@b", "@b.io", "a@.io", "a@b.i0"] {
            XCTAssertFalse(ItemChecks.hasEmailShape(value), value)
        }
    }

    func testReferencesAndPlaceholders() {
        // Appendix A's R.
        for value in ["?", "$(x)", "{{x}}", "a{}", "{0}", "{name}", "${X}", "\\(x)", "$1", "$_x", "@1", ":x", "%s",
                      "%(x)"] {
            XCTAssertTrue(ItemChecks.isReference(value), value)
            XCTAssertFalse(allowed(value), value)
        }
        for value in ["what?", "??", "a$abc", "%5", "100%", "{1a}", "$", "{", "a@b"] {
            XCTAssertFalse(ItemChecks.isReference(value), value)
        }
        // R's "{ identifier } except in U-CFG" is applied without the exception: a generated context value never
        // holds `{name}`, in any category (TEMPLATE_FORMAT.md, check 3.5).
        XCTAssertFalse(allowed("{name}", "ASSIGN-ENV-STRONG"))
        // Appendix A's P.
        for value in ["<k>", "a...b", "a\u{2026}b", "xXx", "***", "change_me", "Change-Me", "PLACEHOLDER", "TODO",
                      "[REDACTED]", "jwt", "APIKEY", "api_key", "AccessToken", "access_token", "MONKEY",
                      "MY_SECRET_2", "your<x>", "your x", "your_", "YOUR-KEY", "Your"] {
            XCTAssertTrue(ItemChecks.isPlaceholder(value), value)
            XCTAssertFalse(allowed(value), value)
        }
        for value in ["xx", "**", "YourKey", "yours", "keys", "MonKey", "x1x", "<k", "tokens"] {
            XCTAssertFalse(ItemChecks.isPlaceholder(value), value)
        }
        // GAP-ASSIGN-REFERENCE-LOOKALIKE wants R or P, and still refuses the other shapes.
        let lookalike = "GAP-ASSIGN-REFERENCE-LOOKALIKE"
        XCTAssertTrue(allowed("<key>", lookalike))
        XCTAssertTrue(allowed("${HOME}", lookalike))
        XCTAssertFalse(allowed("$ghp_x", lookalike))
        XCTAssertFalse(allowed("${12345678}", lookalike))
        XCTAssertFalse(allowed("plainvalue", lookalike))
    }

    /// Compares the linear scans of checks 3.3 and 3.4 and the camel-case reading with independent oracles: the
    /// spec's patterns as regular expressions, and for IBAN a search of every substring. The values are random but
    /// fixed, drawn from a SplitMix64 stream.
    func testShapeScansAgreeWithIndependentOraclesOnRandomValues() {
        var stream = DrawStream(state: 0x5EED_2026_1213)
        func random(_ alphabet: String, _ lengths: ClosedRange<Int>) -> String {
            let scalars = Array(alphabet.unicodeScalars)
            let count = stream.int(in: lengths)
            return String(String.UnicodeScalarView((0..<count).map { _ in stream.pick(scalars) }))
        }
        func randomValue(_ alphabet: String, maximumLength: Int) -> String {
            random(alphabet, 0...maximumLength)
        }
        let email = #/[A-Za-z0-9_][A-Za-z0-9._%+\-]*[ \t]{0,2}@[ \t]{0,2}(?:[A-Za-z0-9\-]+\.)+[A-Za-z]{2,}/#
        var emailCounts = [0, 0]
        for _ in 0..<20_000 {
            // Near-misses and hits: a local part, blanks, `@`, blanks and a domain, each drawn loosely.
            let value = random("a@ é", 0...2) + random("ab1_.%+-", 0...4) + random(" \t", 0...3) + "@"
                + random(" \t", 0...3) + random("abio.-1Z.é@", 0...9)
            let expected = value.contains(email.matchingSemantics(.unicodeScalar))
            XCTAssertEqual(ItemChecks.hasEmailShape(value), expected, value.debugDescription)
            emailCounts[expected ? 1 : 0] += 1
        }
        var ibanCounts = [0, 0]
        for _ in 0..<5_000 {
            let value = random("a_ 9A", 0...2) + random("ABZa", 2...2) + random("0197", 2...2)
                + random("AZ09AZ09 ", 6...36) + random("a_ 9A", 0...2)
            let expected = ibanOracle(value)
            XCTAssertEqual(ItemChecks.hasIbanShape(value), expected, value.debugDescription)
            ibanCounts[expected ? 1 : 0] += 1
        }
        let camel = #/(?:[A-Z][a-z]{2,}|[A-Z]{2,}|[0-9]+)+/#
        var camelCounts = [0, 0]
        for _ in 0..<20_000 {
            let value = randomValue("ABab12_.Cc", maximumLength: 12)
            let scalars = Array(value.unicodeScalars)
            let digitRuns = scalars.indices.filter { index in
                ItemChecks.isDigit(scalars[index]) && (index == 0 || !ItemChecks.isDigit(scalars[index - 1]))
            }.count
            let punctuation: Set<Unicode.Scalar> = [".", "_", "~", "+", "/", "=", "|", "%", "-"]
            let expected = !scalars.contains(where: punctuation.contains) && digitRuns <= 1
                && value.wholeMatch(of: camel.matchingSemantics(.unicodeScalar)) != nil
            XCTAssertEqual(ItemChecks.isCamelCaseName(value), expected, value.debugDescription)
            camelCounts[expected ? 1 : 0] += 1
        }
        // Both answers occur often enough for the comparison to mean something.
        for counts in [emailCounts, ibanCounts, camelCounts] {
            XCTAssertGreaterThan(counts.min() ?? 0, 100, "\(counts)")
        }
    }

    /// Check 3.3 by brute force: some substring is 2 upper-case letters, 2 digits and then 11 to 30 upper-case
    /// letters or digits, each but the first optionally after one space, with no letter, digit or `_` beside it.
    private func ibanOracle(_ value: String) -> Bool {
        let scalars = Array(value.unicodeScalars)
        func isUpperOrDigit(_ scalar: Unicode.Scalar) -> Bool {
            ItemChecks.isUpper(scalar) || ItemChecks.isDigit(scalar)
        }
        for start in scalars.indices where start == 0 || !ItemChecks.isWordScalar(scalars[start - 1]) {
            guard start + 4 <= scalars.count,
                  ItemChecks.isUpper(scalars[start]),
                  ItemChecks.isUpper(scalars[start + 1]),
                  ItemChecks.isDigit(scalars[start + 2]),
                  ItemChecks.isDigit(scalars[start + 3]) else {
                continue
            }
            let ends = ((start + 4)...scalars.count).filter { end in
                end == scalars.count || !ItemChecks.isWordScalar(scalars[end])
            }
            for end in ends {
                var count = 0
                var index = start + 4
                var valid = true
                while index < end && valid {
                    if scalars[index] == " " {
                        index += 1
                    }
                    if index < end && isUpperOrDigit(scalars[index]) {
                        count += 1
                        index += 1
                    } else {
                        valid = false
                    }
                }
                if valid && (11...30).contains(count) {
                    return true
                }
            }
        }
        return false
    }

    /// The scans stay linear on the longest values a class can draw (4,096 scalars), where the nested-quantifier
    /// pattern that check 4 once used, and an unanchored email search, would take far longer.
    func testLongValuesAreCheckedQuickly() {
        let start = Date()
        XCTAssertFalse(ItemChecks.isCamelCaseName(String(repeating: "A", count: 4096) + "a"))
        XCTAssertTrue(ItemChecks.isCamelCaseName(String(repeating: "A", count: 4096) + "1"))
        // A camel-case name of hexadecimal letters only, so neither (a) nor (b) hides it.
        XCTAssertFalse(ItemChecks.isHiddenBearerValue(String(repeating: "Abc", count: 1365)))
        let local = String(repeating: "a", count: 4096)
        XCTAssertFalse(ItemChecks.hasEmailShape(String(repeating: "-", count: 4096) + "@b.io"))
        XCTAssertFalse(ItemChecks.hasEmailShape(local + "@" + String(repeating: "b", count: 4096)))
        XCTAssertTrue(ItemChecks.hasEmailShape(local + "@b.io"))
        let longRun = "GB82" + String(repeating: "A1", count: 2048)
        XCTAssertTrue(ItemChecks.hasIbanShape(longRun + " GB82" + String(repeating: "A", count: 11)))
        XCTAssertFalse(ItemChecks.hasIbanShape(longRun))
        XCTAssertTrue(ItemChecks.hasLongDigitRun(String(repeating: "1 ", count: 2048)))
        XCTAssertLessThan(Date().timeIntervalSince(start), 2)
    }

    // MARK: - 4. Category checks (T4 to T6, T15 to T17)

    func testCardRowsAtTheirEdges() {
        let ordinary = "ORD-CARD-ROW"
        func ordinaryPasses(_ text: String) -> Bool {
            ItemChecks.passesCategoryChecks(markedItem(text, []), templateCategory: ordinary)
        }
        XCTAssertFalse(ordinaryPasses("row 4111-1111-1111-1111"))
        XCTAssertFalse(ordinaryPasses("4111 1111 1111 1111"))
        XCTAssertFalse(ordinaryPasses("a 4111 1111 1111 1111, b"))
        XCTAssertTrue(ordinaryPasses("row 4111 1111 1111 11112"))
        XCTAssertTrue(ordinaryPasses("row 4111 1111-1111 1111"))
        XCTAssertTrue(ordinaryPasses("row 4111   1111   1111   1111"))
        // Luhn passes with a Visa prefix, so this row is card-like.
        XCTAssertFalse(ordinaryPasses("row 4444 4444 4444 4448"))
        // Only ORD-* templates are held to this.
        let email = markedItem("row 4111 1111 1111 1111 mail ⟦a@b.io⟧", ["PII-EMAIL"])
        XCTAssertTrue(ItemChecks.passesCategoryChecks(email, templateCategory: "PII-EMAIL"))
        let policy = "POL-CARD-ROW-LIKE"
        XCTAssertTrue(categoryChecks("row ⟦4111-1111-1111-1111⟧", policy, kind: .policy))
        XCTAssertTrue(categoryChecks("row ⟦4111  1111  1111  1111⟧.", policy, kind: .policy))
        XCTAssertFalse(categoryChecks("row ⟦4111 1111 1111 1111 1⟧", policy, kind: .policy))
        XCTAssertFalse(categoryChecks("row 9⟦4111 1111 1111 1111⟧", policy, kind: .policy))
        XCTAssertFalse(categoryChecks("row ⟦4111 1111 1111 1111⟧2", policy, kind: .policy))
        // Luhn passes, but no network starts with 1.
        XCTAssertFalse(categoryChecks("row ⟦1111 2222 3333 4444⟧", policy, kind: .policy))
        let two = markedItem("⟦4111 1111 1111 1111⟧ and ⟦4111 1111 1111 1112⟧", [policy, policy], kind: .policy)
        XCTAssertFalse(ItemChecks.passesCategoryChecks(two, templateCategory: policy))
    }

    func testLabelBansApplyOnlyToTheirCategories() {
        // Item check 4's unlabelled phone categories, written out from TEMPLATE_FORMAT.md.
        let unlabelledPhones = [
            "PII-PHONE-INTL", "PII-PHONE-NANP", "PII-PHONE-IN-PREFIXED", "PII-PHONE-NATIONAL-0", "PII-PHONE-INTL-00",
            "PII-PHONE-FR", "PII-PHONE-IN-BARE10", "GAP-PHONE-NANP-SPACED", "GAP-PHONE-INTL-DOTS",
            "GAP-PHONE-NANP-BARE", "GAP-PHONE-IN-55"
        ]
        for category in unlabelledPhones {
            XCTAssertFalse(categoryChecks("Phone: ⟦98765 43210⟧", category), category)
            XCTAssertTrue(categoryChecks("Call ⟦98765 43210⟧", category), category)
        }
        for category in ["PII-PHONE-LABEL-EN", "PII-PHONE-LABEL-DE", "PII-PHONE-LABEL-ZH", "GAP-PHONE-LABEL-RU"] {
            XCTAssertTrue(categoryChecks("Phone: ⟦+44 20 7946 0123⟧", category), category)
        }
        for category in ["PII-CARD-4X4", "PII-CARD-4-6-X", "PII-CARD-PLAIN"] {
            XCTAssertFalse(categoryChecks("card ⟦4111 1111 1111 1111⟧", category), category)
        }
        XCTAssertTrue(categoryChecks("Card: ⟦4111 1111 1111 1111⟧", "PII-CARD-LABELLED"))
        XCTAssertTrue(categoryChecks("card ⟦4111 1111 1111 1111⟧", "GAP-CARD-19-GROUPED"))
        XCTAssertTrue(categoryChecks("Aadhaar ⟦2345 6789 0123⟧", "PII-AADHAAR-LABELLED"))
        XCTAssertFalse(categoryChecks("Aadhar no. ⟦2345 6789 0123⟧", "PII-AADHAAR"))
    }

    func testLabelWordsAndTheirBoundaries() {
        func card(_ text: String) -> Bool {
            categoryChecks(text + " ⟦4111 1111 1111 1111⟧", "PII-CARD-4X4")
        }
        // PII-CARD-LABELLED: any case, not next to a letter.
        for text in ["Visa", "MASTERCARD", "amex", "RuPay", "debit", "Credit", "_card", "card1", "1card", "(cc)"] {
            XCTAssertFalse(card(text), text)
        }
        for text in ["cards", "creditor", "acc", "discard", "visas", "debits"] {
            XCTAssertTrue(card(text), text)
        }
        func phone(_ text: String) -> Bool {
            categoryChecks(text + " ⟦415-555-0132⟧", "PII-PHONE-NANP")
        }
        // PII-PHONE-LABEL-EN, -DE and -ZH: any case, not preceded by a letter, not followed by a letter or digit.
        for text in ["mobile", "Tel", "cell phone", "cellphone", "cell_phone", "Cell No:", "cell.num", "cell_num",
                     "phone number", "phone nr", "phone_no", "mob  no", "mob.no", "_tel", "电话", "联系电话:",
                     "手机号", "HANDY:", "telefon"] {
            XCTAssertFalse(phone(text), text)
        }
        for text in ["tel1", "telex", "hotel", "phoned", "cells", "手机a", "手机1", "x电话", "mobility"] {
            XCTAssertTrue(phone(text), text)
        }
        func aadhaar(_ text: String) -> Bool {
            categoryChecks(text + " ⟦2345 6789 0123⟧", "PII-AADHAAR")
        }
        for text in ["aadhar", "AADHAAR", "VID", "vid1", "_vid"] {
            XCTAssertFalse(aadhaar(text), text)
        }
        for text in ["video", "avid", "vivid", "aadhaars"] {
            XCTAssertTrue(aadhaar(text), text)
        }
    }

    func testBearerChecksAreWiredToTheirSpans() {
        XCTAssertFalse(categoryChecks("Bearer ⟦aaaaaaaaaaaaaaaa⟧", "TOK-BEARER"))
        XCTAssertTrue(categoryChecks("Bearer ⟦0123456789abcdef⟧", "TOK-BEARER"))
        XCTAssertFalse(categoryChecks("Bearer ⟦abc123⟧", "GAP-BEARER-PLAIN"))
        XCTAssertTrue(categoryChecks("Bearer ⟦abcdefgh⟧", "GAP-BEARER-PLAIN"))
        // A tagged span is judged by its tag.
        let tagged = markedItem("⟦aaaaaaaaaaaaaaaa⟧", ["TOK-BEARER"])
        XCTAssertFalse(ItemChecks.passesCategoryChecks(tagged, templateCategory: "ASSIGN-HEADER"))
    }

    func testTheBearerHidingConditionAtItsEdges() {
        // Not P, even when (a) or (b) would hold.
        XCTAssertFalse(ItemChecks.isHiddenBearerValue("YOUR_API_" + "KEY_12345"))
        XCTAssertFalse(ItemChecks.isHiddenBearerValue("your_" + "kX7mQ2pL9vR4ab"))
        XCTAssertTrue(ItemChecks.isHiddenBearerValue("our_" + "kX7mQ2pL9vR4ab"))
        // (a): 12 or more hexadecimal digits with a digit and a letter.
        XCTAssertTrue(ItemChecks.isHiddenBearerValue("0123456789ab"))
        XCTAssertFalse(ItemChecks.isHiddenBearerValue("123456789012"))
        XCTAssertFalse(ItemChecks.isHiddenBearerValue("abcdefabcdef"))
        // (b): at least 16 characters, G, not a camel-case name.
        XCTAssertFalse(ItemChecks.isHiddenBearerValue("kX7mQ2pL9vR4abc"))
        XCTAssertTrue(ItemChecks.isHiddenBearerValue("kX7mQ2pL9vR4abcd"))
        XCTAssertFalse(ItemChecks.isHiddenBearerValue("1234567890123456"))
        XCTAssertFalse(ItemChecks.isHiddenBearerValue("HttpServerConfig"))
        // Camel-case names: capital-led words with 2 or more lower-case letters, runs of 2 or more capitals, and
        // at most one run of digits; none of `. _ ~ + / = | % -`.
        for value in ["HTTPServer1", "1Abc", "AbcDef", "ABC", "JSONParser2024"] {
            XCTAssertTrue(ItemChecks.isCamelCaseName(value), value)
        }
        for value in ["Abc_Def1", "Ab1", "ABcd", "abcDef", "AbcDefG", "Abc1Def2", "Abc-Def", ""] {
            XCTAssertFalse(ItemChecks.isCamelCaseName(value), value)
        }
    }

    func testPlainBearerValuesAtTheirEdges() throws {
        for value in ["1234567890", "5123456789", "4111111111111112", "abcdefgh", "a"] {
            XCTAssertTrue(ItemChecks.isPlainBearerValue(value), value)
        }
        // 10 digits starting 6 to 9, or 13 to 19 digits passing the card acceptance.
        for value in ["6123456789", "7123456789", "8123456789", "9123456789", "4222222222222", "4111111111111111",
                      "4000000000000000006", "ABCDEFGH", "abcDefgh", "abc-defg", "abc defg"] {
            XCTAssertFalse(ItemChecks.isPlainBearerValue(value), value)
        }
    }

    // MARK: - 5. Span edges (T18)

    func testSpanAndTokenEdges() {
        func spanPasses(_ marked: String) -> Bool {
            ItemChecks.passesSpanEdges(markedItem(marked, ["TOK-GITHUB-CLASSIC"]))
        }
        for marked in ["ghp_⟦abc⟧7", "ghp_⟦abc⟧_", "ghp_⟦abc⟧Z"] {
            XCTAssertFalse(spanPasses(marked), marked)
        }
        for marked in ["ghp_⟦abc⟧.", "ghp_⟦abc⟧\"", "ghp_⟦abc⟧\n", "ghp_⟦abc⟧ "] {
            XCTAssertTrue(spanPasses(marked), marked)
        }
        func tokenPasses(_ before: String) -> Bool {
            let scalars = Array((before + "eyJa.eyJb.c").unicodeScalars)
            let start = before.unicodeScalars.count
            return ItemChecks.passesSpanEdges(GeneratedItem(scalars: scalars, spans: [],
                                                            tokenValues: [start..<scalars.count]))
        }
        for before in ["x", "7", "_", "-", "."] {
            XCTAssertFalse(tokenPasses(before), before)
        }
        for before in ["", " ", "=", "\"", ":", "\n"] {
            XCTAssertTrue(tokenPasses(before), before)
        }
    }
}
