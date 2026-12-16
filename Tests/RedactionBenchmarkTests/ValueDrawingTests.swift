// Copyright (c) 2026 Vineet Bhatt
// Unit tests of the generator's random draws and value classes (TEMPLATE_FORMAT.md, "Placeholder classes" and
// "Generation"). Values are generated in memory and checked by shape; none is written anywhere.
// Where a test needs a reference, it states it here (alphabets, the card table, signature lengths) or uses values
// computed independently in Python, rather than reading the generator's own tables.

import Foundation
import XCTest

final class ValueDrawingTests: XCTestCase {
    private func valueClass(_ name: String, _ arguments: String...) throws -> ValueClass {
        try Placeholders.make(className: name, arguments: arguments).get()
    }

    /// One value for each item k = 1, 2, …, `count`, each from its own item stream, as the generator draws them.
    private func draws(_ valueClass: ValueClass, count: Int = 400, seed: UInt64 = 7) throws -> [DrawnValue] {
        try (1...count).map { itemNumber in
            var stream = DrawStream(split: .development, seed: seed, templateID: "TEST/x", itemNumber: itemNumber)
            return try ValueDrawer.draw(valueClass, stream: &stream)
        }
    }

    private func scalars(_ text: String) -> [Unicode.Scalar] {
        Array(text.unicodeScalars)
    }

    private func digits(_ text: String) -> [Int] {
        text.unicodeScalars.compactMap { ("0"..."9").contains($0) ? Int($0.value - 48) : nil }
    }

    private func set(_ text: String) -> Set<Unicode.Scalar> {
        Set(text.unicodeScalars)
    }

    private let upperLetters = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZ".unicodeScalars)
    private let lowerLetters = Set("abcdefghijklmnopqrstuvwxyz".unicodeScalars)
    private let decimalDigits = Set("0123456789".unicodeScalars)
    private let base64urlCharacters = Set(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_".unicodeScalars
    )

    // MARK: - Random draws

    func testSplitMix64MatchesTheReferenceImplementation() {
        // Reference values from Vigna's splitmix64.c, recomputed independently in Python for this test.
        var generator = SplitMix64(state: 0)
        let expected: [UInt64] = [
            0xE220_A839_7B1D_CDAF, 0x6E78_9E6A_A1B9_65F4, 0x06C4_5D18_8009_454F, 0xF88B_B8A8_724C_81EC
        ]
        XCTAssertEqual((0..<4).map { _ in generator.next() }, expected)
    }

    func testEachItemStreamIsSeededAsTheFormatSays() {
        // SHA-256 of "nexus-redaction-v1|<split>|<seed>|<id>|<k>", first 8 bytes big-endian, computed in Python.
        let development = DrawStream.initialState(split: .development, seed: 42, templateID: "ORD-ID/x", itemNumber: 1)
        XCTAssertEqual(development, 0x4E27_1044_5C66_30C2)
        let heldOut = DrawStream.initialState(split: .heldOut, seed: 42, templateID: "ORD-ID/x", itemNumber: 1)
        XCTAssertEqual(heldOut, 0xBEB0_658D_EBAB_D954)
        let largest = DrawStream.initialState(split: .development, seed: .max, templateID: "ORD-ID/x", itemNumber: 3)
        XCTAssertEqual(largest, 0x3FE0_F1FB_82F0_1C10)
        var stream = DrawStream(split: .development, seed: 42, templateID: "ORD-ID/x", itemNumber: 1)
        XCTAssertEqual(stream.next(), 0x9FC4_8BE6_BB74_2147)
        XCTAssertEqual(stream.next(), 0x2D54_4F06_1D0F_3899)
        var heldOutStream = DrawStream(split: .heldOut, seed: 42, templateID: "ORD-ID/x", itemNumber: 1)
        XCTAssertEqual(heldOutStream.next(), 0xEB39_DBD2_37CE_B2D7)
        var largestStream = DrawStream(split: .development, seed: .max, templateID: "ORD-ID/x", itemNumber: 3)
        XCTAssertEqual(largestStream.next(), 0x683B_5989_ADA4_62B2)
        XCTAssertEqual(largestStream.itemNumber, 3)
    }

    func testRejectionSamplingDiscardsTheBiasedValues() {
        // For bound 3 * 2^62, 2^64 mod bound is 2^62, so values under 2^62 are drawn again.
        let bound: UInt64 = 3 << 62
        var script: [UInt64] = [5, (1 << 62) + 7]
        let value = DrawStream.uniform(below: bound) { script.removeFirst() }
        XCTAssertEqual(value, (1 << 62) + 7)
        XCTAssertEqual(script, [])
        var single: [UInt64] = [12_345]
        XCTAssertEqual(DrawStream.uniform(below: 1) { single.removeFirst() }, 0)
    }

    func testRangeDrawsStayInRangeAndReachEveryValue() {
        var stream = DrawStream(state: 1)
        var seen = Set<Int>()
        for _ in 0..<5000 {
            let value = stream.int(in: 3...9)
            XCTAssertTrue((3...9).contains(value))
            seen.insert(value)
        }
        XCTAssertEqual(seen, Set(3...9))
        var copy = stream
        XCTAssertEqual(stream.value(in: 0...UInt64.max), copy.next())
        XCTAssertEqual(stream.value(in: 5...5), 5)
        XCTAssertEqual(Set(stream.distinctIndices(6, below: 6)), Set(0..<6))
        XCTAssertEqual(stream.distinctIndices(0, below: 5), [])
        let indices = stream.distinctIndices(4, below: 6)
        XCTAssertEqual(Set(indices).count, 4)
        XCTAssertTrue(indices.allSatisfy { (0..<6).contains($0) })
    }

    func testTheSameStreamGivesTheSameValues() throws {
        let classes = [
            try valueClass("G", "12-20"), try valueClass("PHONE", "NANP"), try valueClass("CARD", "visa"),
            try valueClass("JWT"), try valueClass("EMAIL", "example.com"), try valueClass("SSN")
        ]
        func run(_ itemNumber: Int) throws -> [String] {
            var stream = DrawStream(split: .development, seed: 9, templateID: "TEST/x", itemNumber: itemNumber)
            return try classes.map { try ValueDrawer.draw($0, stream: &stream).text }
        }
        XCTAssertEqual(try run(1), try run(1))
        XCTAssertNotEqual(try run(1), try run(3))
    }

