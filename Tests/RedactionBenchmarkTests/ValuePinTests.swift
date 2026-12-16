// Copyright (c) 2026 Vineet Bhatt
// Pins the exact values every class draws from fixed streams, the whole word list, and the range method for a fixed
// set of bounds. testEveryClassDrawsThePinnedValues is a regression pin, not an independent check: its expected hash
// was taken from this code, and it sees only the words and values its draws reach. A change to any class or the
// draw order changes it, which changes the corpus, so the hash is updated only together with a new corpus version.
// The word-list digest and the range-method values were computed by a separate Python script.

import CryptoKit
import Foundation
import XCTest

final class ValuePinTests: XCTestCase {
    /// Every class, and every style of the classes that have them.
    private func pinnedClasses() throws -> [ValueClass] {
        var specs: [(String, [String])] = [
            ("G", ["12"]), ("ALNUM", ["10"]), ("UPPER_ALNUM", ["6"]), ("LOWER", ["5"]), ("UPPER", ["5"]),
            ("DIGITS", ["6"]), ("DIGITS0", ["6"]), ("HEX", ["8"]), ("HEX", ["8", "upper"]), ("B64URL", ["12"]),
            ("B64", ["12"]), ("W", ["10"]), ("WORDS", ["3"]), ("NUM", ["0-999", "3"]), ("JWT", []),
            ("JWT", ["unsecured"]), ("JWE", []), ("EMAIL", ["example.com"]), ("EMAIL", ["CO.UK"]),
            ("EMAIL", ["co.Uk"]), ("AADHAAR", []), ("AADHAAR", ["hyphen"]), ("AADHAAR", ["bare"]), ("UAN", []),
            ("PAN", []), ("SSN", []), ("PASSPORT", ["IN"]), ("IBAN", ["DE"]), ("IBAN", ["GB", "bare"])
        ]
        for format in PhoneFormat.allCases {
            specs.append(("PHONE", [format.rawValue]))
            specs += format.styles.map { ("PHONE", [format.rawValue, $0]) }
        }
        for network in CardNetwork.allCases {
            specs.append(("CARD", [network.rawValue]))
        }
        specs += [
            ("CARD", ["visa", "4-4-4-4", "space2"]), ("CARD", ["visa", "4-4-4-4-3"]), ("CARD", ["amex", "4-6-5"])
        ]
        var classes = try specs.map { try Placeholders.make(className: $0.0, arguments: $0.1).get() }
        classes.append(.choice(["red", "green", "blue"]))
        return classes
    }

    func testEveryClassDrawsThePinnedValues() throws {
        let classes = try pinnedClasses()
        var lines: [String] = []
        for itemNumber in 1...2 {
            var stream = DrawStream(split: .development, seed: 1, templateID: "PIN/x", itemNumber: itemNumber)
            for valueClass in classes {
                let value = try ValueDrawer.draw(valueClass, stream: &stream)
                lines.append(value.head + "|" + value.text)
            }
        }
        let digest = SHA256.hash(data: Data(lines.joined(separator: "\n").utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        let pinned = "d171dd71cc818be3e4d5c5cc8dd08af0fb1bda9177dea27bf038e2888b040ac6"
        XCTAssertEqual(hex, pinned, "the pinned values changed; first lines: \(lines.prefix(6))")
    }

    func testTheWholeWordListIsPinned() {
        // The development corpus draws only some of the words, so the corpus hash alone would not see a change to
        // the others. The digest of the 233 words in order, joined by LF, was computed by a separate Python script
        // from the list as committed with corpus version 1.
        XCTAssertEqual(WordList.words.count, 233)
        let digest = SHA256.hash(data: Data(WordList.words.joined(separator: "\n").utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(hex, "0fa6e56d92f1474f3f7d50d36b836b09bbab406623fa35ae2222ee6cb781d914")
    }

    func testTheRangeMethodDrawsThePinnedValues() {
        // Bounds and ranges the development corpus may never draw, including a bound that is rejected often and the
        // full 64-bit range. The expected values were computed by a separate Python script from TEMPLATE_FORMAT.md's
        // stream rule, SplitMix64 and rejection sampling, not taken from this code.
        var stream = DrawStream(split: .development, seed: 1, templateID: "PIN/range", itemNumber: 1)
        let bounds: [UInt64] = [1, 2, 3, 7, 10, 26, 36, 62, 97, 1_000, 65_537, 4_294_967_311,
                                12_297_829_382_473_034_411, UInt64.max]
        let drawn = bounds.map { stream.below($0) }
        let expected: [UInt64] = [0, 0, 2, 4, 6, 23, 17, 37, 81, 455, 14_708, 1_175_739_172,
                                  12_112_861_238_335_485_999, 5_759_301_166_665_742_983]
        XCTAssertEqual(drawn, expected)
        var ranged = DrawStream(split: .development, seed: 1, templateID: "PIN/range", itemNumber: 2)
        let values = [ranged.int(in: 0...0), ranged.int(in: 5...9), ranged.int(in: 1_000...9_999),
                      ranged.int(in: 0...1), ranged.int(in: 100...100_000)]
        XCTAssertEqual(values, [0, 9, 9_590, 0, 44_117])
        XCTAssertEqual(ranged.value(in: 0...UInt64.max), 16_665_896_712_155_082_768)
    }
}
