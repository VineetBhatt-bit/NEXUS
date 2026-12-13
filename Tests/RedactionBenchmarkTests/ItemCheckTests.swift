// Copyright (c) 2026 Vineet Bhatt
// Unit tests of the item checks (TEMPLATE_FORMAT.md, "Item checks") on synthetic generated items.
// Items are written with ⟦ ⟧ around their spans; no real secret appears here.

import XCTest

final class ItemCheckTests: XCTestCase {
    /// An item from marked text. Each span takes the next category; `kind` applies to every span.
    private func item(_ marked: String, _ categories: [String], kind: GeneratedSpan.Kind = .secret) -> GeneratedItem {
        markedItem(marked, categories, kind: kind)
    }

    // MARK: - 1. The 4-character rule

    func testTheFourCharacterRule() {
        let category = ["ASSIGN-ENV-STRONG"]
        XCTAssertTrue(ItemChecks.passesFourCharacterRule(item("key ⟦abcd1234⟧ end", category)))
        XCTAssertFalse(ItemChecks.passesFourCharacterRule(item("abcd ⟦abcd1234⟧", category)))
        XCTAssertFalse(ItemChecks.passesFourCharacterRule(item("⟦abcd1234⟧ x1234", category)))
        // The two sides are not joined: "zzb" and "c12z" would only hold "bc12" if they were.
        XCTAssertTrue(ItemChecks.passesFourCharacterRule(item("zzb⟦bc12⟧c12z", category)))
        // Line breaks are removed from the span and from the context.
        XCTAssertFalse(ItemChecks.passesFourCharacterRule(item("⟦ab\ncd⟧ abcd", category)))
        XCTAssertFalse(ItemChecks.passesFourCharacterRule(item("ab\ncd ⟦wxabcdyz⟧", category)))
        // The mask string, compared without regard to case.
        XCTAssertFalse(ItemChecks.passesFourCharacterRule(item("x ⟦q9EDACz⟧", category)))
        // A short span is compared whole.
        XCTAssertFalse(ItemChecks.passesFourCharacterRule(item("pin 42 is ⟦42⟧", category)))
        XCTAssertTrue(ItemChecks.passesFourCharacterRule(item("pin 4 2 is ⟦42⟧", category)))
        // Another span's value is context.
        let two = item("⟦abcd1⟧ and ⟦xabcd⟧", ["ASSIGN-ENV-STRONG", "ASSIGN-ENV-STRONG"])
        XCTAssertFalse(ItemChecks.passesFourCharacterRule(two))
    }

    // MARK: - 2. Example lines

    func testExampleLinesAreJudgedLineByLine() {
        func passes(_ marked: String, _ category: String) -> Bool {
            ItemChecks.passesExampleLines(item(marked, [category]), templateCategory: category)
        }
        XCTAssertFalse(passes("Input: ⟦ab@cd.io⟧", "PII-EMAIL"))
        XCTAssertFalse(passes("  examples of ⟦ab@cd.io⟧", "PII-EMAIL"))
        XCTAssertFalse(passes("\tEXPLANATION: ⟦x⟧", "PII-PHONE-NANP"))
        XCTAssertTrue(passes("Mail ⟦ab@cd.io⟧", "PII-EMAIL"))
        XCTAssertTrue(passes("Example 1:\nmail ⟦ab@cd.io⟧", "PII-EMAIL"))
        XCTAssertFalse(passes("Output: x = ⟦k9⟧", "ASSIGN-ENV-STRONG"))
        // Credential flags and tokens are scored on any line.
        XCTAssertTrue(passes("Input: --password ⟦k9⟧", "CRED-FLAG"))
        XCTAssertTrue(passes("Input: ghp_⟦k9⟧", "TOK-GITHUB-CLASSIC"))
    }

