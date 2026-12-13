// Copyright (c) 2026 Vineet Bhatt
// Check digits and acceptance tests that the value classes and the item checks share.
// Each follows its public definition, never the redaction code, so a change to the code cannot change the corpus.

enum Checksums {
    // MARK: - Luhn (ISO/IEC 7812-1)

    /// True when the digits pass the Luhn check.
    static func passesLuhn(_ digits: [Int]) -> Bool {
        luhnSum(digits) % 10 == 0
    }

    /// The digit that, appended, makes `digits` pass the Luhn check.
    static func luhnCheckDigit(for digits: [Int]) -> Int {
        (10 - luhnSum(digits + [0]) % 10) % 10
    }

    private static func luhnSum(_ digits: [Int]) -> Int {
        var sum = 0
        for (index, digit) in digits.reversed().enumerated() {
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }
        return sum
    }

    // MARK: - Payment cards (Appendix A, PII-CARD-4X4; TEMPLATE_FORMAT.md, "CARD")

    /// True when the prefix and length match the card network table of TEMPLATE_FORMAT.md, "CARD".
    static func matchesCardNetwork(_ digits: [Int]) -> Bool {
        func prefix(_ count: Int) -> Int {
            digits.prefix(count).reduce(0) { $0 * 10 + $1 }
        }
        let length = digits.count
        let two = prefix(2)
        let three = prefix(3)
        let four = prefix(4)
        let longCard = (16...19).contains(length)
        if prefix(1) == 4 {
            return [13, 16, 19].contains(length)
        }
        if (51...55).contains(two) || (2221...2720).contains(four) {
            return length == 16
        }
        if two == 34 || two == 37 {
            return length == 15
        }
        if (2200...2204).contains(four) || (3528...3589).contains(four) {
            return longCard
        }
        if (300...305).contains(three) || [36, 38, 39].contains(two) {
            return (14...19).contains(length)
        }
        if four == 6011 || (644...649).contains(three) || [60, 62, 65, 81, 82].contains(two) || three == 508 {
            return longCard
        }
        if two == 50 || (56...58).contains(two) {
            return (13...19).contains(length)
        }
        return false
    }

    /// PII-CARD-4X4's acceptance: digits not all the same, prefix and length in the table, and the Luhn check.
    static func isPaymentCard(_ digits: [Int]) -> Bool {
        Set(digits).count > 1 && matchesCardNetwork(digits) && passesLuhn(digits)
    }

    // MARK: - Verhoeff (Verhoeff, 1969), used by Aadhaar

    private static let multiplication: [[Int]] = [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
        [1, 2, 3, 4, 0, 6, 7, 8, 9, 5],
        [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
        [3, 4, 0, 1, 2, 8, 9, 5, 6, 7],
        [4, 0, 1, 2, 3, 9, 5, 6, 7, 8],
        [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
        [6, 5, 9, 8, 7, 1, 0, 4, 3, 2],
        [7, 6, 5, 9, 8, 2, 1, 0, 4, 3],
        [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
        [9, 8, 7, 6, 5, 4, 3, 2, 1, 0]
    ]

    private static let permutation: [[Int]] = [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
        [1, 5, 7, 6, 2, 8, 3, 0, 9, 4],
        [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
        [8, 9, 1, 6, 0, 4, 3, 5, 2, 7],
        [9, 4, 5, 3, 1, 2, 6, 8, 7, 0],
        [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
        [2, 7, 9, 3, 8, 0, 6, 4, 1, 5],
        [7, 0, 4, 6, 9, 1, 3, 2, 5, 8]
    ]

    private static let inverse = [0, 4, 3, 2, 1, 5, 6, 7, 8, 9]

    /// True when the digits, the last being the check digit, pass the Verhoeff check.
    static func passesVerhoeff(_ digits: [Int]) -> Bool {
        var check = 0
        for (index, digit) in digits.reversed().enumerated() {
            check = multiplication[check][permutation[index % 8][digit]]
        }
        return check == 0
    }

    /// The Verhoeff check digit for `digits`.
    static func verhoeffCheckDigit(for digits: [Int]) -> Int {
        var check = 0
        for (index, digit) in digits.reversed().enumerated() {
            check = multiplication[check][permutation[(index + 1) % 8][digit]]
        }
        return inverse[check]
    }

    // MARK: - ISO 7064 MOD 97-10, used by IBAN

    /// The remainder, modulo 97, of an IBAN's characters after the first four are moved to the end and letters
    /// become 10 to 35. A valid IBAN gives 1. Returns nil for any character other than A-Z and 0-9.
    static func ibanRemainder(_ iban: String) -> Int? {
        let scalars = Array(iban.unicodeScalars)
        guard scalars.count > 4 else {
            return nil
        }
        var remainder = 0
        for scalar in scalars[4...] + scalars[..<4] {
            if ("0"..."9").contains(scalar) {
                remainder = (remainder * 10 + Int(scalar.value - 48)) % 97
            } else if ("A"..."Z").contains(scalar) {
                remainder = (remainder * 100 + Int(scalar.value - 55)) % 97
            } else {
                return nil
            }
        }
        return remainder
    }

    /// The two check digits for a country code and BBAN.
    static func ibanCheckDigits(country: String, bban: String) -> String? {
        guard let remainder = ibanRemainder(country + "00" + bban) else {
            return nil
        }
        let check = 98 - remainder
        return check < 10 ? "0\(check)" : "\(check)"
    }

    // MARK: - Digit patterns

    /// True when the digits hold a run of `length` identical digits.
    static func hasRunOfIdenticalDigits(_ digits: [Int], length: Int) -> Bool {
        var run = 0
        var previous = -1
        for digit in digits {
            run = digit == previous ? run + 1 : 1
            previous = digit
            if run >= length {
                return true
            }
        }
        return false
    }

    /// True when the first 8 digits read as a date in YYYYMMDD or DDMMYYYY form with a year from 1900 to 2099
    /// (Appendix A, PII-PHONE-LABEL-EN).
    static func startsWithDate(_ digits: [Int]) -> Bool {
        guard digits.count >= 8 else {
            return false
        }
        func number(_ range: Range<Int>) -> Int {
            digits[range].reduce(0) { $0 * 10 + $1 }
        }
        func isDate(year: Int, month: Int, day: Int) -> Bool {
            (1900...2099).contains(year) && (1...12).contains(month) && (1...31).contains(day)
        }
        let yearFirst = isDate(year: number(0..<4), month: number(4..<6), day: number(6..<8))
        let dayFirst = isDate(year: number(4..<8), month: number(2..<4), day: number(0..<2))
        return yearFirst || dayFirst
    }
}
