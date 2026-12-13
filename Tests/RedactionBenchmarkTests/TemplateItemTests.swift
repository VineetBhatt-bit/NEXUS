// Copyright (c) 2026 Vineet Bhatt
// Unit tests of the template reader on synthetic items: characters, markup, placeholders, tags, kinds,
// EMAIL and PHONE placement (TEMPLATE_FORMAT.md, "Item text", "Placeholder classes", "Kinds of template").
// No real secret appears here; items hold only placeholders, and PEM armour lines are built by concatenation.

import XCTest

final class TemplateItemTests: XCTestCase {
    private typealias T = TemplateTestSupport

    private let pemBegin = "-----BEGIN " + "PRIVATE KEY-----"
    private let pemEnd = "-----END " + "PRIVATE KEY-----"

    /// One ordinary template with this item.
    private func ordinary(_ item: String) -> [String] {
        [T.line("ORD-SAMPLE-IO", item)]
    }

    /// One ASSIGN-ENV-STRONG template with this item.
    private func secret(_ item: String) -> [String] {
        [T.line("ASSIGN-ENV-STRONG", item)]
    }

    private func onlyItem(_ lines: [String], split: TemplateSplit = .development) throws -> ParsedItem {
        try XCTUnwrap(assertClean(lines, split: split).first).item
    }

    // MARK: - Characters

    func testForbiddenCharactersAreErrors() {
        for scalar in ["\u{0000}", "\u{000B}", "\u{000C}", "\r", "\u{0085}", "\u{2028}", "\u{2029}", "\u{FEFF}"] {
            assertOnlyError(.forbiddenCharacter, ordinary("a" + scalar + "b"))
        }
    }

    func testAForbiddenCharacterDoesNotHideTheCategoryRules() {
        let result = T.read(secret("export A=\u{000B}{G:12}"))
        XCTAssertEqual(result.errors.map(\.rule), [.forbiddenCharacter, .spanRequirement])
    }

    // MARK: - Braces and placeholders

    func testDoubledBracesAreLiteral() throws {
        let item = try onlyItem(ordinary("f\"{{token}}\" and {{{{ x }}}}"))
        XCTAssertEqual(item.parts, [.context(.text("f\"{token}\" and {{ x }}"))])
    }

    func testABraceThatDoesNotStartAPlaceholderIsAnError() {
        for text in ["a {} b", "a {0} b", "a {abc} b", "a {Abc} b", "a {DIGITS", "a {DIGITS:3", "a {ALNUM-3} b"] {
            assertOnlyError(.badPlaceholder, ordinary(text))
        }
        assertOnlyError(.strayBrace, ordinary("a } b"))
    }

    func testAnUnknownClassIsAnError() {
        assertOnlyError(.unknownClass, ordinary("id {FOO:3}"))
        assertOnlyError(.unknownClass, ordinary("id {CARDS:visa}"))
        // The class is looked up before its argument is judged.
        let result = T.read(ordinary("id {FOO:é} {UAN:é}"))
        XCTAssertEqual(result.errors.map(\.rule), [.unknownClass, .arity])
    }

    func testEveryWrongPlaceholderInAnItemIsReported() {
        let result = T.read(ordinary("{ALNUM:2} {FOO} {CARD:visa:99}"))
        XCTAssertEqual(result.errors.map(\.rule), [.length, .unknownClass, .argument])
    }

