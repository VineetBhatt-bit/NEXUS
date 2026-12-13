// Copyright (c) 2026 Vineet Bhatt
// Unit tests of the template reader on synthetic template lines: files, lines, JSON and fields
// (TEMPLATE_FORMAT.md, "Files" and "Fields"). No real secret appears here; items hold only placeholders.

import Foundation
import XCTest

final class TemplateFileTests: XCTestCase {
    private typealias T = TemplateTestSupport

    private let valid = T.line("ASSIGN-ENV-STRONG", "export DB_PASSWORD=⟦{G:12-20}⟧")
    private let kelvin = "\u{212A}"

    private func read(bytes: [UInt8]) -> TemplateFile {
        TemplateFile.read(Data(bytes), split: .development)
    }

    // MARK: - Files and lines

    func testAValidTemplateIsRead() throws {
        let templates = assertClean([valid])
        let template = try XCTUnwrap(templates.first)
        XCTAssertEqual(template.id, "ASSIGN-ENV-STRONG/x")
        XCTAssertEqual(template.line, 1)
        XCTAssertEqual(template.instances, 6)
        XCTAssertEqual(template.item.spans.count, 1)
    }

    func testAByteOrderMarkIsAnErrorOnAnyLine() {
        let mark: [UInt8] = [0xEF, 0xBB, 0xBF]
        let first = read(bytes: mark + Array(valid.utf8))
        XCTAssertEqual(first.errors.map(\.rule), [.byteOrderMark])
        let line2 = T.line("ORD-ID", "id 42")
        let second = read(bytes: Array(valid.utf8) + [0x0A] + mark + Array(line2.utf8))
        XCTAssertEqual(second.errors.map(\.rule), [.byteOrderMark])
        XCTAssertEqual(second.errors.first?.line, 2)
        // A line holding only a byte-order mark is not a blank line.
        XCTAssertEqual(read(bytes: mark).errors.map(\.rule), [.byteOrderMark])
    }

    func testInvalidUTF8IsAnErrorOnAnyLine() {
        let onTemplate = read(bytes: Array(valid.utf8) + [0x0A, 0xFF, 0xFE])
        XCTAssertEqual(onTemplate.errors.map(\.rule), [.invalidUTF8])
        XCTAssertEqual(onTemplate.errors.first?.line, 2)
        let inComment = read(bytes: Array("# bad ".utf8) + [0xFF])
        XCTAssertEqual(inComment.errors.map(\.rule), [.invalidUTF8])
    }

    func testACarriageReturnAnywhereIsAnError() {
        XCTAssertEqual(read(bytes: Array((valid + "\r\n").utf8)).errors.map(\.rule), [.carriageReturn])
        XCTAssertEqual(read(bytes: Array("# comment\r\n".utf8)).errors.map(\.rule), [.carriageReturn])
        XCTAssertEqual(read(bytes: Array("  \r\n".utf8)).errors.map(\.rule), [.carriageReturn])
        let crlfFile = read(bytes: Array((valid + "\r\n" + T.line("ORD-ID", "id 42") + "\r\n").utf8))
        XCTAssertEqual(crlfFile.errors.map(\.line), [1, 2])
        // A CR inside a line is reported, and the rest of the line is still checked.
        let middle = read(bytes: Array(T.line("ORD-NOPE", "id 42").replacingOccurrences(of: ", ", with: ",\r ").utf8))
        XCTAssertEqual(middle.errors.map(\.rule), [.carriageReturn, .unknownCategory])
    }

    func testBlankAndCommentLinesAreIgnoredAndTheLastLFIsOptional() {
        let templates = assertClean(["", " \t ", "# a comment", valid])
        XCTAssertEqual(templates.first?.line, 4)
        assertClean([valid + "\n"])
    }

    func testOnlySpacesAndTabsMakeABlankLine() {
        assertOnlyError(.notOneObject, ["\u{00A0}"])
    }

