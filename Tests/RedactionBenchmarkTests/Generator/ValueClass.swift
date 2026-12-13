// Copyright (c) 2026 Vineet Bhatt
// The placeholder classes of benchmarks/redaction/TEMPLATE_FORMAT.md ("Placeholder classes") and their arguments.
// This file only reads and checks a placeholder; drawing its values is a later step.

/// The character classes, each taking one length.
enum CharacterClassKind: String, Equatable {
    case alnum = "ALNUM"
    case upperAlnum = "UPPER_ALNUM"
    case lower = "LOWER"
    case upper = "UPPER"
    case digits = "DIGITS"
    case digits0 = "DIGITS0"
    case hex = "HEX"
    case base64url = "B64URL"
    case base64 = "B64"
    case generated = "G"
    case word = "W"

    /// The smallest and largest length the format allows for the class.
    var allowedLengths: ClosedRange<Int> {
        switch self {
        case .alnum:
            return 3...Placeholders.maximumLength
        case .upperAlnum, .hex:
            return 2...Placeholders.maximumLength
        case .generated:
            return 8...Placeholders.maximumLength
        case .word:
            return 8...14
        case .lower, .upper, .digits, .digits0, .base64url, .base64:
            return 1...Placeholders.maximumLength
        }
    }
}

/// A length argument: `N` or `MIN-MAX`, inclusive.
struct LengthRange: Equatable {
    let minimum: Int
    let maximum: Int
}

/// A named separator (TEMPLATE_FORMAT.md, "Structured classes").
enum Separator: String, Equatable {
    case space
    case space2
    case hyphen
    case bare
}

/// The PHONE formats, each naming an Appendix A phone category.
enum PhoneFormat: String, CaseIterable, Equatable {
    case intl = "INTL"
    case nanp = "NANP"
    case inPrefixed = "IN-PREFIXED"
    case national0 = "NATIONAL-0"
    case intl00 = "INTL-00"
    case fr = "FR"
    case inBare10 = "IN-BARE10"
    case label = "LABEL"
    case nanpSpaced = "NANP-SPACED"
    case intlDots = "INTL-DOTS"
    case nanpBare = "NANP-BARE"
    case in55 = "IN-55"

    /// The styles a second argument may name.
    var styles: [String] {
        switch self {
        case .intl:
            return ["short"]
        case .nanp:
            return ["dash", "dot", "paren", "one"]
        case .inPrefixed:
            return ["plus91", "91", "0"]
        case .national0:
            return ["plain", "paren"]
        case .label:
            return ["grouped", "plus", "cn"]
        case .nanpSpaced:
            return ["plain", "paren", "one"]
        case .in55:
            return ["space", "hyphen"]
        case .intl00, .fr, .inBare10, .intlDots, .nanpBare:
            return []
        }
    }

    /// The span categories a number of this format and style may stand in ("PHONE", "Allowed in").
    func allowedCategories(style: String?) -> [String] {
        switch self {
        case .intl:
            return ["PII-PHONE-INTL"]
        case .nanp:
            return ["PII-PHONE-NANP"]
        case .inPrefixed:
            return ["PII-PHONE-IN-PREFIXED"]
        case .national0:
            return ["PII-PHONE-NATIONAL-0"]
        case .intl00:
            return ["PII-PHONE-INTL-00"]
        case .fr:
            return ["PII-PHONE-FR"]
        case .inBare10:
            return ["PII-PHONE-IN-BARE10"]
        case .label:
            return ["PII-PHONE-LABEL-EN", "PII-PHONE-LABEL-DE", "PII-PHONE-LABEL-ZH"]
        case .nanpSpaced:
            return ["GAP-PHONE-NANP-SPACED"]
        case .intlDots:
            return ["GAP-PHONE-INTL-DOTS"]
        case .nanpBare:
            return ["GAP-PHONE-NANP-BARE"]
        case .in55:
            if style == "hyphen" {
                return ["GAP-PHONE-IN-55"]
            }
            let languages = ["HI", "DE", "ES", "FR", "PT", "JA", "RU"]
            return ["GAP-PHONE-IN-55"] + languages.map { "GAP-PHONE-LABEL-\($0)" }
        }
    }
}