    func testEveryClassIsAcceptedInItsValidForm() throws {
        let cases: [(String, ValueClass)] = [
            ("{ALNUM:3}", .characters(.alnum, LengthRange(minimum: 3, maximum: 3), upperHex: false)),
            ("{UPPER_ALNUM:2}", .characters(.upperAlnum, LengthRange(minimum: 2, maximum: 2), upperHex: false)),
            ("{LOWER:1}", .characters(.lower, LengthRange(minimum: 1, maximum: 1), upperHex: false)),
            ("{UPPER:4}", .characters(.upper, LengthRange(minimum: 4, maximum: 4), upperHex: false)),
            ("{DIGITS:1-9}", .characters(.digits, LengthRange(minimum: 1, maximum: 9), upperHex: false)),
            ("{DIGITS0:2}", .characters(.digits0, LengthRange(minimum: 2, maximum: 2), upperHex: false)),
            ("{HEX:2}", .characters(.hex, LengthRange(minimum: 2, maximum: 2), upperHex: false)),
            ("{B64URL:8}", .characters(.base64url, LengthRange(minimum: 8, maximum: 8), upperHex: false)),
            ("{B64:4096}", .characters(.base64, LengthRange(minimum: 4096, maximum: 4096), upperHex: false)),
            ("{G:8}", .characters(.generated, LengthRange(minimum: 8, maximum: 8), upperHex: false)),
            ("{W:8-14}", .characters(.word, LengthRange(minimum: 8, maximum: 14), upperHex: false)),
            ("{WORDS:1}", .words(1)),
            ("{NUM:7-7}", .number(low: 7, high: 7, width: nil)),
            ("{JWT}", .jwt(unsecured: false)),
            ("{JWE}", .jwe),
            ("{UAN}", .uan),
            ("{PAN}", .pan),
            ("{SSN}", .ssn),
            ("{PASSPORT:IN}", .passportIndia),
            ("{AADHAAR}", .aadhaar(.space)),
            ("{CARD:amex}", .card(.amex, .anyLength))
        ]
        for (text, expected) in cases {
            let item = try onlyItem(ordinary("v " + text))
            XCTAssertEqual(item.placeholders.map(\.valueClass), [expected], text)
        }
    }

    func testArityIsChecked() {
        let bad = [
            "{ALNUM}", "{ALNUM:3:4}", "{JWE:x}", "{UAN:1}", "{PAN:1}", "{SSN:1}", "{WORDS}", "{WORDS:1:2}", "{NUM}",
            "{NUM:1-2:3:4}", "{CARD:visa:16:hyphen}", "{CARD}", "{CARD:visa:4-4-4-4:space:x}", "{EMAIL}",
            "{EMAIL:io:io}", "{PHONE}", "{PHONE:INTL:short:x}", "{IBAN}", "{IBAN:DE:bare:x}", "{AADHAAR:space:hyphen}",
            "{HEX:4:upper:x}", "{JWT:unsecured:x}", "{PASSPORT}", "{PASSPORT:IN:x}", "{CAT}", "{CAT:PII-EMAIL:x}"
        ]
        for text in bad {
            assertOnlyError(.arity, ordinary("id " + text))
        }
    }

    func testLengthsAreCheckedAgainstEachClass() {
        let bad = [
            "{ALNUM:2}", "{G:7}", "{G:4-12}", "{W:7}", "{W:15}", "{HEX:1}", "{UPPER_ALNUM:1}", "{ALNUM:08}",
            "{ALNUM:9-8}", "{ALNUM:0}", "{ALNUM:4097}", "{ALNUM:3-}", "{ALNUM:-3}", "{ALNUM:1-2-3}", "{ALNUM:x}",
            "{ALNUM:+3}"
        ]
        for text in bad {
            assertOnlyError(.length, ordinary("id " + text))
        }
        assertClean(ordinary("id {ALNUM:3} {G:8-4096} {W:8-14} {LOWER:1} {DIGITS0:2} {B64:44} {HEX:2} {UPPER_ALNUM:2}"))
    }

    func testArgumentsMayNotBeEmptyOrHoldSpacesOrNonASCII() {
        for text in ["{ALNUM: 3}", "{ALNUM:\t3}", "{ALNUM:}", "{ALNUM:3:}", "{ALNUM:３}", "{EMAIL:CO.U\u{212A}}"] {
            assertOnlyError(.argument, ordinary("id " + text))
        }
    }