    func testAnIndentedHashIsReadAsATemplateAndFails() {
        assertOnlyError(.notOneObject, ["  # not a comment"])
    }

    func testSpacesAndTabsAroundTheObjectAreAllowed() {
        assertClean([" \t" + valid + " \t"])
    }

    func testTwoObjectsOnOneLineAreAnError() {
        assertOnlyError(.notOneObject, [valid + " " + valid])
    }

    func testAnObjectSplitOverTwoLinesFailsOnBothLines() {
        let result = T.read(["{\"id\": \"ORD-ID/x\",", "\"category\": \"ORD-ID\", \"item\": \"id\"}"])
        XCTAssertEqual(result.errors.map(\.line), [1, 2])
        XCTAssertEqual(result.templates, [])
    }

    func testANonObjectLineIsAnError() {
        assertOnlyError(.notOneObject, ["[1, 2]"])
    }

    // MARK: - JSON

    func testADuplicateKeyIsAnErrorThatCarriesTheIDAndStopsNoOtherCheck() throws {
        let line = "{\"id\": \"ORD-ID/x\", \"category\": \"ORD-NOPE\", \"item\": \"a\", "
            + "\"note\": \"1\", \"note\": \"2\"}"
        let result = T.read([line])
        XCTAssertEqual(result.errors.map(\.rule), [.duplicateKey, .idFormat, .unknownCategory])
        XCTAssertEqual(result.errors.first?.templateID, "ORD-ID/x")
        // A key written with an escape is the same key.
        let escaped = "{\"id\": \"ORD-ID/x\", \"category\": \"ORD-ID\", \"item\": \"a\", \"\\u0069tem\": \"b\"}"
        assertOnlyError(.duplicateKey, [escaped])
    }

    func testARawTabInAStringIsASyntaxErrorButEscapesAreFine() {
        assertOnlyError(.jsonSyntax, ["{\"id\": \"ORD-ID/x\", \"category\": \"ORD-ID\", \"item\": \"a\tb\"}"])
        assertClean(["{\"id\": \"ORD-ID/x\", \"category\": \"ORD-ID\", \"item\": \"a\\tb\"}"])
        assertClean(["{\"id\": \"ORD-ID/x\", \"category\": \"ORD-ID\", \"item\": \"a\\u0009b\"}"])
    }

    func testAnUnpairedSurrogateGivesOneErrorAndNoFalseDuplicate() {
        let surrogateID = T.read(["{\"id\": \"ORD-ID/a\\ud800\", \"category\": \"ORD-ID\", \"item\": \"a\"}"])
        XCTAssertEqual(surrogateID.errors.map(\.rule), [.forbiddenCharacter])
        XCTAssertNil(surrogateID.errors.first?.templateID)
        let twoIDs = T.read([
            "{\"id\": \"ORD-ID/a\\ud800\", \"category\": \"ORD-ID\", \"item\": \"a\"}",
            "{\"id\": \"ORD-ID/a\\udc00\", \"category\": \"ORD-ID\", \"item\": \"a\"}"
        ])
        XCTAssertEqual(twoIDs.errors.map(\.rule), [.forbiddenCharacter, .forbiddenCharacter])
    }

    func testAnUnpairedSurrogateIsAnError() {
        let head = "{\"id\": \"ORD-ID/x\", \"category\": \"ORD-ID\", \"item\": "
        assertOnlyError(.forbiddenCharacter, [head + "\"a\\ud800b\"}"])
        assertOnlyError(.forbiddenCharacter, [head + "\"a\\udc00\"}"])
        assertOnlyError(.forbiddenCharacter, [head + "\"a\\ud800\\u0041\"}"])
        let pair = try? XCTUnwrap(assertClean([head + "\"a\\ud83d\\ude00\"}"]).first)
        XCTAssertEqual(pair?.item.parts, [.context(.text("a\u{1F600}"))])
    }