    func testPolicyAndExampleLineGapSpansStartOnAnExampleLine() {
        let policy = item("Input: email = \"⟦ab@cd.io⟧\"", ["POL-EXAMPLE-EMAIL"], kind: .policy)
        XCTAssertTrue(ItemChecks.passesExampleLines(policy, templateCategory: "POL-EXAMPLE-EMAIL"))
        let notExample = item("email = \"⟦ab@cd.io⟧\"", ["POL-EXAMPLE-EMAIL"], kind: .policy)
        XCTAssertFalse(ItemChecks.passesExampleLines(notExample, templateCategory: "POL-EXAMPLE-EMAIL"))
        let taggedPhone = item("Example 2: ⟦415-555-0132⟧", ["PII-PHONE-NANP"], kind: .policy)
        XCTAssertTrue(ItemChecks.passesExampleLines(taggedPhone, templateCategory: "POL-EXAMPLE-PHONE"))
        let gap = item("Output: password = \"⟦k9⟧\"", ["GAP-ASSIGN-EXAMPLE-LINE"])
        XCTAssertTrue(ItemChecks.passesExampleLines(gap, templateCategory: "GAP-ASSIGN-EXAMPLE-LINE"))
        let gapElsewhere = item("password = \"⟦k9⟧\"", ["GAP-ASSIGN-EXAMPLE-LINE"])
        XCTAssertFalse(ItemChecks.passesExampleLines(gapElsewhere, templateCategory: "GAP-ASSIGN-EXAMPLE-LINE"))
    }

    // MARK: - 3. Context values

    func testContextValueCategories() {
        for category in ["CRED-FLAG", "ASSIGN-ENV-STRONG", "TOK-BEARER", "GAP-LABEL-DE", "GAP-ASSIGN-SHORT-NUMERIC"] {
            XCTAssertTrue(ItemChecks.holdsContextValue(category), category)
        }
        for category in ["GAP-PHONE-IN-55", "GAP-JWE", "GAP-ID-SSN", "TOK-GITHUB-CLASSIC", "PII-EMAIL", "ORD-ID"] {
            XCTAssertFalse(ItemChecks.holdsContextValue(category), category)
        }
    }

    func testContextValuesAvoidOtherRulesShapes() {
        let allowed = ["kX7mQ2pL9vR4", "a1234567", "ab12345678", "bot", "GB82WEST123", "xGB82WEST12345698765432",
                       "a@b", "yourself1"]
        for value in allowed {
            XCTAssertTrue(ItemChecks.isContextValueAllowed(value, category: "ASSIGN-ENV-STRONG"), value)
        }
        let rejected = [
            "kAKIAx9Q", "WA.ME/1234", "xbot5yz", "12345678", "1234-5678", "(415) 555-01", "x 12345678 y",
            "GB82WEST12345698765432", "GB82 WEST 1234 5698", "a@b.io", "a @ b.io", "${X}", "$abc", "?", "{0}",
            "{name}", "%s", "%(x)", "@user", ":id", "\\(x)", "<key>", "abc...", "xxxx", "****", "changeme",
            "CHANGEME", "YOUR_API_KEY", "MY_TOKEN", "your-key", "your", "eyJabc", "ghp_x"
        ]
        for value in rejected {
            XCTAssertFalse(ItemChecks.isContextValueAllowed(value, category: "ASSIGN-ENV-STRONG"), value)
        }
        XCTAssertTrue(ItemChecks.isContextValueAllowed("$token", category: "GAP-ASSIGN-REFERENCE-LOOKALIKE"))
        XCTAssertFalse(ItemChecks.isContextValueAllowed("kX7mQ2pL9vR4", category: "GAP-ASSIGN-REFERENCE-LOOKALIKE"))
    }

    // MARK: - 4. Category checks

    func testCardRows() {
        let ordinary = "ORD-CARD-ROW"
        func passes(_ text: String) -> Bool {
            ItemChecks.passesCategoryChecks(item(text, []), templateCategory: ordinary)
        }
        XCTAssertFalse(passes("row 4111 1111 1111 1111"))
        XCTAssertFalse(passes("row 4111  1111  1111  1111"))
        XCTAssertTrue(passes("row 1111 2222 3333 4444"))
        XCTAssertTrue(passes("row 4111 1111 1111 1112"))
        XCTAssertTrue(passes("id 54111 1111 1111 1111"))
        let policy = "POL-CARD-ROW-LIKE"
        let passing = item("row ⟦4111 1111 1111 1111⟧", [policy], kind: .policy)
        XCTAssertTrue(ItemChecks.passesCategoryChecks(passing, templateCategory: policy))
        let failing = item("row ⟦4111 1111 1111 1112⟧", [policy], kind: .policy)
        XCTAssertFalse(ItemChecks.passesCategoryChecks(failing, templateCategory: policy))
    }