    func testClassNamesAndKeywordsAreCaseSensitive() {
        assertOnlyError(.badPlaceholder, ordinary("id {digits:3}"))
        let keywords = [
            "{HEX:4:UPPER}", "{JWT:Unsecured}", "{AADHAAR:Hyphen}", "{IBAN:DE:Bare}", "{CARD:Visa}", "{PASSPORT:in}"
        ]
        for text in keywords {
            assertOnlyError(.argument, ordinary("id " + text))
        }
        assertOnlyError(.argument, [T.line("PII-PHONE-NANP", "call ⟦{PHONE:nanp}⟧")])
        assertOnlyError(.argument, [T.line("PII-PHONE-NANP", "call ⟦{PHONE:NANP:Dash}⟧")])
    }

    func testHexTakesOnlyUpperAsASecondArgument() throws {
        assertOnlyError(.argument, ordinary("id {HEX:4:lower}"))
        let item = try onlyItem(ordinary("id {HEX:4:upper}"))
        let expected = ValueClass.characters(.hex, LengthRange(minimum: 4, maximum: 4), upperHex: true)
        XCTAssertEqual(item.placeholders.map(\.valueClass), [expected])
    }

    func testWordsTakesACountFromOneToEight() {
        for text in ["{WORDS:2-3}", "{WORDS:9}", "{WORDS:0}", "{WORDS:01}"] {
            assertOnlyError(.argument, ordinary("id " + text))
        }
        assertClean(ordinary("id {WORDS:1} {WORDS:8}"))
    }

    func testNumberBoundsAndWidth() throws {
        let item = try onlyItem(ordinary("{NUM:0-59:2} {NUM:10-999} {NUM:5-5}"))
        XCTAssertEqual(item.placeholders.map(\.valueClass), [
            .number(low: 0, high: 59, width: 2),
            .number(low: 10, high: 999, width: nil),
            .number(low: 5, high: 5, width: nil)
        ])
        let bad = [
            "{NUM:5-1}", "{NUM:01-5}", "{NUM:0-59:1}", "{NUM:0-5:19}", "{NUM:0-1000000000000000000}", "{NUM:5}",
            "{NUM:-5-3}", "{NUM:0-5:0}", "{NUM:0-5:02}"
        ]
        for text in bad {
            assertOnlyError(.argument, ordinary(text))
        }
        assertClean(ordinary("{NUM:0-999999999999999999:18} {NUM:0-999999999999999999}"))
    }

    func testKeywordArguments() {
        assertClean([T.line("GAP-JWT-UNSECURED", "⟦{JWT:unsecured}⟧")])
        assertOnlyError(.argument, [T.line("GAP-JWT-UNSECURED", "⟦{JWT:none}⟧")])
        assertOnlyError(.argument, [T.line("GAP-ID-PASSPORT", "⟦{PASSPORT:US}⟧")])
        assertOnlyError(.argument, [T.line("PII-EMAIL", "⟦{EMAIL:example.invalid}⟧")])
        assertOnlyError(.argument, [T.line("PII-AADHAAR", "⟦{AADHAAR:space2}⟧")])
        assertClean([T.line("PII-AADHAAR", "⟦{AADHAAR:hyphen}⟧")])
        assertClean([T.line("GAP-AADHAAR-UNGROUPED", "⟦{AADHAAR:bare}⟧")])
        assertOnlyError(.argument, [T.line("PII-IBAN", "⟦{IBAN:de}⟧")])
        assertOnlyError(.argument, [T.line("PII-IBAN", "⟦{IBAN:DEU}⟧")])
        assertOnlyError(.argument, [T.line("PII-IBAN", "⟦{IBAN:DE:hyphen}⟧")])
    }