    func testTheJSONReaderFollowsRFC8259() {
        let malformed = [
            "{\"id\": \"a\\x\"}", "{\"id\": \"a", "{\"id\": \"a\",}", "{\"id\" \"a\"}", "{\"id\": 01}", "{\"id\": +1}",
            "{\"id\": .5}", "{\"id\": 1.}", "{\"id\": 1e}", "{\"id\": nul}", "{\"id\": True}", "{\"id\": \"\\u12\"}",
            "{\"id\": [1,]}", "{", "{\"id\": \"a\"" + String(repeating: "[", count: 0)
        ]
        for line in malformed {
            guard case .failure(.syntax) = StrictJSONLine.parseObject(line) else {
                XCTFail("should be a syntax error: \(line)")
                continue
            }
        }
        let deep = "{\"a\": " + String(repeating: "[", count: 70) + String(repeating: "]", count: 70) + "}"
        guard case .failure(.syntax) = StrictJSONLine.parseObject(deep) else {
            return XCTFail("nesting deeper than 64 should fail")
        }
        let escapes = "{\"k\": \"\\/\\b\\f\\n\\r\\t\\\"\\\\\\u00e9\", "
            + "\"n\": -0.5e+3, \"t\": true, \"f\": false, \"z\": null}"
        guard case .success(let object) = StrictJSONLine.parseObject(escapes) else {
            return XCTFail("valid JSON should parse")
        }
        XCTAssertEqual(object.members.map(\.value), [
            .string("/\u{08}\u{0C}\n\r\t\"\\\u{E9}"), .number("-0.5e+3"), .bool(true), .bool(false), .null
        ])
    }

    // MARK: - Fields

    func testAnUnknownFieldIsAnErrorThatCarriesTheID() {
        let result = T.read([T.line("ORD-ID", "id 42", extra: ", \"seed\": \"7\"")])
        XCTAssertEqual(result.errors.map(\.rule), [.unknownField])
        XCTAssertEqual(result.errors.first?.templateID, "ORD-ID/x")
    }

    func testRequiredFieldsMustBePresent() {
        assertOnlyError(.missingField, ["{\"id\": \"ORD-ID/x\", \"category\": \"ORD-ID\"}"])
    }

    func testNullIsNeverAllowed() {
        assertOnlyError(.nullValue, [T.line("ORD-ID", "id 42", extra: ", \"note\": null")])
    }

    func testFieldsMustBeStrings() {
        assertOnlyError(.fieldType, ["{\"id\": \"ORD-ID/x\", \"category\": \"ORD-ID\", \"item\": \"a\", \"note\": 3}"])
        assertOnlyError(.fieldType, ["{\"id\": \"ORD-ID/x\", \"category\": \"ORD-ID\", \"item\": [\"a\"]}"])
    }

    func testOnlyTheItemMustBeNonEmpty() {
        assertOnlyError(.emptyField, [T.line("ORD-ID", "")])
        assertClean([T.line("ORD-ID", "id 42", extra: ", \"note\": \"\"")])
        assertClean([T.line("ORD-ID", "id 42", source: "")])
        assertOnlyError(.sourceRequired, [T.line("ASSIGN-ENV-STRONG", "export DB_PASSWORD=⟦{G:12}⟧", source: "")])
    }

    func testTheIDStartsWithTheCategoryAndUsesAllowedCharacters() {
        let bad = [
            "ORD-CONSTANT/x", "ORD-ID/a b", "ORD-ID/", "ORD-ID/a#1", "ORD-ID", "ord-id/x", "ORD-ID/é", "ORD-ID/１"
        ]
        for id in bad {
            assertOnlyError(.idFormat, [T.line("ORD-ID", "id 42", id: id)])
        }
        assertClean([T.line("ORD-ID", "id 42", id: "ORD-ID/log.v2_a-b/c")])
    }

