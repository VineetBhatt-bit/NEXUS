// Copyright (c) 2026 Vineet Bhatt
// Draws a value for each placeholder class (TEMPLATE_FORMAT.md, "Placeholder classes").
// Each class meets its own guarantees here, by forced positions or by drawing again inside the class. The order of
// draws is fixed by this file, and the corpus-hash test pins it.

import Foundation

/// A drawn value. `head` is context the value puts before its span (only PHONE has one); `text` is the value.
struct DrawnValue: Equatable {
    let head: String
    let text: String

    init(head: String = "", text: String) {
        self.head = head
        self.text = text
    }
}

enum DrawError: Error, Equatable {
    case invalidPlaceholder
    case unknownIbanCountry(String)
}

/// The scalars each character class draws from.
enum Alphabet {
    static let upper = scalars("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    static let lower = scalars("abcdefghijklmnopqrstuvwxyz")
    static let digits = scalars("0123456789")
    static let nonZeroDigits = scalars("123456789")
    static let letters = upper + lower
    static let alphanumeric = upper + lower + digits
    static let upperAlphanumeric = upper + digits
    static let lowerAlphanumeric = lower + digits
    static let hexLower = scalars("0123456789abcdef")
    static let hexUpper = scalars("0123456789ABCDEF")
    static let hexLettersLower = scalars("abcdef")
    static let hexLettersUpper = scalars("ABCDEF")
    static let base64url = upper + lower + digits + scalars("-_")
    static let base64 = upper + lower + digits + scalars("+/")

    static func scalars(_ text: String) -> [Unicode.Scalar] {
        Array(text.unicodeScalars)
    }
}

enum ValueDrawer {
    /// Draws one value from the item's stream.
    static func draw(_ valueClass: ValueClass, stream: inout DrawStream) throws -> DrawnValue {
        switch valueClass {
        case .characters(let kind, let length, let upperHex):
            let count = stream.int(in: length.minimum...length.maximum)
            return DrawnValue(text: characters(kind, count: count, upperHex: upperHex, stream: &stream))
        case .words(let count):
            let words = (0..<count).map { _ in stream.pick(WordList.shortWords) }
            return DrawnValue(text: words.joined(separator: " "))
        case .number(let low, let high, let width):
            return DrawnValue(text: number(low: low, high: high, width: width, stream: &stream))
        case .jwt(let unsecured):
            return DrawnValue(text: jwt(unsecured: unsecured, stream: &stream))
        case .jwe:
            return DrawnValue(text: jwe(stream: &stream))
        case .email(let ending):
            return DrawnValue(text: email(ending: ending, stream: &stream))
        case .phone(let format, let style):
            return PhoneDrawer.draw(format, style: style, stream: &stream)
        case .card(let network, let layout):
            return DrawnValue(text: card(network, layout: layout, stream: &stream))
        case .aadhaar(let separator):
            return DrawnValue(text: aadhaar(separator: separator, stream: &stream))
        case .iban(let country, let separator):
            return DrawnValue(text: try iban(country: country, separator: separator, stream: &stream))
        case .uan:
            return DrawnValue(text: digitString(12, stream: &stream, firstNonZero: true))
        case .pan:
            return DrawnValue(text: pan(stream: &stream))
        case .ssn:
            return DrawnValue(text: ssn(stream: &stream))
        case .passportIndia:
            let letter = String(stream.scalar(from: Alphabet.upper))
            return DrawnValue(text: letter + digitString(7, stream: &stream, firstNonZero: false))
        case .choice(let options):
            return DrawnValue(text: stream.pick(options))
        case .categoryTag:
            return DrawnValue(text: "")
        case .invalid:
            throw DrawError.invalidPlaceholder
        }
    }

    // MARK: - Character classes