    func testAnUnknownIBANCountryIsAnErrorWhenTheTemplateIsRead() throws {
        // TEMPLATE_FORMAT.md: "CC must be in the generator's IBAN table ... An unknown CC is an error."
        // ZZ is no country, so it is an error whatever the table holds.
        assertOnlyError(.argument, [T.line("PII-IBAN", "wire to ⟦{IBAN:ZZ}⟧")])
        assertOnlyError(.argument, [T.line("PII-IBAN", "wire to ⟦{IBAN:ZZ:bare}⟧")])
        guard IbanTable.countries.isEmpty else {
            assertClean([T.line("PII-IBAN", "wire to ⟦{IBAN:DE:bare}⟧")])
            return
        }
        // Until the SWIFT IBAN Registry is supplied, the table is empty and every country is unknown.
        assertOnlyError(.argument, [T.line("PII-IBAN", "wire to ⟦{IBAN:DE}⟧")])
    }

    func testCardArguments() throws {
        let item = try onlyItem([T.line("PII-CARD-4X4", "paid ⟦{CARD:visa:4-4-4-4:space2}⟧")])
        XCTAssertEqual(item.placeholders.map(\.valueClass), [.card(.visa, .groups([4, 4, 4, 4], .space2))])
        assertClean([T.line("PII-CARD-PLAIN", "paid ⟦{CARD:visa:13}⟧")])
        assertClean([T.line("GAP-CARD-19-GROUPED", "paid ⟦{CARD:visa:4-4-4-4-3}⟧")])
        assertClean([T.line("PII-CARD-4-6-X", "paid ⟦{CARD:diners:4-6-4:hyphen}⟧")])
        let bad = [
            "{CARD:discover:15}", "{CARD:visa:4-4-4}", "{CARD:visa:4-4-4-4:bare}", "{CARD:visa:4--4}", "{CARD:Visa}",
            "{CARD:visa:4-4-4-4:-}", "{CARD:mastercard:4-4-4-3}", "{CARD:visa:016}", "{CARD:visa:04-4-4-4}",
            "{CARD:amex:4-6-5:space2}", "{CARD:visa:4-4-4-4-3:space2}",
            "{CARD:visa:9223372036854775807-1}", "{CARD:visa:5000000000000000000-5000000000000000000}"
        ]
        for text in bad {
            assertOnlyError(.argument, [T.line("PII-CARD-4X4", "paid ⟦" + text + "⟧")])
        }
    }

    func testEveryCardNetworkHasItsLengths() {
        let table: [(String, valid: Int, invalid: Int)] = [
            ("visa", 13, 14), ("visa", 19, 18), ("mastercard", 16, 15), ("amex", 15, 16), ("diners", 14, 13),
            ("jcb", 19, 15), ("mir", 16, 15), ("discover", 17, 15), ("unionpay", 18, 15), ("rupay", 16, 20),
            ("maestro", 13, 12)
        ]
        for (network, validLength, invalidLength) in table {
            assertClean([T.line("PII-CARD-PLAIN", "paid ⟦{CARD:\(network):\(validLength)}⟧")])
            assertOnlyError(.argument, [T.line("PII-CARD-PLAIN", "paid ⟦{CARD:\(network):\(invalidLength)}⟧")])
        }
    }

    func testChoiceOptionsAndEscapes() throws {
        func options(_ item: String) throws -> [String] {
            let parsed = try onlyItem(ordinary(item))
            guard case .choice(let options) = try XCTUnwrap(parsed.placeholders.first).valueClass else {
                XCTFail("not a CHOICE")
                return []
            }
            return options
        }
        XCTAssertEqual(try options("{CHOICE:a\\|b|c}"), ["a|b", "c"])
        XCTAssertEqual(try options("{CHOICE:a\\\\|b}"), ["a\\", "b"])
        XCTAssertEqual(try options("{CHOICE:a|b}}}"), ["a", "b}"])
        XCTAssertEqual(try options("{CHOICE:{{a|b:c}"), ["{a", "b:c"])
        XCTAssertEqual(try options("{CHOICE:a b|c}"), ["a b", "c"])
        let bad = [
            "{CHOICE:a}", "{CHOICE:a|}", "{CHOICE:|a}", "{CHOICE:a\\q|b}", "{CHOICE:a|b}}", "{CHOICE:a{b|c}",
            "{CHOICE}", "{CHOICE:a|b"
        ]
        for text in bad {
            assertOnlyError(.choice, ordinary("x " + text))
        }
    }