/// The card networks, with the lengths a number must have (TEMPLATE_FORMAT.md, "CARD").
enum CardNetwork: String, CaseIterable, Equatable {
    case visa
    case mastercard
    case amex
    case diners
    case jcb
    case mir
    case discover
    case unionpay
    case rupay
    case maestro

    var lengths: [Int] {
        switch self {
        case .visa:
            return [13, 16, 19]
        case .mastercard:
            return [16]
        case .amex:
            return [15]
        case .diners:
            return Array(14...19)
        case .jcb, .mir, .discover, .unionpay, .rupay:
            return Array(16...19)
        case .maestro:
            return Array(13...19)
        }
    }
}

/// How a CARD placeholder lays out its digits.
enum CardLayout: Equatable {
    case anyLength
    case length(Int)
    case groups([Int], Separator)
}

/// A placeholder's class, with its arguments read and checked.
enum ValueClass: Equatable {
    case characters(CharacterClassKind, LengthRange, upperHex: Bool)
    case words(Int)
    case number(low: UInt64, high: UInt64, width: Int?)
    case jwt(unsecured: Bool)
    case jwe
    case email(ending: String)
    case phone(PhoneFormat, style: String?)
    case card(CardNetwork, CardLayout)
    case aadhaar(Separator)
    case iban(country: String, separator: Separator)
    case uan
    case pan
    case ssn
    case passportIndia
    case choice([String])
    case categoryTag(String)
    /// Stands in, while an item is read, for a placeholder whose class or arguments are wrong.
    /// An item that holds one is never returned, so generation never sees it.
    case invalid

    /// True for every class that produces text; false only for a `CAT` tag.
    var producesText: Bool {
        switch self {
        case .categoryTag, .invalid:
            return false
        default:
            return true
        }
    }
}

/// A placeholder as written, with its class.
struct Placeholder: Equatable {
    let className: String
    let arguments: [String]
    let valueClass: ValueClass
}

enum Placeholders {
    static let maximumLength = 4096

    /// The classes other than the character classes (TEMPLATE_FORMAT.md, "Placeholder classes").
    static let otherClassNames: Set<String> = [
        "WORDS", "NUM", "JWT", "JWE", "EMAIL", "PHONE", "CARD", "AADHAAR", "IBAN", "UAN", "PAN", "SSN", "PASSPORT",
        "CHOICE", "CAT"
    ]

    /// The classes that take no argument.
    static let fixedClassNames: Set<String> = ["JWE", "UAN", "PAN", "SSN"]
    static let maximumNumber: UInt64 = 999_999_999_999_999_999

    /// Reads a placeholder's class and arguments, or says what is wrong with them.
    static func make(className: String, arguments: [String]) -> Result<ValueClass, ItemIssue> {
        // The class is looked up first, so a wrong class or a class that takes no argument is reported as such,
        // not through its argument.
        let isCharacterClass = CharacterClassKind(rawValue: className) != nil
        guard isCharacterClass || otherClassNames.contains(className) else {
            return .failure(ItemIssue(.unknownClass, "no class named \(className)"))
        }
        if fixedClassNames.contains(className) && !arguments.isEmpty {
            return .failure(ItemIssue(.arity, "{\(className)} takes no argument"))
        }
        if className != "CHOICE" {
            // Every valid argument is ASCII, so a non-ASCII one is wrong; it is never compared as Swift text.
            for argument in arguments where !isPlainArgument(argument) {
                let detail = "{\(className)} has an empty argument, or one with a space, tab or non-ASCII character"
                return .failure(ItemIssue(.argument, detail))
            }
        }
        if let kind = CharacterClassKind(rawValue: className) {
            return characterClass(kind, arguments)
        }
        switch className {
        case "WORDS":
            return words(arguments)
        case "NUM":
            return number(arguments)
        case "JWT":
            if arguments.isEmpty {
                return .success(.jwt(unsecured: false))
            }
            if arguments == ["unsecured"] {
                return .success(.jwt(unsecured: true))
            }
            return arityOrArgument(className, arguments, allowed: "no argument or `unsecured`")
        case "JWE":
            return fixed(className, arguments, .jwe)
        case "EMAIL":
            return email(arguments)
        case "PHONE":
            return phone(arguments)
        case "CARD":
            return card(arguments)
        case "AADHAAR":
            return aadhaar(arguments)
        case "IBAN":
            return iban(arguments)
        case "UAN":
            return fixed(className, arguments, .uan)
        case "PAN":
            return fixed(className, arguments, .pan)
        case "SSN":
            return fixed(className, arguments, .ssn)
        case "PASSPORT":
            if arguments == ["IN"] {
                return .success(.passportIndia)
            }
            return arityOrArgument(className, arguments, allowed: "exactly `IN`")
        case "CAT":
            guard arguments.count == 1 else {
                return .failure(ItemIssue(.arity, "{CAT} takes exactly one category ID"))
            }
            return .success(.categoryTag(arguments[0]))
        case "CHOICE":
            return .failure(ItemIssue(.choice, "{CHOICE} needs `:` and at least two options"))
        default:
            return .failure(ItemIssue(.unknownClass, "no class named \(className)"))
        }
    }