    static func characters(
        _ kind: CharacterClassKind,
        count: Int,
        upperHex: Bool,
        stream: inout DrawStream
    ) -> String {
        switch kind {
        case .alnum:
            let required = [Alphabet.upper, Alphabet.lower, Alphabet.digits]
            return forced(count, from: Alphabet.alphanumeric, require: required, stream: &stream)
        case .upperAlnum:
            let required = [Alphabet.upper, Alphabet.digits]
            return forced(count, from: Alphabet.upperAlphanumeric, require: required, stream: &stream)
        case .lower:
            return plain(count, from: Alphabet.lower, stream: &stream)
        case .upper:
            return plain(count, from: Alphabet.upper, stream: &stream)
        case .digits:
            return digitString(count, stream: &stream, firstNonZero: true)
        case .digits0:
            return digitString(count, stream: &stream, firstNonZero: false)
        case .hex:
            let alphabet = upperHex ? Alphabet.hexUpper : Alphabet.hexLower
            let letters = upperHex ? Alphabet.hexLettersUpper : Alphabet.hexLettersLower
            return forced(count, from: alphabet, require: [Alphabet.digits, letters], stream: &stream)
        case .base64url:
            return plain(count, from: Alphabet.base64url, stream: &stream)
        case .base64:
            return plain(count, from: Alphabet.base64, stream: &stream)
        case .generated:
            return generated(count, stream: &stream)
        case .word:
            return stream.pick(WordList.words(ofLength: count))
        }
    }

    static func plain(_ count: Int, from alphabet: [Unicode.Scalar], stream: inout DrawStream) -> String {
        var result = String.UnicodeScalarView()
        for _ in 0..<count {
            result.append(stream.scalar(from: alphabet))
        }
        return String(result)
    }

    /// `count` scalars from `alphabet`, then one scalar of each required set at distinct positions.
    private static func forced(
        _ count: Int,
        from alphabet: [Unicode.Scalar],
        require: [[Unicode.Scalar]],
        stream: inout DrawStream
    ) -> String {
        var scalars = (0..<count).map { _ in stream.scalar(from: alphabet) }
        let positions = stream.distinctIndices(require.count, below: count)
        for (set, position) in zip(require, positions) {
            scalars[position] = stream.scalar(from: set)
        }
        return String(String.UnicodeScalarView(scalars))
    }

    /// G: letters and digits, a lower-case first letter, at least one upper-case letter and one digit, no run of
    /// 8 or more digits, and none of item check 3's letter-and-digit token markers (TEMPLATE_FORMAT.md, G:n).
    /// Drawn again until both rules hold, so a G value always passes item check 3.
    private static func generated(_ count: Int, stream: inout DrawStream) -> String {
        while true {
            var scalars = [stream.scalar(from: Alphabet.lower)]
            scalars += (1..<count).map { _ in stream.scalar(from: Alphabet.alphanumeric) }
            let positions = stream.distinctIndices(2, below: count - 1).map { $0 + 1 }
            scalars[positions[0]] = stream.scalar(from: Alphabet.upper)
            scalars[positions[1]] = stream.scalar(from: Alphabet.digits)
            let text = String(String.UnicodeScalarView(scalars))
            if longestDigitRun(scalars) < 8 && !containsTokenMarker(text) {
                return text
            }
        }
    }

    /// The markers of item check 3's list that a value of letters and digits can hold: `AIza`, `AKIA`, `ASIA`,
    /// `xox`, `eyJ`, and `bot` followed by a digit. The others hold `_`, `-`, `.` or `/`.
    static func containsTokenMarker(_ text: String) -> Bool {
        let scalars = Array(text.unicodeScalars)
        for marker in ["AIza", "AKIA", "ASIA", "xox", "eyJ"] where contains(scalars, Array(marker.unicodeScalars)) {
            return true
        }
        let bot = Array("bot".unicodeScalars)
        guard scalars.count > bot.count else {
            return false
        }
        for start in 0..<(scalars.count - bot.count) where Array(scalars[start..<start + 3]) == bot {
            if ("0"..."9").contains(scalars[start + 3]) {
                return true
            }
        }
        return false
    }

    private static func contains(_ scalars: [Unicode.Scalar], _ part: [Unicode.Scalar]) -> Bool {
        guard scalars.count >= part.count else {
            return false
        }
        return (0...(scalars.count - part.count)).contains { Array(scalars[$0..<$0 + part.count]) == part }
    }

    static func longestDigitRun(_ scalars: [Unicode.Scalar]) -> Int {
        var longest = 0
        var run = 0
        for scalar in scalars {
            run = ("0"..."9").contains(scalar) ? run + 1 : 0
            longest = max(longest, run)
        }
        return longest
    }

    static func digitString(_ count: Int, stream: inout DrawStream, firstNonZero: Bool) -> String {
        guard count > 0 else {
            return ""
        }
        let first = stream.scalar(from: firstNonZero ? Alphabet.nonZeroDigits : Alphabet.digits)
        return String(first) + plain(count - 1, from: Alphabet.digits, stream: &stream)
    }