    // MARK: - Spans

    func testMarkersMustBalanceWithoutNesting() throws {
        assertOnlyError(.unbalancedMarker, secret("A=⟦⟦{G:8}⟧⟧"))
        assertOnlyError(.unbalancedMarker, secret("A=⟦{G:8}"))
        assertOnlyError(.unbalancedMarker, secret("A={G:8}⟧"))
        let adjacent = try onlyItem(secret("A=⟦{G:8}⟧⟦{G:8}⟧"))
        XCTAssertEqual(adjacent.spans.count, 2)
    }

    func testASpanMarkerInsideAPlaceholderIsAnError() {
        assertOnlyError(.markerInPlaceholder, secret("A=⟦{G:⟦8}⟧"))
        assertOnlyError(.markerInPlaceholder, secret("A=⟦{CHOICE:a⟧|b}⟧"))
    }

    func testASpanMustHaveContent() {
        assertOnlyError(.emptySpan, secret("A=⟦⟧ and ⟦{G:8}⟧"))
        assertOnlyError(.emptySpan, [T.line("CRED-EMAIL-PASSWORD", "⟦{CAT:PII-EMAIL}⟧:⟦{G:8}⟧")])
    }

    func testASpanMayNotStartOrEndWithWhitespace() {
        let bad = [
            "A=⟦ {G:8}⟧", "A=⟦{G:8} ⟧", "A=⟦{G:8}\t⟧", "A=⟦\n{G:8}⟧", "A=⟦{G:8}\n⟧", "A=⟦{CHOICE: a|b}{G:8}⟧",
            "A=⟦{G:8}{CHOICE:a |b}⟧", "A=⟦{CAT:GAP-LABEL-DE} {G:8}⟧ B=⟦{G:8}⟧"
        ]
        for text in bad {
            assertOnlyError(.spanEdgeWhitespace, secret(text))
        }
        assertClean(secret("A=⟦{G:8} {G:8}⟧"))
    }

    func testASpanMayCrossALineBreak() throws {
        let block = pemBegin + "\n⟦{B64:64}\n{B64:40}⟧\n" + pemEnd
        let item = try onlyItem([T.line("PEM-PRIVATE", block, row: "bare")])
        XCTAssertEqual(item.spans.count, 1)
        XCTAssertEqual(item.spans.first?.segments.count, 3)
    }

    // MARK: - Tags

    func testATagGoesOnlyDirectlyAfterTheOpeningMarker() throws {
        assertOnlyError(.tagPosition, secret("{CAT:PII-EMAIL} A=⟦{G:8}⟧"))
        assertOnlyError(.tagPosition, secret("A=⟦{G:8}{CAT:PII-EMAIL}⟧"))
        let login = "login ⟦{CAT:PII-EMAIL}{EMAIL:example.com}⟧:⟦{G:10}⟧"
        let item = try onlyItem([T.line("CRED-EMAIL-PASSWORD", login)])
        XCTAssertEqual(item.spans.map(\.tag), ["PII-EMAIL", nil])
    }

    func testATagNamesAnotherCoveredOrKnownGapCategory() {
        assertOnlyError(.tagCategory, secret("A=⟦{CAT:ASSIGN-ENV-STRONG}{G:8}⟧ B=⟦{G:8}⟧"))
        assertOnlyError(.tagCategory, secret("A=⟦{CAT:ORD-ID}{G:8}⟧ B=⟦{G:8}⟧"))
        assertOnlyError(.tagCategory, secret("A=⟦{CAT:NOPE}{G:8}⟧ B=⟦{G:8}⟧"))
        assertOnlyError(.tagCategory, secret("A=⟦{CAT:TOK-JWT}{JWT}⟧ B=⟦{G:8}⟧"))
        assertClean([T.line("TOK-BEARER", "Bearer ⟦{G:16}⟧ then ⟦{CAT:TOK-JWT}{JWT}⟧", row: "bare")])
        assertClean(secret("A=⟦{CAT:GAP-LABEL-DE}{G:8}⟧ B=⟦{G:8}⟧"))
        // A row given with a wrong value still counts as given, so the mistake is reported once.
        assertOnlyError(.rowValue, [T.line("TOK-BEARER", "Bearer ⟦{G:16}⟧ then ⟦{CAT:TOK-JWT}{JWT}⟧", row: "x")])
    }