    private static func fixed(
        _ name: String,
        _ arguments: [String],
        _ value: ValueClass
    ) -> Result<ValueClass, ItemIssue> {
        guard arguments.isEmpty else {
            return .failure(ItemIssue(.arity, "{\(name)} takes no argument"))
        }
        return .success(value)
    }

    private static func arityOrArgument(
        _ name: String,
        _ arguments: [String],
        allowed: String
    ) -> Result<ValueClass, ItemIssue> {
        let rule: TemplateRule = arguments.count == 1 ? .argument : .arity
        return .failure(ItemIssue(rule, "{\(name)} takes \(allowed)"))
    }

    private static func characterClass(
        _ kind: CharacterClassKind,
        _ arguments: [String]
    ) -> Result<ValueClass, ItemIssue> {
        let name = kind.rawValue
        var upperHex = false
        if kind == .hex, arguments.count == 2 {
            guard arguments[1] == "upper" else {
                return .failure(ItemIssue(.argument, "{HEX:n:…} takes only `upper` as its second argument"))
            }
            upperHex = true
        } else if arguments.count != 1 {
            return .failure(ItemIssue(.arity, "{\(name)} takes exactly one length"))
        }
        guard let length = lengthRange(arguments[0]) else {
            return .failure(ItemIssue(.length, "{\(name):\(arguments[0])} is not a length from 1 to \(maximumLength)"))
        }
        let allowed = kind.allowedLengths
        guard allowed.contains(length.minimum), allowed.contains(length.maximum) else {
            let detail = "{\(name):\(arguments[0])} is outside \(allowed.lowerBound) to \(allowed.upperBound)"
            return .failure(ItemIssue(.length, detail))
        }
        return .success(.characters(kind, length, upperHex: upperHex))
    }

    private static func words(_ arguments: [String]) -> Result<ValueClass, ItemIssue> {
        guard arguments.count == 1 else {
            return .failure(ItemIssue(.arity, "{WORDS} takes exactly one count"))
        }
        guard let count = wholeNumber(arguments[0], allowZero: false), (1...8).contains(count) else {
            return .failure(ItemIssue(.argument, "{WORDS:\(arguments[0])} needs a whole number from 1 to 8"))
        }
        return .success(.words(count))
    }

