// Copyright (c) 2026 Vineet Bhatt
// The IBAN country table (TEMPLATE_FORMAT.md, "Structured classes", IBAN:CC): each country's IBAN length and
// BBAN pattern.
//
// Owner decision, 2026-12-16 (PROTOCOL.md, "Owner decision on the IBAN table, 2026-12-16"): the codes and
// patterns are copied from python-stdnum's stdnum/iban.dat at commit 6070c60af5d4eb747551963105d8a12e3e1d24ff
// (LGPL-2.1-or-later; THIRD_PARTY_LICENSES.md). That file's header says it was generated from SWIFT's
// iban-registry-v101.txt, release 101; release 101 itself was not read. The held-out writer gets the same file.
// Only the codes and patterns are copied, in the file's order. Each length is 4 plus the number of characters
// its pattern describes, and IbanCountry checks that it is.

/// One country's BBAN pattern, in the registry's notation: groups such as `4!a`, `6!n` or `8!c`.
struct IbanCountry: Equatable {
    let code: String
    let length: Int
    /// The BBAN's character kinds in order: `n` digits, `a` upper-case letters, `c` upper-case letters or digits.
    let bban: [Character]

    /// Reads a pattern such as `4!a6!n8!n`. Returns nil for anything else, a pattern without `!` included.
    init?(code: String, length: Int, pattern: String) {
        var kinds: [Character] = []
        var count = 0
        var sawCount = false
        var expectKind = false
        for character in pattern {
            if expectKind {
                guard "nac".contains(character), count > 0 else {
                    return nil
                }
                kinds += Array(repeating: character, count: count)
                count = 0
                sawCount = false
                expectKind = false
            } else if let digit = character.wholeNumberValue, character.isASCII {
                count = count * 10 + digit
                sawCount = true
            } else if character == "!" && sawCount {
                expectKind = true
            } else {
                return nil
            }
        }
        guard !sawCount, !expectKind, kinds.count + 4 == length else {
            return nil
        }
        self.code = code
        self.length = length
        self.bban = kinds
    }
}

enum IbanTable {
    /// The file the table is copied from.
    static let source = "python-stdnum, stdnum/iban.dat at commit 6070c60af5d4eb747551963105d8a12e3e1d24ff"

    /// The SWIFT IBAN Registry release that the source file's header names.
    static let release = "SWIFT IBAN Registry release 101 (iban-registry-v101.txt)"