    // MARK: - Kinds of template

    func testASecretTemplateNeedsAnUntaggedSpan() {
        assertOnlyError(.spanRequirement, secret("export DB_PASSWORD={G:12}"))
        assertOnlyError(.spanRequirement, secret("A=⟦{CAT:GAP-LABEL-DE}{G:8}⟧"))
    }

    func testAnOrdinaryTemplateHasNoSpan() {
        assertOnlyError(.spanRequirement, ordinary("x=⟦{DIGITS:3}⟧"))
    }

    func testPolicyTemplatesMarkPolicySpans() {
        assertOnlyError(.spanRequirement, [T.line("POL-CARD-ROW-LIKE", "row 3: {CARD:visa:4-4-4-4}")])
        assertOnlyError(.spanRequirement, [T.line("POL-EXAMPLE-PHONE", "Example: no number")])
        assertOnlyError(.spanRequirement, [T.line("POL-EXAMPLE-EMAIL", "Input: no address")])
        assertClean([T.line("POL-CARD-ROW-LIKE", "row 3: ⟦{CARD:visa:4-4-4-4}⟧")])
        let taggedRow = "row 3: ⟦{CAT:PII-CARD-4X4}{CARD:visa:4-4-4-4}⟧"
        assertOnlyError(.tagCategory, [T.line("POL-CARD-ROW-LIKE", taggedRow)])
        let phoneTags = [
            "Example: ⟦{PHONE:NANP}⟧", "Example: ⟦{CAT:GAP-PHONE-IN-55}{PHONE:IN-55}⟧",
            "Example: ⟦{CAT:PII-PHONE-BOGUS}{PHONE:NANP}⟧", "Example: ⟦{CAT:PII-EMAIL}{PHONE:NANP}⟧",
            "Example: ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP}⟧ and ⟦{PHONE:NANP}⟧"
        ]
        for item in phoneTags {
            assertOnlyError(.tagCategory, [T.line("POL-EXAMPLE-PHONE", item)])
        }
        assertOnlyError(.tagCategory, [T.line("POL-EXAMPLE-EMAIL", "Input: ⟦{CAT:PII-EMAIL}{EMAIL:example.com}⟧")])
        assertClean([T.line("POL-EXAMPLE-PHONE", "Example: ⟦{CAT:PII-PHONE-NANP}{PHONE:NANP:dash}⟧")])
        assertOnlyError(.emailPlacement, [T.line("POL-EXAMPLE-EMAIL", "Input: ⟦{EMAIL:careers}⟧")])
        assertOnlyError(.emailPlacement, [T.line("POL-EXAMPLE-EMAIL", "Input: ⟦{EMAIL:example.Com}⟧")])
    }

    func testAnOtherTemplateMayNotTagItsSpans() {
        let item = "key ⟦{CAT:PII-EMAIL}{EMAIL:example.com}⟧ and ⟦{B64:40}⟧"
        assertOnlyError(.tagCategory, [T.line("OTHER", item, extra: ", \"shape\": \"x\"")], split: .heldOut)
    }

    // MARK: - EMAIL and PHONE