    func testADuplicateIDNamesBothLinesEvenWhenALineHasOtherErrors() throws {
        let result = T.read([T.line("ORD-ID", "id 1"), T.line("ORD-ID", "id 2")])
        XCTAssertEqual(result.errors.map(\.rule), [.duplicateID])
        let error = try XCTUnwrap(result.errors.first)
        XCTAssertEqual(error.line, 2)
        XCTAssertTrue(error.detail.contains("line 1"), error.detail)
        let afterInvalid = T.read([T.line("ORD-ID", "id {"), T.line("ORD-ID", "id 42")])
        XCTAssertEqual(afterInvalid.errors.map(\.rule), [.badPlaceholder, .duplicateID])
    }

    func testTheDroppedLabelLanguagesAreUnknownCategories() {
        // The owner kept Hindi as the one non-English label language (PROTOCOL.md, Appendix A, 2026-12-13).
        assertClean([T.line("GAP-LABEL-HI", "पासवर्ड: ⟦{G:12}⟧")])
        for language in ["DE", "ES", "FR", "PT", "ZH", "JA", "RU"] {
            assertOnlyError(.unknownCategory, [T.line("GAP-LABEL-" + language, "x: ⟦{G:12}⟧")])
        }
        for language in ["DE", "ES", "FR", "PT", "JA", "RU"] {
            assertOnlyError(.unknownCategory, [T.line("GAP-PHONE-LABEL-" + language, "x: ⟦{G:12}⟧")])
        }
    }

    func testOnlyAppendixATemplateCategoriesAreAccepted() {
        assertOnlyError(.unknownCategory, [T.line("ORD-NOPE", "id 42")])
        assertOnlyError(.unknownCategory, [T.line("SRC-FIXTURE", "id 42")])
        assertOnlyError(.unknownCategory, [T.line("OTHER-AWS-SECRET-KEY", "key ⟦{B64:40}⟧")])
        assertOnlyError(.unknownCategory, [T.line("ord-id", "id 42")])
        // An unknown category does not also give errors for the fields that depend on it,
        // but a row value that is wrong in every category is still reported.
        assertOnlyError(.unknownCategory, [T.line("ORD-NOPE", "id 42", row: "bare", extra: ", \"shape\": \"x\"")])
        let typo = T.read([T.line("TOK-GITHUB-CLASIC", "ghp_⟦{ALNUM:36}⟧", row: "prose")])
        XCTAssertEqual(typo.errors.map(\.rule), [.unknownCategory, .rowValue])
    }

    func testCategoriesIDsAndTagsAreComparedAsScalars() {
        // U+212A KELVIN SIGN is canonically equal to K, so Swift's string comparison would accept it.
        let category = "TO" + kelvin + "-SLACK"
        assertOnlyError(.unknownCategory, [T.line(category, "xoxb-⟦{ALNUM:20}⟧", row: "bare")])
        assertOnlyError(.idFormat, [T.line("TOK-SLACK", "xoxb-⟦{ALNUM:20}⟧", id: category + "/x", row: "bare")])
        let tag = "A=⟦{CAT:PII-BAN" + kelvin + "-ACCOUNT}{G:8}⟧ B=⟦{G:8}⟧"
        assertOnlyError(.argument, [T.line("ASSIGN-ENV-STRONG", tag)])
    }