    // MARK: - Numbers

    private static func number(low: UInt64, high: UInt64, width: Int?, stream: inout DrawStream) -> String {
        let text = String(stream.value(in: low...high))
        guard let width, text.count < width else {
            return text
        }
        return String(repeating: "0", count: width - text.count) + text
    }

    // MARK: - JWT and JWE

    static func base64url(_ text: String) -> String {
        base64url(Data(text.utf8))
    }

    /// Base64url without padding (RFC 4648, section 5).
    static func base64url(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// `count` random bytes, one draw each.
    static func randomBytes(_ count: Int, stream: inout DrawStream) -> Data {
        Data((0..<count).map { _ in UInt8(stream.below(256)) })
    }

    /// Each algorithm's signature size in bytes; its base64url is 43, 64, 86, 86 and 342 characters.
    static let signatureByteCounts: [String: Int] = ["HS256": 32, "HS384": 48, "HS512": 64, "ES256": 64, "RS256": 256]
    private static let jwtAlgorithms = ["HS256", "HS384", "HS512", "ES256", "RS256"]

    private static func jwt(unsecured: Bool, stream: inout DrawStream) -> String {
        let algorithm = unsecured ? "none" : stream.pick(jwtAlgorithms)
        let header = "{\"alg\":\"\(algorithm)\",\"typ\":\"JWT\"}"
        let payload = jwtPayload(stream: &stream)
        let signature: String
        if unsecured {
            signature = ""
        } else {
            signature = base64url(randomBytes(signatureByteCounts[algorithm] ?? 32, stream: &stream))
        }
        return base64url(header) + "." + base64url(payload) + "." + signature
    }

    /// 2 to 5 claims, a subset of iss, sub, aud, iat, exp and jti in that order, with no personal data.
    private static func jwtPayload(stream: inout DrawStream) -> String {
        let names = ["iss", "sub", "aud", "iat", "exp", "jti"]
        let count = stream.int(in: 2...5)
        let chosen = stream.distinctIndices(count, below: names.count).sorted()
        var claims: [String] = []
        for index in chosen {
            let name = names[index]
            let value: String
            switch name {
            case "iss", "aud":
                let host = characters(.lower, count: stream.int(in: 4...8), upperHex: false, stream: &stream)
                let domain = stream.pick(["example.com", "example.org", "example.net"])
                value = "\"https://\(host).\(domain)\""
            case "sub", "jti":
                let identifier = characters(.alnum, count: stream.int(in: 8...16), upperHex: false, stream: &stream)
                value = "\"" + identifier + "\""
            default:
                value = String(stream.value(in: 1_700_000_000...1_900_000_000))
            }
            claims.append("\"\(name)\":\(value)")
        }
        return "{" + claims.joined(separator: ",") + "}"
    }

    private static func jwe(stream: inout DrawStream) -> String {
        let algorithm = stream.pick(["RSA-OAEP", "A256KW", "dir"])
        let encryption = stream.pick(["A128GCM", "A256GCM"])
        let header = base64url("{\"alg\":\"\(algorithm)\",\"enc\":\"\(encryption)\"}")
        // Byte sizes: an RSA-OAEP key of 256 bytes; an AES key wrapped by A256KW, 40 bytes for A256GCM's 32-byte
        // key and 24 for A128GCM's 16; none for dir. A 12-byte IV, 15 to 60 bytes of ciphertext, a 16-byte tag.
        let keyBytes: Int
        switch algorithm {
        case "RSA-OAEP":
            keyBytes = 256
        case "A256KW":
            keyBytes = encryption == "A256GCM" ? 40 : 24
        default:
            keyBytes = 0
        }
        while true {
            let key = base64url(randomBytes(keyBytes, stream: &stream))
            let vector = base64url(randomBytes(12, stream: &stream))
            let cipher = base64url(randomBytes(stream.int(in: 15...60), stream: &stream))
            let tag = base64url(randomBytes(16, stream: &stream))
            let later = [key, vector, cipher, tag]
            if !later.contains(where: { $0.hasPrefix("eyJ") }) {
                return ([header] + later).joined(separator: ".")
            }
        }
    }

    // MARK: - EMAIL

    private static func email(ending: String, stream: inout DrawStream) -> String {
        var local = ""
        repeat {
            let first = String(stream.scalar(from: Alphabet.lower))
            local = first + plain(stream.int(in: 2...11), from: Alphabet.lowerAlphanumeric, stream: &stream)
        } while !isAllowedLocalPart(local)
        let first = String(stream.scalar(from: Alphabet.lower))
        let label = first + plain(stream.int(in: 2...9), from: Alphabet.lowerAlphanumeric, stream: &stream)
        if TemplateRules.endingCase(ending) == .upper {
            return local.uppercased() + "@" + label.uppercased() + "." + ending
        }
        return local + "@" + label + "." + ending
    }

    /// A local part is never `git`: `git@` starts an ssh remote, which PII-EMAIL's form leaves out.
    static func isAllowedLocalPart(_ local: String) -> Bool {
        local != "git"
    }

    // MARK: - CARD

    /// A network's prefixes: a range counts as one entry, and `width` is its number of digits.
    private struct PrefixRange {
        let range: ClosedRange<Int>
        let width: Int
    }

    private static func prefixes(_ network: CardNetwork) -> [PrefixRange] {
        func entry(_ range: ClosedRange<Int>) -> PrefixRange {
            PrefixRange(range: range, width: String(range.lowerBound).count)
        }
        switch network {
        case .visa:
            return [entry(4...4)]
        case .mastercard:
            return [entry(51...55), entry(2221...2720)]
        case .amex:
            return [entry(34...34), entry(37...37)]
        case .diners:
            return [entry(300...305), entry(36...36), entry(38...38), entry(39...39)]
        case .jcb:
            return [entry(3528...3589)]
        case .mir:
            return [entry(2200...2204)]
        case .discover:
            return [entry(6011...6011), entry(644...649), entry(65...65)]
        case .unionpay:
            return [entry(62...62)]
        case .rupay:
            return [entry(60...60), entry(81...81), entry(82...82), entry(508...508)]
        case .maestro:
            // 50, but not 508, which the table gives to RuPay: card() draws 50's third digit from 0-7 and 9.
            return [entry(50...50), entry(56...58)]
        }
    }

    private static func card(_ network: CardNetwork, layout: CardLayout, stream: inout DrawStream) -> String {
        let length: Int
        var groups: [Int]?
        var separator = " "
        switch layout {
        case .anyLength:
            length = stream.pick(network.lengths)
        case .length(let fixed):
            length = fixed
        case .groups(let sizes, let named):
            length = sizes.reduce(0, +)
            groups = sizes
            separator = separatorText(named)
        }
        var digits: [Int] = []
        repeat {
            let entry = stream.pick(prefixes(network))
            let prefix = stream.int(in: entry.range)
            digits = String(prefix).compactMap(\.wholeNumberValue)
            if network == .maestro && prefix == 50 {
                digits.append(stream.pick([0, 1, 2, 3, 4, 5, 6, 7, 9]))
            }
            while digits.count < length - 1 {
                digits.append(stream.int(in: 0...9))
            }
            digits.append(Checksums.luhnCheckDigit(for: digits))
        } while !Checksums.isPaymentCard(digits) || hasLaterGroupStartingWithZero(digits, groups: groups)
        let text = digits.map(String.init).joined()
        guard let groups else {
            return text
        }
        return grouped(text, sizes: groups, separator: separator)
    }

    /// With more than four groups (the 19-digit 4-4-4-4-3 row), a later group starting with `0` lets the tail read
    /// as a UK national number (PII-PHONE-NATIONAL-0), and the whole card would then be masked; such a draw is
    /// made again.
    static func hasLaterGroupStartingWithZero(_ digits: [Int], groups: [Int]?) -> Bool {
        guard let groups, groups.count > 4 else {
            return false
        }
        var start = 0
        for (index, size) in groups.enumerated() {
            if index > 0 && digits[start] == 0 {
                return true
            }
            start += size
        }
        return false
    }

    static func separatorText(_ separator: Separator) -> String {
        switch separator {
        case .space:
            return " "
        case .space2:
            return "  "
        case .hyphen:
            return "-"
        case .bare:
            return ""
        }
    }

    /// Splits `text` into groups of the given sizes, joined by `separator`.
    static func grouped(_ text: String, sizes: [Int], separator: String) -> String {
        var scalars = Array(text.unicodeScalars)[...]
        var parts: [String] = []
        for size in sizes {
            parts.append(String(String.UnicodeScalarView(scalars.prefix(size))))
            scalars = scalars.dropFirst(size)
        }
        return parts.joined(separator: separator)
    }

    // MARK: - Identity numbers

    private static func aadhaar(separator: Separator, stream: inout DrawStream) -> String {
        while true {
            var digits = [stream.int(in: 2...9)]
            for _ in 0..<10 {
                digits.append(stream.int(in: 0...9))
            }
            digits.append(Checksums.verhoeffCheckDigit(for: digits))
            if isYearRow(digits) || (separator == .bare && readsAsIndianPrefixed(digits)) {
                continue
            }
            return grouped(digits.map(String.init).joined(), sizes: [4, 4, 4], separator: separatorText(separator))
        }
    }

    /// A bare number starting `91` and a digit from 6 to 9 fits PII-PHONE-IN-PREFIXED (`91`, then a mobile), so it
    /// would not be a GAP-AADHAAR-UNGROUPED item.
    static func readsAsIndianPrefixed(_ digits: [Int]) -> Bool {
        digits.count >= 3 && digits[0] == 9 && digits[1] == 1 && (6...9).contains(digits[2])
    }

    /// True when the three groups of 4 digits are all years from 1900 to 2099, which PII-AADHAAR does not accept.
    static func isYearRow(_ digits: [Int]) -> Bool {
        guard digits.count == 12 else {
            return false
        }
        let groups = stride(from: 0, to: 12, by: 4).map { digits[$0..<$0 + 4].reduce(0) { $0 * 10 + $1 } }
        return groups.allSatisfy { (1900...2099).contains($0) }
    }

    private static func iban(country code: String, separator: Separator, stream: inout DrawStream) throws -> String {
        guard let country = IbanTable.country(code) else {
            throw DrawError.unknownIbanCountry(code)
        }
        return iban(country, separator: separator, stream: &stream)
    }

    /// An IBAN for a country entry; kept apart from the table so tests can give their own entry.
    static func iban(_ country: IbanCountry, separator: Separator, stream: inout DrawStream) -> String {
        let code = country.code
        var bban = String.UnicodeScalarView()
        for kind in country.bban {
            switch kind {
            case "n":
                bban.append(stream.scalar(from: Alphabet.digits))
            case "a":
                bban.append(stream.scalar(from: Alphabet.upper))
            default:
                bban.append(stream.scalar(from: Alphabet.upperAlphanumeric))
            }
        }
        let text = String(bban)
        let check = Checksums.ibanCheckDigits(country: code, bban: text) ?? "00"
        let iban = code + check + text
        guard separator == .space else {
            return iban
        }
        let sizes = stride(from: 0, to: iban.count, by: 4).map { min(4, iban.count - $0) }
        return grouped(iban, sizes: sizes, separator: " ")
    }

    private static let panHolderTypes = Alphabet.scalars("PCHFATBLJG")

    private static func pan(stream: inout DrawStream) -> String {
        let start = plain(3, from: Alphabet.upper, stream: &stream)
        let holder = String(stream.scalar(from: panHolderTypes))
        let letter = String(stream.scalar(from: Alphabet.upper))
        let digits = digitString(4, stream: &stream, firstNonZero: false)
        let last = String(stream.scalar(from: Alphabet.upper))
        return start + holder + letter + digits + last
    }

    /// An SSN the SSA never issues: one of three conditions is drawn, and the other parts are issuable values.
    /// Issuable areas start at 010: an area of 001 to 009 would read as an international number after `00`.
    private static func ssn(stream: inout DrawStream) -> String {
        func padded(_ value: Int, _ width: Int) -> String {
            let text = String(value)
            return String(repeating: "0", count: width - text.count) + text
        }
        let issuableAreas = Array(10...665) + Array(667...899)
        let unissuedAreas = [0, 666] + Array(900...999)
        var area = stream.pick(issuableAreas)
        var group = stream.int(in: 1...99)
        var serial = stream.int(in: 1...9999)
        switch stream.int(in: 0...2) {
        case 0:
            area = stream.pick(unissuedAreas)
        case 1:
            group = 0
        default:
            serial = 0
        }
        return padded(area, 3) + "-" + padded(group, 2) + "-" + padded(serial, 4)
    }
}