    // MARK: - Word list

    func testTheWordListHasEnoughWordsOfEveryLengthAndNoExcludedWord() {
        for length in 4...14 {
            XCTAssertGreaterThanOrEqual(WordList.words(ofLength: length).count, 20, "length \(length)")
        }
        XCTAssertEqual(Set(WordList.words).count, WordList.words.count)
        XCTAssertTrue(WordList.words.allSatisfy { $0.unicodeScalars.allSatisfy(lowerLetters.contains) })
        let excluded: Set<String> = [
            "none", "null", "nil", "nullptr", "true", "false", "undefined", "string", "str", "int", "number", "bool",
            "boolean", "data", "any", "optional", "char", "float", "double", "bytes", "object", "void", "new",
            "await", "try", "yield", "typeof", "async", "function", "lambda", "make", "self", "this", "var", "let",
            "const", "changeme", "placeholder", "todo", "token", "jwt", "apikey", "accesstoken", "your", "bearer",
            "basic", "digest", "example", "input", "output", "explanation", "password", "secret"
        ]
        XCTAssertEqual(WordList.words.filter(excluded.contains), [])
        let examplePrefixes = ["example", "input", "output", "explanation"]
        XCTAssertFalse(WordList.words.contains { word in examplePrefixes.contains { word.hasPrefix($0) } })
    }

    // MARK: - Character classes

    func testCharacterClassesKeepTheirAlphabetsAndGuarantees() throws {
        var alnumLengths = Set<Int>()
        for value in try draws(valueClass("ALNUM", "3-40"), count: 2000) {
            let characters = set(value.text)
            alnumLengths.insert(value.text.count)
            XCTAssertTrue(characters.isSubset(of: upperLetters.union(lowerLetters).union(decimalDigits)))
            XCTAssertFalse(characters.isDisjoint(with: upperLetters), value.text)
            XCTAssertFalse(characters.isDisjoint(with: lowerLetters), value.text)
            XCTAssertFalse(characters.isDisjoint(with: decimalDigits), value.text)
        }
        XCTAssertTrue(alnumLengths.contains(3) && alnumLengths.contains(40))
        XCTAssertEqual(alnumLengths.min(), 3)
        XCTAssertEqual(alnumLengths.max(), 40)
        for value in try draws(valueClass("UPPER_ALNUM", "2")) {
            XCTAssertEqual(value.text.count, 2)
            let characters = set(value.text)
            XCTAssertFalse(characters.isDisjoint(with: upperLetters) || characters.isDisjoint(with: decimalDigits))
        }
        let hexCases: [(upper: Bool, letters: Set<Unicode.Scalar>)] = [
            (false, Set("abcdef".unicodeScalars)), (true, Set("ABCDEF".unicodeScalars))
        ]
        for (upperCase, letters) in hexCases {
            let hexClass = upperCase ? try valueClass("HEX", "2", "upper") : try valueClass("HEX", "2")
            for value in try draws(hexClass) {
                XCTAssertEqual(value.text.count, 2)
                XCTAssertTrue(set(value.text).isSubset(of: decimalDigits.union(letters)), value.text)
                let characters = set(value.text)
                XCTAssertFalse(characters.isDisjoint(with: decimalDigits) || characters.isDisjoint(with: letters))
            }
        }
        let lower = try draws(valueClass("LOWER", "5"))
        XCTAssertTrue(lower.allSatisfy { $0.text.count == 5 && set($0.text).isSubset(of: lowerLetters) })
        let upper = try draws(valueClass("UPPER", "5"))
        XCTAssertTrue(upper.allSatisfy { $0.text.count == 5 && set($0.text).isSubset(of: upperLetters) })
        let digitValues = try draws(valueClass("DIGITS", "1-6"))
        XCTAssertTrue(digitValues.allSatisfy { $0.text.unicodeScalars.first != "0" })
        XCTAssertTrue(digitValues.allSatisfy { set($0.text).isSubset(of: decimalDigits) })
        let digit0Values = try draws(valueClass("DIGITS0", "3"), count: 1000)
        XCTAssertTrue(digit0Values.allSatisfy { $0.text.count == 3 && set($0.text).isSubset(of: decimalDigits) })
        XCTAssertTrue(digit0Values.contains { $0.text.hasPrefix("0") })
    }

    func testBase64ClassesUseTheirWholeAlphabet() throws {
        let urlSafe = try draws(valueClass("B64URL", "40")).map(\.text).joined()
        XCTAssertTrue(set(urlSafe).isSubset(of: base64urlCharacters))
        XCTAssertTrue(urlSafe.contains("-") && urlSafe.contains("_"))
        let standard = try draws(valueClass("B64", "40")).map(\.text).joined()
        let standardCharacters = upperLetters.union(lowerLetters).union(decimalDigits).union(["+", "/"])
        XCTAssertTrue(set(standard).isSubset(of: standardCharacters))
        XCTAssertTrue(standard.contains("+") && standard.contains("/"))
    }