    private static func number(_ arguments: [String]) -> Result<ValueClass, ItemIssue> {
        guard arguments.count == 1 || arguments.count == 2 else {
            return .failure(ItemIssue(.arity, "{NUM} takes `lo-hi` and an optional width"))
        }
        let bounds = splitAtHyphens(arguments[0])
        guard bounds.count == 2,
              let low = bigWholeNumber(String(bounds[0])),
              let high = bigWholeNumber(String(bounds[1])),
              low <= high,
              high <= maximumNumber else {
            let detail = "{NUM:\(arguments[0])} needs lo-hi with lo ≤ hi ≤ \(maximumNumber)"
            return .failure(ItemIssue(.argument, detail))
        }
        var width: Int?
        if arguments.count == 2 {
            guard let value = wholeNumber(arguments[1], allowZero: false), (1...18).contains(value) else {
                return .failure(ItemIssue(.argument, "{NUM:…:\(arguments[1])} needs a width from 1 to 18"))
            }
            guard value >= String(high).count else {
                return .failure(ItemIssue(.argument, "{NUM:…:\(value)} is narrower than \(high)"))
            }
            width = value
        }
        return .success(.number(low: low, high: high, width: width))
    }

    private static func email(_ arguments: [String]) -> Result<ValueClass, ItemIssue> {
        guard arguments.count == 1 else {
            return .failure(ItemIssue(.arity, "{EMAIL} takes exactly one ending"))
        }
        let ending = arguments[0]
        let known = EmailEndings.covered + EmailEndings.gap
        guard ending.unicodeScalars.allSatisfy({ $0.isASCII }), known.contains(ending.lowercased()) else {
            return .failure(ItemIssue(.argument, "{EMAIL:\(ending)} is not one of Appendix A's email endings"))
        }
        return .success(.email(ending: ending))
    }

    private static func phone(_ arguments: [String]) -> Result<ValueClass, ItemIssue> {
        guard arguments.count == 1 || arguments.count == 2 else {
            return .failure(ItemIssue(.arity, "{PHONE} takes a format and an optional style"))
        }
        guard let format = PhoneFormat(rawValue: arguments[0]) else {
            return .failure(ItemIssue(.argument, "{PHONE:\(arguments[0])} is not a PHONE format"))
        }
        guard arguments.count == 2 else {
            return .success(.phone(format, style: nil))
        }
        guard format.styles.contains(arguments[1]) else {
            return .failure(ItemIssue(.argument, "PHONE:\(format.rawValue) has no style \(arguments[1])"))
        }
        return .success(.phone(format, style: arguments[1]))
    }

    private static func card(_ arguments: [String]) -> Result<ValueClass, ItemIssue> {
        guard (1...3).contains(arguments.count) else {
            return .failure(ItemIssue(.arity, "{CARD} takes a network, then a length or group list, then a separator"))
        }
        guard let network = CardNetwork(rawValue: arguments[0]) else {
            return .failure(ItemIssue(.argument, "{CARD:\(arguments[0])} is not a card network"))
        }
        guard arguments.count > 1 else {
            return .success(.card(network, .anyLength))
        }
        let layout = arguments[1]
        if !layout.unicodeScalars.contains("-") {
            guard arguments.count == 2 else {
                return .failure(ItemIssue(.arity, "a separator follows only a group list, not a length"))
            }
            guard let length = wholeNumber(layout, allowZero: false), network.lengths.contains(length) else {
                return .failure(ItemIssue(.argument, "\(network.rawValue) has no length \(layout)"))
            }
            return .success(.card(network, .length(length)))
        }
        let parts = splitAtHyphens(layout)
        // A group is at most 19 digits, the longest card; checking that first also keeps the sum from overflowing.
        let sizes = parts.compactMap { wholeNumber($0, allowZero: false) }.filter { $0 <= 19 }
        guard sizes.count == parts.count, sizes.count >= 2 else {
            return .failure(ItemIssue(.argument, "\(layout) is not a list of group sizes"))
        }
        guard network.lengths.contains(sizes.reduce(0, +)) else {
            return .failure(ItemIssue(.argument, "groups \(layout) do not add up to a \(network.rawValue) length"))
        }
        var separator = Separator.space
        if arguments.count == 3 {
            guard let named = Separator(rawValue: arguments[2]), named != .bare else {
                return .failure(ItemIssue(.argument, "CARD separators are space, space2 and hyphen"))
            }
            // Only the four groups of 4 (PII-CARD-4X4 and the card rows) may be joined by two spaces.
            guard named != .space2 || sizes == [4, 4, 4, 4] else {
                return .failure(ItemIssue(.argument, "space2 joins only the groups 4-4-4-4"))
            }
            separator = named
        }
        return .success(.card(network, .groups(sizes, separator)))
    }