    func testEmailIsTheWholeContentOfASpanOfAnEmailCategory() {
        assertOnlyError(.emailPlacement, [T.line("PII-EMAIL", "mail {EMAIL:example.com} ⟦{G:8}⟧")])
        assertOnlyError(.emailPlacement, [T.line("PII-EMAIL", "mail ⟦x {EMAIL:example.com}⟧")])
        assertOnlyError(.emailPlacement, secret("A=⟦{EMAIL:example.com}⟧"))
        // EMAIL outside a span is wrong in any category, so it is reported even when the category is unknown.
        let unknown = T.read([T.line("ORD-NOPE", "mail {EMAIL:example.com}")])
        XCTAssertEqual(unknown.errors.map(\.rule), [.unknownCategory, .emailPlacement])
    }

    func testEmailEndingsDependOnTheSpanCategory() {
        func email(_ category: String, _ ending: String) -> [String] {
            [T.line(category, "mail ⟦{EMAIL:" + ending + "}⟧ today")]
        }
        assertClean(email("PII-EMAIL", "example.com"))
        assertClean(email("PII-EMAIL", "CO.UK"))
        assertOnlyError(.emailPlacement, email("PII-EMAIL", "Example.com"))
        assertOnlyError(.emailPlacement, email("PII-EMAIL", "careers"))
        assertClean(email("GAP-EMAIL-UNLISTED-ENDING", "careers"))
        assertClean(email("GAP-EMAIL-UNLISTED-ENDING", "CAREERS"))
        assertOnlyError(.emailPlacement, email("GAP-EMAIL-UNLISTED-ENDING", "io"))
        assertClean(email("GAP-EMAIL-MIXED-CASE", "example.Com"))
        assertClean(email("GAP-EMAIL-MIXED-CASE", "co.Uk"))
        assertOnlyError(.emailPlacement, email("GAP-EMAIL-MIXED-CASE", "Example.com"))
        assertOnlyError(.emailPlacement, email("GAP-EMAIL-MIXED-CASE", "CO.uk"))
        assertOnlyError(.emailPlacement, email("GAP-EMAIL-MIXED-CASE", "example.com"))
    }

    func testPhoneIsTheWholeContentOfASpanOfItsCategory() {
        assertOnlyError(.phonePlacement, [T.line("PII-PHONE-NANP", "call {PHONE:NANP} or ⟦{PHONE:NANP}⟧")])
        assertOnlyError(.phonePlacement, [T.line("PII-PHONE-NANP", "call ⟦1 {PHONE:NANP}⟧")])
        assertOnlyError(.phonePlacement, [T.line("POL-EXAMPLE-PHONE", "Example: ⟦{CAT:PII-PHONE-FR}{PHONE:NANP}⟧")])
        assertClean([T.line("POL-EXAMPLE-PHONE", "Example: ⟦{CAT:PII-PHONE-LABEL-EN}{PHONE:LABEL}⟧")])
    }

    func testEveryPhoneFormatIsAllowedOnlyInItsCategories() {
        let labelGaps = ["HI", "DE", "ES", "FR", "PT", "JA", "RU"].map { "GAP-PHONE-LABEL-\($0)" }
        let table: [(placeholder: String, allowed: [String])] = [
            ("PHONE:INTL", ["PII-PHONE-INTL"]),
            ("PHONE:INTL:short", ["PII-PHONE-INTL"]),
            ("PHONE:NANP:dot", ["PII-PHONE-NANP"]),
            ("PHONE:IN-PREFIXED:plus91", ["PII-PHONE-IN-PREFIXED"]),
            ("PHONE:NATIONAL-0:paren", ["PII-PHONE-NATIONAL-0"]),
            ("PHONE:INTL-00", ["PII-PHONE-INTL-00"]),
            ("PHONE:FR", ["PII-PHONE-FR"]),
            ("PHONE:IN-BARE10", ["PII-PHONE-IN-BARE10"]),
            ("PHONE:LABEL:cn", ["PII-PHONE-LABEL-EN", "PII-PHONE-LABEL-DE", "PII-PHONE-LABEL-ZH"]),
            ("PHONE:NANP-SPACED:one", ["GAP-PHONE-NANP-SPACED"]),
            ("PHONE:INTL-DOTS", ["GAP-PHONE-INTL-DOTS"]),
            ("PHONE:NANP-BARE", ["GAP-PHONE-NANP-BARE"]),
            ("PHONE:IN-55", ["GAP-PHONE-IN-55"] + labelGaps),
            ("PHONE:IN-55:hyphen", ["GAP-PHONE-IN-55"])
        ]
        let everyPhoneCategory = Categories.covered.filter { $0.hasPrefix("PII-PHONE-") }
            + Categories.knownGap.filter { $0.hasPrefix("GAP-PHONE-") }
        for (placeholder, allowed) in table {
            for category in everyPhoneCategory {
                let lines = [T.line(category, "call ⟦{\(placeholder)}⟧")]
                if allowed.contains(category) {
                    assertClean(lines)
                } else {
                    assertOnlyError(.phonePlacement, lines)
                }
            }
        }
    }