    func testGeneratedValuesAreAlwaysGAndPassItemCheck3() throws {
        var values = try draws(valueClass("G", "8-30"), count: 1000).map(\.text)
        values += try draws(valueClass("G", "4096"), count: 200).map(\.text)
        let alphanumeric = upperLetters.union(lowerLetters).union(decimalDigits)
        for value in values {
            let text = scalars(value)
            XCTAssertTrue(set(value).isSubset(of: alphanumeric), value)
            XCTAssertTrue(lowerLetters.contains(text[0]), value)
            XCTAssertFalse(set(value).isDisjoint(with: upperLetters), value)
            XCTAssertFalse(set(value).isDisjoint(with: decimalDigits), value)
            XCTAssertFalse(value.contains(#/\d{8}/#), value)
            for marker in ["AIza", "AKIA", "ASIA", "xox", "eyJ"] {
                XCTAssertFalse(value.contains(marker), value)
            }
            XCTAssertFalse(value.contains(#/bot\d/#), value)
        }
    }

    func testTheGHelpersFindRunsAndMarkers() {
        XCTAssertEqual(ValueDrawer.longestDigitRun(scalars("ab12345678c")), 8)
        XCTAssertEqual(ValueDrawer.longestDigitRun(scalars("1a22b333")), 3)
        XCTAssertEqual(ValueDrawer.longestDigitRun(scalars("abc")), 0)
        for text in ["xAKIAy", "ASIAb", "zxox", "aeyJb", "abot7", "AIza"] {
            XCTAssertTrue(ValueDrawer.containsTokenMarker(text), text)
        }
        for text in ["akia", "boty", "bot", "eyj", "xo"] {
            XCTAssertFalse(ValueDrawer.containsTokenMarker(text), text)
        }
    }

    func testWordsComeFromTheListWithSingleSpaces() throws {
        for length in [8, 14] {
            for value in try draws(valueClass("W", String(length))) {
                XCTAssertEqual(value.text.count, length)
                XCTAssertTrue(WordList.words.contains(value.text))
            }
        }
        for count in [1, 8] {
            for value in try draws(valueClass("WORDS", String(count))) {
                let words = value.text.split(separator: " ", omittingEmptySubsequences: false)
                XCTAssertEqual(words.count, count, value.text)
                XCTAssertTrue(words.allSatisfy { (4...7).contains($0.count) && WordList.words.contains(String($0)) })
            }
        }
    }

    func testNumbersReachBothEndsAndArePaddedOnlyWhenAsked() throws {
        let minutes = try draws(valueClass("NUM", "0-59", "2"), count: 1000).map(\.text)
        XCTAssertTrue(minutes.allSatisfy { $0.count == 2 && (0...59).contains(Int($0) ?? -1) })
        XCTAssertTrue(minutes.contains("00") && minutes.contains("59"))
        let months = Set(try draws(valueClass("NUM", "1-12"), count: 400).map(\.text))
        XCTAssertEqual(months, Set((1...12).map(String.init)))
        XCTAssertEqual(Set(try draws(valueClass("NUM", "7-7")).map(\.text)), ["7"])
        let wide = try draws(valueClass("NUM", "0-999999999999999999", "18"), count: 50).map(\.text)
        XCTAssertTrue(wide.allSatisfy { $0.count == 18 && set($0).isSubset(of: decimalDigits) })
    }

    func testChoiceDrawsEveryOption() throws {
        let values = Set(try draws(.choice(["a", "b", "c"])).map(\.text))
        XCTAssertEqual(values, ["a", "b", "c"])
    }

    // MARK: - JWT and JWE

    /// Decodes one base64url segment and checks it is canonical: no padding, and it encodes back to itself.
    private func decodeSegment(_ segment: Substring) throws -> Data {
        XCTAssertTrue(set(String(segment)).isSubset(of: base64urlCharacters), String(segment))
        var text = segment.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        text += String(repeating: "=", count: (4 - text.count % 4) % 4)
        let data = try XCTUnwrap(Data(base64Encoded: text), String(segment))
        let again = data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        XCTAssertEqual(again, String(segment))
        return data
    }

    private func decodedText(_ segment: Substring) throws -> String {
        String(decoding: try decodeSegment(segment), as: UTF8.self)
    }

    func testJWTsAreWellFormedAndHoldNoPersonalData() throws {
        let signatureLengths = ["HS256": 43, "HS384": 64, "HS512": 86, "ES256": 86, "RS256": 342]
        var algorithms = Set<String>()
        for value in try draws(valueClass("JWT"), count: 400) {
            let segments = value.text.split(separator: ".", omittingEmptySubsequences: false)
            XCTAssertEqual(segments.count, 3)
            XCTAssertTrue(segments[0].hasPrefix("eyJ") && segments[1].hasPrefix("eyJ"))
            let header = try decodedText(segments[0])
            let headerPattern = #/\{"alg":"(HS256|HS384|HS512|ES256|RS256)","typ":"JWT"\}/#
            let match = try XCTUnwrap(header.wholeMatch(of: headerPattern), header)
            let algorithm = String(match.output.1)
            algorithms.insert(algorithm)
            XCTAssertEqual(segments[2].count, signatureLengths[algorithm])
            _ = try decodeSegment(segments[2])
            let payload = try decodedText(segments[1])
            let host = #/"(?:iss|aud)":"https://[a-z]{4,8}\.example\.(?:com|org|net)"/#
            let identifier = #/"(?:sub|jti)":"[A-Za-z0-9]{8,16}"/#
            let time = #/"(?:iat|exp)":1[789]\d{8}/#
            let claims = payload.dropFirst().dropLast().split(separator: ",")
            XCTAssertTrue((2...5).contains(claims.count), payload)
            let shaped = claims.allSatisfy { claim in
                claim.wholeMatch(of: host) != nil || claim.wholeMatch(of: identifier) != nil
                    || claim.wholeMatch(of: time) != nil
            }
            XCTAssertTrue(shaped, payload)
            let names = claims.map { String($0.split(separator: ":")[0].dropFirst().dropLast()) }
            let order = ["iss", "sub", "aud", "iat", "exp", "jti"]
            XCTAssertEqual(names, order.filter(names.contains), payload)
            XCTAssertFalse(payload.contains("@"), payload)
        }
        XCTAssertEqual(algorithms, ["HS256", "HS384", "HS512", "ES256", "RS256"])
        for value in try draws(valueClass("JWT", "unsecured"), count: 100) {
            XCTAssertTrue(value.text.hasSuffix("."))
            let segments = value.text.split(separator: ".", omittingEmptySubsequences: false)
            XCTAssertEqual(segments.count, 3)
            XCTAssertEqual(try decodedText(segments[0]), "{\"alg\":\"none\",\"typ\":\"JWT\"}")
            XCTAssertEqual(segments[2], "")
        }
    }

    func testJWEsHaveFiveCanonicalSegmentsOfTheRightLengths() throws {
        var pairs = Set<String>()
        for value in try draws(valueClass("JWE"), count: 600) {
            let segments = value.text.split(separator: ".", omittingEmptySubsequences: false)
            XCTAssertEqual(segments.count, 5)
            let header = try decodedText(segments[0])
            let pattern = #/\{"alg":"(RSA-OAEP|A256KW|dir)","enc":"(A128GCM|A256GCM)"\}/#
            let match = try XCTUnwrap(header.wholeMatch(of: pattern), header)
            let algorithm = String(match.output.1)
            let encryption = String(match.output.2)
            pairs.insert(algorithm + "/" + encryption)
            let keyLengths = ["RSA-OAEP/A128GCM": 342, "RSA-OAEP/A256GCM": 342, "A256KW/A256GCM": 54,
                              "A256KW/A128GCM": 32, "dir/A128GCM": 0, "dir/A256GCM": 0]
            XCTAssertEqual(segments[1].count, keyLengths[algorithm + "/" + encryption])
            XCTAssertEqual(segments[2].count, 16)
            XCTAssertTrue((20...80).contains(segments[3].count))
            XCTAssertEqual(segments[4].count, 22)
            for segment in segments.dropFirst() {
                _ = try decodeSegment(segment)
                XCTAssertFalse(segment.hasPrefix("eyJ"))
            }
        }
        XCTAssertEqual(pairs.count, 6)
    }

    // MARK: - EMAIL

    func testEmailsHaveTheFormatsShapeAndCase() throws {
        var localLengths = Set<Int>()
        var labelLengths = Set<Int>()
        for value in try draws(valueClass("EMAIL", "example.com"), count: 2000) {
            let shape = #/([a-z][a-z0-9]{2,11})@([a-z][a-z0-9]{2,9})\.example\.com/#
            let match = try XCTUnwrap(value.text.wholeMatch(of: shape), value.text)
            localLengths.insert(match.output.1.count)
            labelLengths.insert(match.output.2.count)
            XCTAssertNotEqual(match.output.1, "git")
        }
        XCTAssertEqual(localLengths, Set(3...12))
        XCTAssertEqual(labelLengths, Set(3...10))
        for value in try draws(valueClass("EMAIL", "CO.UK")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/[A-Z][A-Z0-9]{2,11}@[A-Z][A-Z0-9]{2,9}\.CO\.UK/#), value.text)
        }
        for value in try draws(valueClass("EMAIL", "co.Uk")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/[a-z][a-z0-9]{2,11}@[a-z][a-z0-9]{2,9}\.co\.Uk/#), value.text)
        }
        XCTAssertFalse(ValueDrawer.isAllowedLocalPart("git"))
        XCTAssertTrue(ValueDrawer.isAllowedLocalPart("gita"))
    }

    // MARK: - PHONE

    /// Checks every draw of one format and style against its form, its head and the digit rules.
    private func checkPhone(
        _ format: String,
        _ style: String?,
        head: String,
        pattern: Regex<Substring>,
        digitCount: ClosedRange<Int>,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let placeholder = try style.map { try valueClass("PHONE", format, $0) } ?? valueClass("PHONE", format)
        for value in try draws(placeholder) {
            XCTAssertEqual(value.head, head, "\(format):\(style ?? "-")", file: file, line: line)
            XCTAssertNotNil(value.text.wholeMatch(of: pattern), value.text, file: file, line: line)
            let numberDigits = digits(head) + digits(value.text)
            XCTAssertTrue(digitCount.contains(numberDigits.count), value.text, file: file, line: line)
            let hasRun = Checksums.hasRunOfIdenticalDigits(numberDigits, length: 5)
            XCTAssertFalse(hasRun, value.text, file: file, line: line)
            // Apart from the one space after `)`, all separators in a number are of one kind, and never ` -`.
            let rest = value.text.replacingOccurrences(of: ") ", with: "")
            let separators = Set(rest.unicodeScalars.filter { !decimalDigits.contains($0) })
            XCTAssertLessThanOrEqual(separators.count, 1, value.text, file: file, line: line)
            XCTAssertFalse(value.text.contains(" -"), value.text, file: file, line: line)
        }
    }

    func testEveryPhoneFormatMatchesItsForm() throws {
        let groups = #/\d{2,3}(?:[ -]\d{2,5}){2,4}/#
        try checkPhone("INTL", nil, head: "+", pattern: groups, digitCount: 10...15)
        try checkPhone("INTL", "short", head: "+", pattern: groups, digitCount: 8...9)
        try checkPhone("INTL-00", nil, head: "00", pattern: groups, digitCount: 10...15)
        try checkPhone("INTL-DOTS", nil, head: "+", pattern: #/\d{2,3}(?:\.\d{2,5}){2,4}/#, digitCount: 10...15)
        try checkPhone("NANP", "dash", head: "", pattern: #/[2-9][0-8]\d-[2-9]\d\d-\d{4}/#, digitCount: 10...10)
        try checkPhone("NANP", "dot", head: "", pattern: #/[2-9][0-8]\d\.[2-9]\d\d\.\d{4}/#, digitCount: 10...10)
        try checkPhone("NANP", "paren", head: "(", pattern: #/[2-9][0-8]\d\) [2-9]\d\d-\d{4}/#, digitCount: 10...10)
        try checkPhone("NANP", "one", head: "", pattern: #/1-[2-9][0-8]\d-[2-9]\d\d-\d{4}/#, digitCount: 11...11)
        let spaced = #/[2-9][0-8]\d [2-9]\d\d \d{4}/#
        try checkPhone("NANP-SPACED", "plain", head: "", pattern: spaced, digitCount: 10...10)
        let spacedParen = #/[2-9][0-8]\d\) [2-9]\d\d \d{4}/#
        try checkPhone("NANP-SPACED", "paren", head: "(", pattern: spacedParen, digitCount: 10...10)
        let spacedOne = #/1 [2-9][0-8]\d [2-9]\d\d \d{4}/#
        try checkPhone("NANP-SPACED", "one", head: "", pattern: spacedOne, digitCount: 11...11)
        try checkPhone("NANP-BARE", nil, head: "", pattern: #/[2-5][0-8]\d[2-9]\d{6}/#, digitCount: 10...10)
        try checkPhone("IN-PREFIXED", "plus91", head: "+", pattern: #/91 [6-9]\d{4} \d{5}/#, digitCount: 12...12)
        try checkPhone("IN-PREFIXED", "91", head: "", pattern: #/91-[6-9]\d{4}-\d{5}/#, digitCount: 12...12)
        try checkPhone("IN-PREFIXED", "0", head: "", pattern: #/0[6-9]\d{9}/#, digitCount: 11...11)
        let national = #/020 7946 0\d{3}|07700 900\d{3}/#
        try checkPhone("NATIONAL-0", "plain", head: "", pattern: national, digitCount: 11...11)
        try checkPhone("NATIONAL-0", "paren", head: "(", pattern: #/020\) 7946 0\d{3}/#, digitCount: 11...11)
        try checkPhone("FR", nil, head: "", pattern: #/0[1-9](?:[ .-]\d{2}){4}/#, digitCount: 10...10)
        try checkPhone("IN-BARE10", nil, head: "", pattern: #/[6-9]\d{9}/#, digitCount: 10...10)
        let grouped = #/[02-9]\d{1,4}(?:[ -]\d{2,8}){1,4}/#
        try checkPhone("LABEL", "grouped", head: "", pattern: grouped, digitCount: 10...15)
        try checkPhone("LABEL", "plus", head: "+", pattern: #/[2-9]\d{9,14}/#, digitCount: 10...15)
        try checkPhone("LABEL", "cn", head: "", pattern: #/1[3-9]\d{9}/#, digitCount: 11...11)
        try checkPhone("IN-55", "space", head: "", pattern: #/[6-9]\d{4} \d{5}/#, digitCount: 10...10)
        try checkPhone("IN-55", "hyphen", head: "", pattern: #/[6-9]\d{4}-\d{5}/#, digitCount: 10...10)
    }

    func testInternationalNumbersUseListedCountryCodesOnly() throws {
        for format in ["INTL", "INTL-00", "INTL-DOTS"] {
            for value in try draws(valueClass("PHONE", format)) {
                let code = String(value.text.prefix { ("0"..."9").contains($0) })
                XCTAssertTrue(PhoneDrawer.countryCodes.contains(code), value.text)
                XCTAssertFalse(code == "91" || code.hasPrefix("1") || code.hasPrefix("0"), value.text)
            }
        }
    }

    func testDotNumbersNeverReadAsNorthAmerican() throws {
        // Before the fix, about 0.6 % of INTL-DOTS draws gave `NXX.NXX.XXXX`, which PII-PHONE-NANP covers.
        for value in try draws(valueClass("PHONE", "INTL-DOTS"), count: 5000) {
            XCTAssertNil(value.text.wholeMatch(of: #/[2-9]\d\d\.[2-9]\d\d\.\d{4}/#), value.text)
        }
    }

    func testEveryStyleIsDrawnWhenNoneIsWritten() throws {
        func styleOf(_ format: String, _ value: DrawnValue) -> String {
            let text = value.text
            switch format {
            case "NANP":
                return value.head == "(" ? "paren" : text.hasPrefix("1-") ? "one" : text.contains(".") ? "dot" : "dash"
            case "NANP-SPACED":
                return value.head == "(" ? "paren" : text.hasPrefix("1 ") ? "one" : "plain"
            case "IN-PREFIXED":
                return value.head == "+" ? "plus91" : text.hasPrefix("91-") ? "91" : "0"
            case "NATIONAL-0":
                return value.head == "(" ? "paren" : "plain"
            case "LABEL":
                return value.head == "+" ? "plus" : text.contains(" ") || text.contains("-") ? "grouped" : "cn"
            default:
                return "-"
            }
        }
        let expected: [String: Set<String>] = [
            "NANP": ["dash", "dot", "paren", "one"], "NANP-SPACED": ["plain", "paren", "one"],
            "IN-PREFIXED": ["plus91", "91", "0"], "NATIONAL-0": ["plain", "paren"], "LABEL": ["grouped", "plus", "cn"]
        ]
        for format in expected.keys.sorted() {
            let styles = Set(try draws(valueClass("PHONE", format)).map { styleOf(format, $0) })
            XCTAssertEqual(styles, expected[format], format)
        }
        XCTAssertTrue(try draws(valueClass("PHONE", "INTL")).allSatisfy { digits($0.text).count >= 10 })
        XCTAssertTrue(try draws(valueClass("PHONE", "IN-55")).allSatisfy { $0.text.contains(" ") })
    }

    func testLabelledNumbersAvoidDatesAndALeadingOne() throws {
        for style in ["grouped", "plus", "cn"] {
            for value in try draws(valueClass("PHONE", "LABEL", style), count: 3000) {
                let numberDigits = digits(value.text)
                if style != "cn" {
                    XCTAssertNotEqual(numberDigits.first, 1, value.text)
                }
                XCTAssertFalse(Checksums.startsWithDate(numberDigits), value.text)
            }
        }
    }

    func testDatesAreFoundInEitherOrder() {
        for text in ["19000101", "20991231", "20240821115714", "01011900", "31122099"] {
            XCTAssertTrue(Checksums.startsWithDate(digits(text)), text)
        }
        for text in ["18991231", "21000101", "20241301", "20240100", "32012000", "00012000", "2024010"] {
            XCTAssertFalse(Checksums.startsWithDate(digits(text)), text)
        }
    }

    func testRunsOfIdenticalDigitsAreFound() {
        XCTAssertTrue(Checksums.hasRunOfIdenticalDigits(digits("11111234"), length: 5))
        XCTAssertTrue(Checksums.hasRunOfIdenticalDigits(digits("1233333"), length: 5))
        XCTAssertTrue(Checksums.hasRunOfIdenticalDigits(digits("12 00-000"), length: 5))
        XCTAssertFalse(Checksums.hasRunOfIdenticalDigits(digits("1111211112"), length: 5))
    }

    func testNorthAmericanNumbersAlternateBetweenFictionalAndGenerated() throws {
        let family: [(String, String?)] = [
            ("NANP", "dash"), ("NANP", "dot"), ("NANP", "paren"), ("NANP", "one"), ("NANP-SPACED", "plain"),
            ("NANP-SPACED", "paren"), ("NANP-SPACED", "one"), ("NANP-BARE", nil)
        ]
        for (format, style) in family {
            let placeholder = try style.map { try valueClass("PHONE", format, $0) } ?? valueClass("PHONE", format)
            for (index, value) in try draws(placeholder).enumerated() {
                var numberDigits = digits(value.text)
                if style == "one" {
                    numberDigits.removeFirst()
                }
                let number = numberDigits.map(String.init).joined()
                let area = String(number.prefix(3))
                let exchange = String(number.dropFirst(3).prefix(3))
                let line = String(number.suffix(4))
                if (index + 1) % 2 == 1 {
                    XCTAssertEqual(exchange, "555", value.text)
                    XCTAssertTrue(line.hasPrefix("01"), value.text)
                } else {
                    XCTAssertNotEqual(exchange, "555", value.text)
                }
                XCTAssertFalse(area.hasSuffix("11") || exchange.hasSuffix("11"), value.text)
            }
        }
    }

    // MARK: - Cards

    /// The card table of TEMPLATE_FORMAT.md, "CARD", typed here so the test does not read the generator's.
    private let cardTable: [CardNetwork: (prefixes: [ClosedRange<Int>], lengths: Set<Int>)] = [
        .visa: ([4...4], [13, 16, 19]),
        .mastercard: ([51...55, 2221...2720], [16]),
        .amex: ([34...34, 37...37], [15]),
        .diners: ([300...305, 36...36, 38...38, 39...39], Set(14...19)),
        .jcb: ([3528...3589], Set(16...19)),
        .mir: ([2200...2204], Set(16...19)),
        .discover: ([6011...6011, 644...649, 65...65], Set(16...19)),
        .unionpay: ([62...62], Set(16...19)),
        .rupay: ([60...60, 81...81, 82...82, 508...508], Set(16...19)),
        .maestro: ([50...50, 56...58], Set(13...19))
    ]

    private func luhn(_ number: [Int]) -> Bool {
        var sum = 0
        for (index, digit) in number.reversed().enumerated() {
            sum += index % 2 == 1 ? (digit * 2 > 9 ? digit * 2 - 9 : digit * 2) : digit
        }
        return sum % 10 == 0
    }

    func testCardsMatchTheirOwnNetworksPrefixesAndLengths() throws {
        for network in CardNetwork.allCases {
            let table = try XCTUnwrap(cardTable[network])
            var entries = Set<Int>()
            var lengths = Set<Int>()
            for value in try draws(.card(network, .anyLength), count: 1500) {
                let number = digits(value.text)
                XCTAssertTrue(luhn(number), "\(network): \(value.text)")
                XCTAssertGreaterThan(Set(number).count, 1)
                lengths.insert(number.count)
                let entry = table.prefixes.firstIndex { range in
                    let width = String(range.lowerBound).count
                    let prefix = number.prefix(width).reduce(0) { $0 * 10 + $1 }
                    return range.contains(prefix)
                }
                XCTAssertNotNil(entry, "\(network): \(value.text)")
                if let entry {
                    entries.insert(entry)
                }
                if network == .maestro {
                    XCTAssertFalse(number.starts(with: [5, 0, 8]), value.text)
                }
            }
            XCTAssertEqual(lengths, table.lengths, "\(network)")
            XCTAssertEqual(entries, Set(table.prefixes.indices), "\(network)")
        }
    }

    func testCardLayouts() throws {
        for value in try draws(valueClass("CARD", "visa", "4-4-4-4", "space2")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/4\d{3}  \d{4}  \d{4}  \d{4}/#), value.text)
            XCTAssertTrue(luhn(digits(value.text)), value.text)
        }
        for value in try draws(valueClass("CARD", "amex", "4-6-5", "hyphen")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/3[47]\d{2}-\d{6}-\d{5}/#), value.text)
            XCTAssertTrue(luhn(digits(value.text)), value.text)
        }
        for value in try draws(valueClass("CARD", "visa", "4-4-4-4-3")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/4\d{3} \d{4} \d{4} \d{4} \d{3}/#), value.text)
        }
        XCTAssertTrue(try draws(valueClass("CARD", "visa", "19")).allSatisfy { $0.text.count == 19 })
    }

    func testNineteenDigitCardsNeverStartALaterGroupWithZero() throws {
        // A later group starting with 0 let the tail read as a UK national number, masking the whole card.
        for value in try draws(valueClass("CARD", "visa", "4-4-4-4-3"), count: 2000) {
            let groups = value.text.split(separator: " ")
            XCTAssertFalse(groups.dropFirst().contains { $0.hasPrefix("0") }, value.text)
        }
        let row = [4, 4, 4, 4, 3]
        XCTAssertTrue(ValueDrawer.hasLaterGroupStartingWithZero(digits("4235126301084656841"), groups: row))
        XCTAssertFalse(ValueDrawer.hasLaterGroupStartingWithZero(digits("4235126311084656841"), groups: row))
        XCTAssertFalse(ValueDrawer.hasLaterGroupStartingWithZero(digits("4235126301084656"), groups: [4, 4, 4, 4]))
    }

    func testTheCardTableEdges() {
        func number(_ prefix: String, _ length: Int) -> [Int] {
            digits(prefix) + Array(repeating: 0, count: length - prefix.count)
        }
        let accepted = [
            ("2221", 16), ("2720", 16), ("3528", 16), ("3589", 19), ("2204", 16), ("305", 14), ("4", 13),
            ("508", 16), ("5081", 16), ("50", 13), ("6011", 19)
        ]
        for (prefix, length) in accepted {
            XCTAssertTrue(Checksums.matchesCardNetwork(number(prefix, length)), "\(prefix) \(length)")
        }
        let rejected = [
            ("2220", 16), ("2721", 16), ("3527", 16), ("3590", 16), ("2205", 16), ("306", 14), ("4", 15),
            ("508", 13), ("1", 16), ("7", 16), ("9", 16), ("0", 16), ("51", 15)
        ]
        for (prefix, length) in rejected {
            XCTAssertFalse(Checksums.matchesCardNetwork(number(prefix, length)), "\(prefix) \(length)")
        }
        XCTAssertFalse(Checksums.isPaymentCard(Array(repeating: 4, count: 16)))
        XCTAssertTrue(Checksums.isPaymentCard(digits("4111111111111111")))
    }

    // MARK: - Checksums

    func testChecksumsMatchPublishedExamples() {
        XCTAssertTrue(Checksums.passesLuhn(digits("4111111111111111")))
        XCTAssertTrue(Checksums.passesLuhn(digits("79927398713")))
        XCTAssertFalse(Checksums.passesLuhn(digits("79927398710")))
        XCTAssertEqual(Checksums.luhnCheckDigit(for: digits("7992739871")), 3)
        XCTAssertTrue(Checksums.passesVerhoeff(digits("2363")))
        XCTAssertFalse(Checksums.passesVerhoeff(digits("2364")))
        XCTAssertEqual(Checksums.verhoeffCheckDigit(for: digits("236")), 3)
        // 12-digit numbers checked in Python with tables built from the dihedral group D5, and single-digit changes.
        for valid in ["358813998697", "997309114173", "275364556810", "718844729402"] {
            XCTAssertTrue(Checksums.passesVerhoeff(digits(valid)), valid)
        }
        for altered in ["358814998697", "997300114173", "275365556810", "718845729402"] {
            XCTAssertFalse(Checksums.passesVerhoeff(digits(altered)), altered)
        }
        for iban in ["GB82WEST12345698765432", "DE89370400440532013000", "NL91ABNA0417164300"] {
            XCTAssertEqual(Checksums.ibanRemainder(iban), 1, iban)
        }
        XCTAssertEqual(Checksums.ibanCheckDigits(country: "GB", bban: "WEST12345698765432"), "82")
        XCTAssertEqual(Checksums.ibanCheckDigits(country: "DE", bban: "370400440532013000"), "89")
    }

    // MARK: - Identity numbers

    func testAadhaarNumbersPassVerhoeffAndAreNotYearRows() throws {
        var firstDigits = Set<Int>()
        for value in try draws(valueClass("AADHAAR", "hyphen"), count: 1000) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/[2-9]\d{3}-\d{4}-\d{4}/#), value.text)
            let numberDigits = digits(value.text)
            firstDigits.insert(numberDigits[0])
            XCTAssertTrue(Checksums.passesVerhoeff(numberDigits), value.text)
            XCTAssertFalse(ValueDrawer.isYearRow(numberDigits), value.text)
        }
        XCTAssertEqual(firstDigits, Set(2...9))
        for value in try draws(valueClass("AADHAAR")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/[2-9]\d{3} \d{4} \d{4}/#), value.text)
            XCTAssertTrue(Checksums.passesVerhoeff(digits(value.text)))
        }
        let bare = try draws(valueClass("AADHAAR", "bare"))
        XCTAssertTrue(bare.allSatisfy { $0.text.wholeMatch(of: #/[2-9]\d{11}/#) != nil })
        XCTAssertTrue(ValueDrawer.isYearRow(digits("199920012020")))
        XCTAssertFalse(ValueDrawer.isYearRow(digits("199920012100")))
    }

    func testBareAadhaarNumbersNeverReadAsIndianPrefixedPhones() throws {
        // Before the fix, about 0.5 % of bare values started `91` and a digit from 6 to 9.
        for value in try draws(valueClass("AADHAAR", "bare"), count: 5000) {
            XCTAssertNil(value.text.prefixMatch(of: #/91[6-9]/#), value.text)
        }
        XCTAssertTrue(ValueDrawer.readsAsIndianPrefixed(digits("919832605318")))
        XCTAssertFalse(ValueDrawer.readsAsIndianPrefixed(digits("915832605318")))
        XCTAssertFalse(ValueDrawer.readsAsIndianPrefixed(digits("819832605318")))
    }

    func testIdentityNumberShapes() throws {
        for value in try draws(valueClass("UAN")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/[1-9]\d{11}/#), value.text)
        }
        for value in try draws(valueClass("PAN")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/[A-Z]{3}[PCHFATBLJG][A-Z]\d{4}[A-Z]/#), value.text)
        }
        for value in try draws(valueClass("PASSPORT", "IN")) {
            XCTAssertNotNil(value.text.wholeMatch(of: #/[A-Z]\d{7}/#), value.text)
        }
    }

    func testEverySSNBreaksExactlyOneIssuanceRule() throws {
        var counts = ["area": 0, "group": 0, "serial": 0]
        var unissuedAreas = Set<Int>()
        let total = 3000
        for value in try draws(valueClass("SSN"), count: total) {
            let match = try XCTUnwrap(value.text.wholeMatch(of: #/(\d{3})-(\d{2})-(\d{4})/#), value.text)
            let area = Int(match.output.1) ?? -1
            let group = Int(match.output.2) ?? -1
            let serial = Int(match.output.3) ?? -1
            let unissuedArea = area == 0 || area == 666 || area >= 900
            let broken = [unissuedArea, group == 0, serial == 0].filter { $0 }.count
            XCTAssertEqual(broken, 1, value.text)
            XCTAssertFalse(value.text.hasPrefix("00") && !unissuedArea, value.text)
            if unissuedArea {
                counts["area", default: 0] += 1
                unissuedAreas.insert(area)
            } else {
                XCTAssertTrue((10...899).contains(area) && area != 666, value.text)
            }
            if group == 0 {
                counts["group", default: 0] += 1
            } else {
                XCTAssertTrue((1...99).contains(group), value.text)
            }
            if serial == 0 {
                counts["serial", default: 0] += 1
            }
        }
        for (condition, count) in counts {
            let share = Double(count) / Double(total)
            XCTAssertTrue((0.29...0.38).contains(share), "\(condition): \(share)")
        }
        XCTAssertTrue(unissuedAreas.contains(0) && unissuedAreas.contains(666))
        XCTAssertTrue(unissuedAreas.contains { (900...949).contains($0) } && unissuedAreas.contains { $0 >= 950 })
    }

    // MARK: - IBAN

    func testTheIbanPatternNotationIsRead() {
        // Patterns in the registry's notation, as parsing examples; they are not table entries.
        let country = IbanCountry(code: "GB", length: 22, pattern: "4!a6!n8!n")
        XCTAssertEqual(country.map { String($0.bban) }, "aaaa" + "nnnnnn" + "nnnnnnnn")
        XCTAssertEqual(IbanCountry(code: "ZZ", length: 26, pattern: "10!n12!c").map { String($0.bban) },
                       String(repeating: "n", count: 10) + String(repeating: "c", count: 12))
        XCTAssertNil(IbanCountry(code: "GB", length: 22, pattern: "4a6!n8!n"))
        XCTAssertNil(IbanCountry(code: "GB", length: 21, pattern: "4!a6!n8!n"))
        XCTAssertNil(IbanCountry(code: "GB", length: 22, pattern: "4!x6!n8!n"))
        XCTAssertNil(IbanCountry(code: "GB", length: 22, pattern: "4!a6!n8!"))
    }

    func testAnIbanFollowsItsCountryPatternAndCheckDigits() throws {
        // Test-only entries with fictional codes: one with letters and digits, one with a short last group.
        let mixed = try XCTUnwrap(IbanCountry(code: "ZZ", length: 20, pattern: "4!a4!c8!n"))
        let short = try XCTUnwrap(IbanCountry(code: "ZY", length: 15, pattern: "3!a8!n"))
        for country in [mixed, short] {
            for itemNumber in 1...300 {
                var stream = DrawStream(split: .development, seed: 3, templateID: "TEST/x", itemNumber: itemNumber)
                let spaced = ValueDrawer.iban(country, separator: .space, stream: &stream)
                let bare = spaced.replacingOccurrences(of: " ", with: "")
                XCTAssertEqual(bare.count, country.length)
                XCTAssertTrue(bare.hasPrefix(country.code))
                XCTAssertEqual(mod97(bare), 1, bare)
                let groups = spaced.split(separator: " ", omittingEmptySubsequences: false).map(\.count)
                XCTAssertTrue(groups.dropLast().allSatisfy { $0 == 4 } && (1...4).contains(groups.last ?? 0), spaced)
                for (kind, scalar) in zip(country.bban, bare.unicodeScalars.dropFirst(4)) {
                    switch kind {
                    case "n":
                        XCTAssertTrue(decimalDigits.contains(scalar), bare)
                    case "a":
                        XCTAssertTrue(upperLetters.contains(scalar), bare)
                    default:
                        XCTAssertTrue(upperLetters.union(decimalDigits).contains(scalar), bare)
                    }
                }
                var again = DrawStream(split: .development, seed: 3, templateID: "TEST/x", itemNumber: itemNumber)
                XCTAssertEqual(ValueDrawer.iban(country, separator: .bare, stream: &again), bare)
            }
        }
    }

    /// ISO 7064 MOD 97-10, written here apart from the generator's.
    private func mod97(_ iban: String) -> Int {
        let moved = iban.dropFirst(4) + iban.prefix(4)
        var remainder = 0
        for scalar in moved.unicodeScalars {
            let value = decimalDigits.contains(scalar) ? Int(scalar.value) - 48 : Int(scalar.value) - 55
            remainder = (remainder * (value < 10 ? 10 : 100) + value) % 97
        }
        return remainder
    }

    func testEveryTableCountryDrawsAnIbanThatFollowsItsPattern() throws {
        // Each of the table's countries through the IBAN:CC class, in both separators.
        XCTAssertFalse(IbanTable.countries.isEmpty)
        var alphanumericPositions = Set<Unicode.Scalar>()
        for country in IbanTable.countries {
            for itemNumber in 1...20 {
                var spacedStream = DrawStream(split: .development, seed: 5, templateID: "TEST/x",
                                              itemNumber: itemNumber)
                var bareStream = DrawStream(split: .development, seed: 5, templateID: "TEST/x",
                                            itemNumber: itemNumber)
                let spacedClass = ValueClass.iban(country: country.code, separator: .space)
                let bareClass = ValueClass.iban(country: country.code, separator: .bare)
                let spaced = try ValueDrawer.draw(spacedClass, stream: &spacedStream).text
                let bare = try ValueDrawer.draw(bareClass, stream: &bareStream).text
                XCTAssertEqual(spaced.replacingOccurrences(of: " ", with: ""), bare)
                XCTAssertEqual(bare.unicodeScalars.count, country.length, bare)
                XCTAssertTrue(bare.hasPrefix(country.code), bare)
                XCTAssertEqual(mod97(bare), 1, bare)
                let groups = spaced.split(separator: " ", omittingEmptySubsequences: false).map(\.count)
                XCTAssertTrue(groups.dropLast().allSatisfy { $0 == 4 } && (1...4).contains(groups.last ?? 0), spaced)
                for (kind, scalar) in zip(country.bban, bare.unicodeScalars.dropFirst(4)) {
                    switch kind {
                    case "n":
                        XCTAssertTrue(decimalDigits.contains(scalar), bare)
                    case "a":
                        XCTAssertTrue(upperLetters.contains(scalar), bare)
                    default:
                        XCTAssertTrue(upperLetters.union(decimalDigits).contains(scalar), bare)
                        alphanumericPositions.insert(scalar)
                    }
                }
            }
        }
        // A `c` position draws from letters and digits both, not from one of them alone.
        XCTAssertFalse(alphanumericPositions.isDisjoint(with: upperLetters))
        XCTAssertFalse(alphanumericPositions.isDisjoint(with: decimalDigits))
    }

    func testAnIbanCountryOutsideTheTableIsAnError() throws {
        var stream = DrawStream(state: 1)
        let iban = ValueClass.iban(country: "ZZ", separator: .space)
        XCTAssertThrowsError(try ValueDrawer.draw(iban, stream: &stream)) { error in
            XCTAssertEqual(error as? DrawError, .unknownIbanCountry("ZZ"))
        }
    }
}