    private static func aadhaar(_ arguments: [String]) -> Result<ValueClass, ItemIssue> {
        guard arguments.count <= 1 else {
            return .failure(ItemIssue(.arity, "{AADHAAR} takes at most a separator"))
        }
        guard let name = arguments.first else {
            return .success(.aadhaar(.space))
        }
        guard let separator = Separator(rawValue: name), separator != .space2 else {
            return .failure(ItemIssue(.argument, "AADHAAR separators are space, hyphen and bare"))
        }
        return .success(.aadhaar(separator))
    }

    private static func iban(_ arguments: [String]) -> Result<ValueClass, ItemIssue> {
        guard arguments.count == 1 || arguments.count == 2 else {
            return .failure(ItemIssue(.arity, "{IBAN} takes a country code and an optional separator"))
        }
        let country = arguments[0]
        let scalars = Array(country.unicodeScalars)
        guard scalars.count == 2, scalars.allSatisfy({ ("A"..."Z").contains($0) }) else {
            return .failure(ItemIssue(.argument, "{IBAN:\(country)} needs a two-letter upper-case country code"))
        }
        // An unknown country is an argument error, found with the file's other errors, not while drawing.
        guard IbanTable.country(country) != nil else {
            let loaded = IbanTable.countries.isEmpty ? " (the table is not loaded yet)" : ""
            return .failure(ItemIssue(.argument, "{IBAN:\(country)} is not in the IBAN table\(loaded)"))
        }
        var separator = Separator.space
        if arguments.count == 2 {
            guard let named = Separator(rawValue: arguments[1]), named == .space || named == .bare else {
                return .failure(ItemIssue(.argument, "IBAN separators are space and bare"))
            }
            separator = named
        }
        return .success(.iban(country: country, separator: separator))
    }

    /// A length `N` or `MIN-MAX`: whole numbers from 1 to the maximum, MIN ≤ MAX.
    static func lengthRange(_ text: String) -> LengthRange? {
        let parts = splitAtHyphens(text)
        guard parts.count == 1 || parts.count == 2 else {
            return nil
        }
        let values = parts.compactMap { wholeNumber($0, allowZero: false) }
        guard values.count == parts.count, values.allSatisfy({ (1...maximumLength).contains($0) }) else {
            return nil
        }
        guard values[0] <= values[values.count - 1] else {
            return nil
        }
        return LengthRange(minimum: values[0], maximum: values[values.count - 1])
    }

    /// True for a non-empty argument of ASCII characters other than space and tab.
    private static func isPlainArgument(_ argument: String) -> Bool {
        !argument.isEmpty && argument.unicodeScalars.allSatisfy { $0.isASCII && $0 != " " && $0 != "\t" }
    }

    /// Splits at every `-`, comparing scalars, and keeps empty pieces so that `3-` or `4--4` can be rejected.
    static func splitAtHyphens(_ text: String) -> [String] {
        var pieces: [String] = []
        var current = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if scalar == "-" {
                pieces.append(String(current))
                current = String.UnicodeScalarView()
            } else {
                current.append(scalar)
            }
        }
        pieces.append(String(current))
        return pieces
    }

    /// A whole number written with ASCII digits only, no sign and no leading zero (`0` alone if allowed).
    static func wholeNumber(_ text: String, allowZero: Bool) -> Int? {
        guard let value = bigWholeNumber(text), value <= UInt64(Int.max) else {
            return nil
        }
        if value == 0 && !allowZero {
            return nil
        }
        return Int(value)
    }

    private static func bigWholeNumber(_ text: String) -> UInt64? {
        let scalars = Array(text.unicodeScalars)
        guard !scalars.isEmpty, scalars.count <= 19, scalars.allSatisfy({ ("0"..."9").contains($0) }) else {
            return nil
        }
        if scalars.count > 1 && scalars[0] == "0" {
            return nil
        }
        return UInt64(text)
    }
}