    func testPhoneStylesAreChecked() {
        let valid: [(String, [String])] = [
            ("NANP", ["dash", "dot", "paren", "one"]), ("IN-PREFIXED", ["plus91", "91", "0"]),
            ("NATIONAL-0", ["plain", "paren"]), ("LABEL", ["grouped", "plus", "cn"]),
            ("NANP-SPACED", ["plain", "paren", "one"]), ("IN-55", ["space", "hyphen"]), ("INTL", ["short"])
        ]
        for (format, styles) in valid {
            for style in styles {
                XCTAssertNotNil(PhoneFormat(rawValue: format)?.styles.firstIndex(of: style), "\(format):\(style)")
            }
        }
        assertOnlyError(.argument, [T.line("PII-PHONE-NANP", "call ⟦{PHONE:NANP:plain}⟧")])
        assertOnlyError(.argument, [T.line("PII-PHONE-FR", "call ⟦{PHONE:FR:x}⟧")])
        assertOnlyError(.argument, [T.line("PII-PHONE-INTL-00", "call ⟦{PHONE:INTL-00:short}⟧")])
    }

    // MARK: - PEM-PRIVATE-CUT

    func testACutPemItemEndsWithItsOwnSpan() {
        let cut = pemBegin + "\n⟦{B64:64}\n{B64:20}⟧"
        assertClean([T.line("PEM-PRIVATE-CUT", cut, row: "bare")])
        assertOnlyError(.pemCutEnd, [T.line("PEM-PRIVATE-CUT", cut + "\n(cut off)", row: "bare")])
        assertOnlyError(.pemCutEnd, [T.line("PEM-PRIVATE-CUT", cut + " {DIGITS:2}", row: "bare")])
        let trailingTag = pemBegin + "\n⟦{B64:64}⟧\nsent by ⟦{CAT:PII-EMAIL}{EMAIL:example.com}⟧"
        assertOnlyError(.pemCutEnd, [T.line("PEM-PRIVATE-CUT", trailingTag, row: "bare")])
        let taggedCut = "Bearer ⟦{G:16}⟧ key ⟦{CAT:PEM-PRIVATE-CUT}{B64:64}⟧ (rest lost)"
        assertOnlyError(.pemCutEnd, [T.line("TOK-BEARER", taggedCut, row: "bare")])
        let twoCuts = pemBegin + "\n⟦{B64:64}⟧\nand later\n" + pemBegin + "\n⟦{B64:20}⟧"
        assertOnlyError(.pemCutEnd, [T.line("PEM-PRIVATE-CUT", twoCuts, row: "bare")])
        // A misplaced tag after the span produces no text, so it is reported once, as a misplaced tag.
        assertOnlyError(.tagPosition, [T.line("PEM-PRIVATE-CUT", cut + "{CAT:PII-EMAIL}", row: "bare")])
        assertClean([T.line("PEM-PRIVATE", pemBegin + "\n⟦{B64:64}⟧\n" + pemEnd + "\nthat was the key", row: "bare")])
    }
}
