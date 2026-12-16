// Copyright (c) 2026 Vineet Bhatt
// Tests of the IBAN country table (IbanTable.swift). The expected values are not read from the table. The digest
// and the counts below were computed by a separate Python script from python-stdnum's stdnum/iban.dat at commit
// 6070c60af5d4eb747551963105d8a12e3e1d24ff. Every length was also checked once, by that script, against the length
// Apache Commons Validator (commit 4098f0c) states for that country; no test repeats that check. The file itself
// is not in the repository. To compare the table with a copy of it line by line, set NEXUS_IBAN_SOURCE to that
// copy's path.

import CryptoKit
import Foundation
import XCTest

final class IbanTableTests: XCTestCase {
    private let upperLetters = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZ".unicodeScalars)

    func testEveryEntryReadsAndTheCodesAreUniqueAndInOrder() {
        XCTAssertEqual(IbanTable.entries.count, 89)
        XCTAssertEqual(IbanTable.countries.count, IbanTable.entries.count, "an entry's pattern did not read")
        let codes = IbanTable.entries.map(\.code)
        for code in codes {
            let scalars = Array(code.unicodeScalars)
            XCTAssertTrue(scalars.count == 2 && scalars.allSatisfy { upperLetters.contains($0) }, code)
        }
        XCTAssertEqual(Set(codes).count, codes.count, "a code is repeated")
        XCTAssertEqual(codes, codes.sorted(), "the file's order is alphabetical by code")
    }

    func testTheTableMatchesItsSourceFileByDigest() {
        // The SHA-256 of the file's 89 country lines, each reduced to its code, a space and its bban value,
        // joined by LF with no final LF.
        let text = IbanTable.entries.map { "\($0.code) \($0.pattern)" }.joined(separator: "\n")
        let digest = SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(digest, "0c27291222e9f126e28181ce37a6c6bfaf195233fc8363466c5b05dde16eacca")
    }

    func testTheLengthsFitPiiIbanAndOfferTheSpread() {
        // PII-IBAN accepts 15 to 34 characters (PROTOCOL.md, Appendix A). The IBAN spread recipe asks for the
        // shortest and the longest lengths, and for last groups of 1, 2, 3 and 4 characters (TEMPLATE_FORMAT.md).
        let countries = IbanTable.countries
        XCTAssertTrue(countries.allSatisfy { (15...34).contains($0.length) })
        XCTAssertEqual(countries.filter { $0.length == 15 }.map(\.code), ["NO"])
        XCTAssertEqual(countries.filter { $0.length == 33 }.map(\.code), ["RU"])
        XCTAssertEqual(countries.map(\.length).min(), 15)
        XCTAssertEqual(countries.map(\.length).max(), 33)
        var lastGroups: [Int: Int] = [:]
        for country in countries {
            let last = country.length % 4 == 0 ? 4 : country.length % 4
            lastGroups[last, default: 0] += 1
        }
        XCTAssertEqual(lastGroups, [1: 13, 2: 23, 3: 20, 4: 33])
    }

    func testSpotEntriesMatchTheFile() {
        // Five entries copied by hand from the file, as a check that does not depend on the digest above.
        let expected = [("DE", 22, "8!n10!n"), ("GB", 22, "4!a6!n8!n"), ("NO", 15, "4!n6!n1!n"),
                        ("RU", 33, "9!n5!n15!c"), ("BR", 29, "8!n5!n10!n1!a1!c")]
        for (code, length, pattern) in expected {
            let entry = IbanTable.entries.first { $0.code == code }
            XCTAssertEqual(entry?.length, length, code)
            XCTAssertEqual(entry?.pattern, pattern, code)
        }
    }

    func testTheSourceAndReleaseAreNamed() {
        XCTAssertTrue(IbanTable.source.contains("stdnum/iban.dat"))
        XCTAssertTrue(IbanTable.source.contains("6070c60af5d4eb747551963105d8a12e3e1d24ff"))
        XCTAssertTrue(IbanTable.release.contains("release 101"))
    }

    func testTheTableMatchesTheSourceFileLineByLine() throws {
        guard let path = ProcessInfo.processInfo.environment["NEXUS_IBAN_SOURCE"] else {
            throw XCTSkip("Set NEXUS_IBAN_SOURCE to a copy of python-stdnum's stdnum/iban.dat at commit 6070c60")
        }
        let text = try String(contentsOfFile: path, encoding: .ascii)
        var comments: [String] = []
        var fileEntries: [(code: String, pattern: String)] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) where !line.isEmpty {
            if line.hasPrefix("#") {
                comments.append(String(line))
                continue
            }
            let marker = " bban=\""
            guard let range = line.range(of: marker), line.hasSuffix("\""), line.dropFirst(2).hasPrefix(" ") else {
                XCTFail("unreadable line: \(line)")
                continue
            }
            let code = String(line.prefix(2))
            let pattern = String(line[range.upperBound...].dropLast())
            fileEntries.append((code, pattern))
        }
        XCTAssertEqual(comments.first, "# generated from iban-registry-v101.txt")
        XCTAssertEqual(fileEntries.map(\.code), IbanTable.entries.map(\.code))
        XCTAssertEqual(fileEntries.map(\.pattern), IbanTable.entries.map(\.pattern))
    }
}