    func testOtherIsHeldOutOnlyAndNeedsASpanAndAShape() {
        let other = T.line("OTHER", "key ⟦{B64:40}⟧", extra: ", \"shape\": \"A key in prose\"")
        assertOnlyError(.otherOutsideHeldOut, [other])
        assertClean([other], split: .heldOut)
        assertOnlyError(.shapeRequired, [T.line("OTHER", "key ⟦{B64:40}⟧")], split: .heldOut)
        let emptyShape = T.line("OTHER", "key ⟦{B64:40}⟧", extra: ", \"shape\": \"\"")
        assertOnlyError(.shapeRequired, [emptyShape], split: .heldOut)
        assertOnlyError(.shapeNotAllowed, [T.line("ORD-ID", "id 42", extra: ", \"shape\": \"x\"")])
        assertOnlyError(.shapeNotAllowed, [T.line("ORD-ID", "id 42", extra: ", \"shape\": \"\"")])
        let noSpan = T.line("OTHER", "no span here", extra: ", \"shape\": \"x\"")
        assertOnlyError(.spanRequirement, [noSpan], split: .heldOut)
        let withRow = T.line("OTHER", "key ⟦{B64:40}⟧", row: "bare", extra: ", \"shape\": \"x\"")
        assertOnlyError(.rowNotAllowed, [withRow], split: .heldOut)
    }

    func testAShapeThatStartsWithAnOtherIDMustNameAnAppendixARow() {
        let known = T.line("OTHER", "key ⟦{B64:40}⟧", extra: ", \"shape\": \"OTHER-AWS-SECRET-KEY: a key in prose\"")
        assertClean([known], split: .heldOut)
        let unknown = T.line("OTHER", "key ⟦{B64:40}⟧", extra: ", \"shape\": \"OTHER-API-SECRET: a key\"")
        assertOnlyError(.shapeID, [unknown], split: .heldOut)
        let comma = T.line("OTHER", "key ⟦{B64:40}⟧", extra: ", \"shape\": \"OTHER-AWS-SECRET-KEY, a key in prose\"")
        assertClean([comma], split: .heldOut)
        let plural = T.line("OTHER", "key ⟦{B64:40}⟧", extra: ", \"shape\": \"OTHER-AWS-SECRET-KEYS in prose\"")
        assertOnlyError(.shapeID, [plural], split: .heldOut)
    }

    func testRowIsRequiredExactlyForTwoRowCategories() {
        let token = "token ghp_⟦{ALNUM:36}⟧"
        assertOnlyError(.rowRequired, [T.line("TOK-GITHUB-CLASSIC", token)])
        assertOnlyError(.rowRequired, [T.line("WEBHOOK-SLACK", "hooks.slack.com/services/⟦{ALNUM:24}⟧")])
        assertClean([T.line("TOK-GITHUB-CLASSIC", token, row: "bare")])
        assertClean([T.line("TOK-GITHUB-CLASSIC", "note = \"ghp_⟦{ALNUM:36}⟧\"", row: "assigned")])
        assertOnlyError(.rowValue, [T.line("TOK-GITHUB-CLASSIC", token, row: "prose")])
        assertOnlyError(.rowValue, [T.line("TOK-GITHUB-CLASSIC", token, row: "")])
        assertOnlyError(.rowNotAllowed, [T.line("ASSIGN-ENV-STRONG", "export DB_PASSWORD=⟦{G:12}⟧", row: "bare")])
        assertOnlyError(.rowNotAllowed, [T.line("GAP-TOK-SLACK-OTHER", "xoxe-⟦{ALNUM:20}⟧", row: "bare")])
        assertOnlyError(.rowNotAllowed, [T.line("ORD-ID", "id 42", row: "bare")])
    }

    func testInstancesIsAWholeNumberFromOneToFifty() {
        for bad in ["6.0", "0", "51", "-1", "1e1"] {
            assertOnlyError(.instances, [T.line("ORD-ID", "id {DIGITS:5}", extra: ", \"instances\": \(bad)")])
        }
        assertOnlyError(.fieldType, [T.line("ORD-ID", "id {DIGITS:5}", extra: ", \"instances\": \"6\"")])
        assertOnlyError(.nullValue, [T.line("ORD-ID", "id {DIGITS:5}", extra: ", \"instances\": null")])
        let templates = assertClean([T.line("ORD-ID", "id {DIGITS:5}", extra: ", \"instances\": 50")])
        XCTAssertEqual(templates.first?.instances, 50)
    }