    /// Each country's code, IBAN length and BBAN pattern, in the source file's order (alphabetical by code).
    static let entries: [(code: String, length: Int, pattern: String)] = [
        ("AD", 24, "4!n4!n12!c"),
        ("AE", 23, "3!n16!n"),
        ("AL", 28, "8!n16!c"),
        ("AT", 20, "5!n11!n"),
        ("AZ", 28, "4!a20!c"),
        ("BA", 20, "3!n3!n8!n2!n"),
        ("BE", 16, "3!n7!n2!n"),
        ("BG", 22, "4!a4!n2!n8!c"),
        ("BH", 22, "4!a14!c"),
        ("BI", 27, "5!n5!n11!n2!n"),
        ("BR", 29, "8!n5!n10!n1!a1!c"),
        ("BY", 28, "4!c4!n16!c"),
        ("CH", 21, "5!n12!c"),
        ("CR", 22, "4!n14!n"),
        ("CY", 28, "3!n5!n16!c"),
        ("CZ", 24, "4!n16!n"),
        ("DE", 22, "8!n10!n"),
        ("DJ", 27, "5!n5!n11!n2!n"),
        ("DK", 18, "4!n9!n1!n"),
        ("DO", 28, "4!c20!n"),
        ("EE", 20, "2!n14!n"),
        ("EG", 29, "4!n4!n17!n"),
        ("ES", 24, "4!n4!n1!n1!n10!n"),
        ("FI", 18, "3!n11!n"),
        ("FK", 18, "2!a12!n"),
        ("FO", 18, "4!n9!n1!n"),
        ("FR", 27, "5!n5!n11!c2!n"),
        ("GB", 22, "4!a6!n8!n"),
        ("GE", 22, "2!a16!n"),
        ("GI", 23, "4!a15!c"),
        ("GL", 18, "4!n9!n1!n"),
        ("GR", 27, "3!n4!n16!c"),
        ("GT", 28, "4!c20!c"),
        ("HN", 28, "4!a20!n"),
        ("HR", 21, "7!n10!n"),
        ("HU", 28, "3!n4!n1!n15!n1!n"),
        ("IE", 22, "4!a6!n8!n"),
        ("IL", 23, "3!n3!n13!n"),
        ("IQ", 23, "4!a3!n12!n"),
        ("IS", 26, "4!n2!n6!n10!n"),
        ("IT", 27, "1!a5!n5!n12!c"),
        ("JO", 30, "4!a4!n18!c"),
        ("KW", 30, "4!a22!c"),
        ("KZ", 20, "3!n13!c"),
        ("LB", 28, "4!n20!c"),
        ("LC", 32, "4!a24!c"),
        ("LI", 21, "5!n12!c"),
        ("LT", 20, "5!n11!n"),
        ("LU", 20, "3!n13!c"),
        ("LV", 21, "4!a13!c"),
        ("LY", 25, "3!n3!n15!n"),
        ("MC", 27, "5!n5!n11!c2!n"),
        ("MD", 24, "2!c18!c"),
        ("ME", 22, "3!n13!n2!n"),
        ("MK", 19, "3!n10!c2!n"),
        ("MN", 20, "4!n12!n"),
        ("MR", 27, "5!n5!n11!n2!n"),
        ("MT", 31, "4!a5!n18!c"),
        ("MU", 30, "4!a2!n2!n12!n3!n3!a"),
        ("NI", 28, "4!a20!n"),
        ("NL", 18, "4!a10!n"),
        ("NO", 15, "4!n6!n1!n"),
        ("OM", 23, "3!n16!c"),
        ("PK", 24, "4!a16!c"),
        ("PL", 28, "8!n16!n"),
        ("PS", 29, "4!a21!c"),
        ("PT", 25, "4!n4!n11!n2!n"),
        ("QA", 29, "4!a21!c"),
        ("RO", 24, "4!a16!c"),
        ("RS", 22, "3!n13!n2!n"),
        ("RU", 33, "9!n5!n15!c"),
        ("SA", 24, "2!n18!c"),
        ("SC", 31, "4!a2!n2!n16!n3!a"),
        ("SD", 18, "2!n12!n"),
        ("SE", 24, "3!n16!n1!n"),
        ("SI", 19, "5!n8!n2!n"),
        ("SK", 24, "4!n6!n10!n"),
        ("SM", 27, "1!a5!n5!n12!c"),
        ("SO", 23, "4!n3!n12!n"),
        ("ST", 25, "4!n4!n11!n2!n"),
        ("SV", 28, "4!a20!n"),
        ("TL", 23, "3!n14!n2!n"),
        ("TN", 24, "2!n3!n13!n2!n"),
        ("TR", 26, "5!n1!n16!c"),
        ("UA", 29, "6!n19!c"),
        ("VA", 22, "3!n15!n"),
        ("VG", 24, "4!a16!n"),
        ("XK", 20, "4!n10!n2!n"),
        ("YE", 30, "4!a4!n18!c"),
    ]

    /// The countries. An entry whose pattern does not read, or does not match its length, would be left out;
    /// IbanTableTests checks that none is.
    static let countries: [IbanCountry] = entries.compactMap { entry in
        IbanCountry(code: entry.code, length: entry.length, pattern: entry.pattern)
    }

    static func country(_ code: String) -> IbanCountry? {
        countries.first { Array($0.code.unicodeScalars) == Array(code.unicodeScalars) }
    }
}
