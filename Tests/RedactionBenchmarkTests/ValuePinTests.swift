// Copyright (c) 2026 Vineet Bhatt
// Pins the exact values every class draws from fixed streams. This is a regression pin, not an independent check:
// the expected hash was taken from this code. A change to any class, the word list or the draw order changes it,
// which changes the corpus, so the hash is updated only together with a new corpus version.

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
            ("PAN", []), ("SSN", []), ("PASSPORT", ["IN"])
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
        let pinned = "e69081cbda0915e5f04bc68d5035b65fd4cbf3c1762d8d8c309e773d41e6841d"
        XCTAssertEqual(hex, pinned, "the pinned values changed; first lines: \(lines.prefix(6))")
    }
}