    func testLabelsAreKeptAwayFromUnlabelledNumbers() {
        func passes(_ marked: String, _ category: String) -> Bool {
            ItemChecks.passesCategoryChecks(item(marked, [category]), templateCategory: category)
        }
        XCTAssertFalse(passes("card ⟦4111 1111 1111 1111⟧", "PII-CARD-4X4"))
        XCTAssertFalse(passes("CC: ⟦4111 1111 1111 1111⟧", "PII-CARD-4X4"))
        XCTAssertTrue(passes("Paid with ⟦4111 1111 1111 1111⟧", "PII-CARD-4X4"))
        XCTAssertTrue(passes("discard ⟦4111 1111 1111 1111⟧", "PII-CARD-4X4"))
        for label in ["Phone:", "telephone", "mob no", "mob. no:", "cell-number", "ph:", "Telefon:", "Handy", "fax",
                      "contact", "WhatsApp", "phone no.", "手机"] {
            XCTAssertFalse(passes(label + " ⟦415-555-0132⟧", "PII-PHONE-NANP"), label)
        }
        for text in ["Telefonnummer:", "Phones", "graph", "Call me on", "telly"] {
            XCTAssertTrue(passes(text + " ⟦415-555-0132⟧", "PII-PHONE-NANP"), text)
        }
        XCTAssertFalse(passes("Mobilnummer: phone ⟦98765 43210⟧", "GAP-PHONE-IN-55"))
        XCTAssertFalse(passes("Aadhaar ⟦2345 6789 0123⟧", "PII-AADHAAR"))
        XCTAssertFalse(passes("vid: ⟦234567890123⟧", "GAP-AADHAAR-UNGROUPED"))
        XCTAssertTrue(passes("avid reader ⟦2345 6789 0123⟧", "PII-AADHAAR"))
    }

    func testBearerValues() {
        for value in ["0123456789abcdef", "kX7mQ2pL9vR4abcd", "ABCDEF0123456789", "aB3.cd~ef+gh/ij=k"] {
            XCTAssertTrue(ItemChecks.isHiddenBearerValue(value), value)
        }
        let notHidden = [
            "aaaaaaaaaaaaaaaa", "AbcDefGhiJkl1234", "<token>", "kX7mQ2pL9", "0123456789a", "ab.cd~ef+gh/ij=kl"
        ]
        for value in notHidden {
            XCTAssertFalse(ItemChecks.isHiddenBearerValue(value), value)
        }
        XCTAssertTrue(ItemChecks.isCamelCaseName("AbcDefGhiJkl1234"))
        XCTAssertFalse(ItemChecks.isCamelCaseName("AbcDef12Ghi34"))
        XCTAssertFalse(ItemChecks.isCamelCaseName("kX7mQ2pL9vR4abcd"))
        for value in ["abcdefgh", "123456789012"] {
            XCTAssertTrue(ItemChecks.isPlainBearerValue(value), value)
        }
        for value in ["9876543210", "4111111111111111", "abc123", ""] {
            XCTAssertFalse(ItemChecks.isPlainBearerValue(value), value)
        }
    }

    // MARK: - 5 and 6. Span edges and NFC

    func testSpanEdges() {
        XCTAssertTrue(ItemChecks.passesSpanEdges(item("ghp_⟦abc⟧ next", ["TOK-GITHUB-CLASSIC"])))
        XCTAssertTrue(ItemChecks.passesSpanEdges(item("ghp_⟦abc⟧", ["TOK-GITHUB-CLASSIC"])))
        XCTAssertFalse(ItemChecks.passesSpanEdges(item("ghp_⟦abc⟧x", ["TOK-GITHUB-CLASSIC"])))
        XCTAssertFalse(ItemChecks.passesSpanEdges(item("ghp_⟦abc⟧-x", ["TOK-GITHUB-CLASSIC"])))
        let token = Array("Bearer .eyJa.eyJb.c".unicodeScalars)
        let afterDot = GeneratedItem(scalars: token, spans: [], tokenValues: [8..<token.count])
        XCTAssertFalse(ItemChecks.passesSpanEdges(afterDot))
        let afterSpace = GeneratedItem(scalars: token, spans: [], tokenValues: [7..<token.count])
        XCTAssertTrue(ItemChecks.passesSpanEdges(afterSpace))
    }

    func testNFC() {
        XCTAssertTrue(ItemChecks.isNFC(item("caf\u{E9}", [])))
        XCTAssertFalse(ItemChecks.isNFC(item("cafe\u{301}", [])))
    }
}
