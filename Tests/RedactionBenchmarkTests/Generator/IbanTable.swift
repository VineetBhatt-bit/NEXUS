// Copyright (c) 2026 Vineet Bhatt
// The IBAN country table (TEMPLATE_FORMAT.md, "Structured classes", IBAN:CC): each country's IBAN length and
// BBAN pattern, from the SWIFT IBAN Registry release given to the held-out writer.
//
// The table is empty until the registry file is supplied. SWIFT's site refuses automated downloads, so the
// owner downloads it; only the lengths and patterns are copied here, with the release named, never the file.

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
    /// The SWIFT IBAN Registry release the table was copied from, or nil while the table is empty.
    static let release: String? = nil

    /// The countries, in the registry's order.
    static let countries: [IbanCountry] = []

    static func country(_ code: String) -> IbanCountry? {
        countries.first { Array($0.code.unicodeScalars) == Array(code.unicodeScalars) }
    }
}