    func testInstancesDefaultsToSixWithAPlaceholderAndOneWithout() {
        let templates = assertClean([
            T.line("ORD-ID", "id {DIGITS:5}", id: "ORD-ID/a"),
            T.line("ORD-ID", "id 42", id: "ORD-ID/b"),
            T.line("ORD-ID", "id {CHOICE:a|b}", id: "ORD-ID/c"),
            T.line("ORD-ID", "id 42", id: "ORD-ID/d", extra: ", \"instances\": 1")
        ])
        XCTAssertEqual(templates.map(\.instances), [6, 1, 6, 1])
        assertOnlyError(.instances, [T.line("ORD-ID", "id 42", extra: ", \"instances\": 2")])
    }

    func testACategoryTagIsNotAPlaceholderForInstances() throws {
        let tagOnly = "⟦{CAT:GAP-LABEL-HI}abcdefgh⟧ and ⟦ijklmnop⟧"
        let template = try XCTUnwrap(assertClean([T.line("ASSIGN-ENV-STRONG", tagOnly)]).first)
        XCTAssertEqual(template.instances, 1)
        assertOnlyError(.instances, [T.line("ASSIGN-ENV-STRONG", tagOnly, extra: ", \"instances\": 3")])
    }

    func testSourceIsRequiredForCoveredAndKnownGapCategoriesOnly() {
        assertOnlyError(.sourceRequired, [T.line("ASSIGN-ENV-STRONG", "export DB_PASSWORD=⟦{G:12}⟧", source: nil)])
        assertOnlyError(.sourceRequired, [T.line("GAP-LABEL-HI", "पासवर्ड: ⟦{G:12}⟧", source: nil)])
        assertClean([T.line("ORD-ID", "id 42", source: nil)])
        assertClean([T.line("POL-EXAMPLE-EMAIL", "Input: ⟦{EMAIL:example.com}⟧", source: nil)])
    }

    // MARK: - Reporting

    func testEveryLineIsCheckedAndErrorsComeInFileOrder() {
        let result = T.read([
            T.line("ORD-ID", "id {", id: "ORD-ID/a"),
            valid,
            T.line("ORD-NOPE", "id 42", id: "ORD-NOPE/b"),
            "not json"
        ])
        XCTAssertEqual(result.errors.map(\.line), [1, 3, 4])
        XCTAssertEqual(result.errors.map(\.rule), [.badPlaceholder, .unknownCategory, .notOneObject])
        XCTAssertEqual(result.errors.first?.templateID, "ORD-ID/a")
        XCTAssertEqual(result.templates.map(\.id), ["ASSIGN-ENV-STRONG/x"])
    }

    func testEveryErrorInOneTemplateIsReportedInOrder() {
        let line = T.line("ORD-ID", "x\u{2028}{ALNUM:2} {G:7} ⟦{DIGITS:3}⟧", row: "bare", extra: ", \"seed\": \"1\"")
        let result = T.read([line])
        let expected: [TemplateRule] = [
            .unknownField, .rowNotAllowed, .forbiddenCharacter, .length, .length, .spanRequirement
        ]
        XCTAssertEqual(result.errors.map(\.rule), expected)
        XCTAssertTrue(result.errors.allSatisfy { $0.templateID == "ORD-ID/x" })
        // A wrong placeholder does not hide the rules that do not depend on it.
        let email = T.read([T.line("PII-EMAIL", "mail {EMAIL:example.com} {G:7}")])
        XCTAssertEqual(email.errors.map(\.rule), [.length, .spanRequirement, .emailPlacement])
    }

    func testALineWithAFileErrorGivesNoTemplate() {
        let mark = read(bytes: [0xEF, 0xBB, 0xBF] + Array(valid.utf8))
        XCTAssertEqual(mark.templates, [])
        let crlf = read(bytes: Array((valid + "\r\n").utf8))
        XCTAssertEqual(crlf.templates, [])
    }
}
