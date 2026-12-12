// Copyright (c) 2026 Vineet Bhatt
// A strict JSON reader for one template line (RFC 8259).
// Foundation's JSONSerialization keeps one of two duplicate keys without saying so, and TEMPLATE_FORMAT.md
// makes a duplicate key an error, so the benchmark reads template lines with this parser instead.

/// A parsed JSON value. Numbers keep their literal text, so the reader can tell `6` from `6.0`.
enum JSONValue: Equatable {
    case string(String)
    case number(String)
    case bool(Bool)
    case null
    case array([JSONValue])
    case object([JSONMember])
}

/// One member of a JSON object, in the order written.
struct JSONMember: Equatable {
    let key: String
    let value: JSONValue
}

/// Why a template line is not one valid JSON object.
enum JSONLineError: Error, Equatable {
    case syntax(String)
    case notAnObject
    case trailingText
}

/// One line's object, with the problems that do not stop it being read.
/// A duplicate key keeps its first value, and an unpaired surrogate escape becomes U+FFFD, so the caller can
/// still read the template's ID and check its other fields.
struct JSONObjectLine: Equatable {
    let members: [JSONMember]
    let duplicateKeys: [String]
    let unpairedSurrogates: Int
}

/// Reads exactly one JSON object from a line, optionally surrounded by spaces or tabs.
struct StrictJSONLine {
    private let scalars: [Unicode.Scalar]
    private var index = 0
    private var depth = 0
    private var duplicateKeys: [String] = []
    private var unpairedSurrogates = 0
    private static let maximumDepth = 64

    private init(_ text: String) {
        scalars = Array(text.unicodeScalars)
    }

    /// The line's object, or why the line is not exactly one object.
    static func parseObject(_ line: String) -> Result<JSONObjectLine, JSONLineError> {
        var reader = StrictJSONLine(line)
        reader.skipSpacesAndTabs()
        guard reader.peek() == "{" else {
            return .failure(reader.index < reader.scalars.count ? .notAnObject : .syntax("empty line"))
        }
        let value: JSONValue
        do {
            value = try reader.parseValue()
        } catch let error as JSONLineError {
            return .failure(error)
        } catch {
            return .failure(.syntax("unexpected error"))
        }
        reader.skipSpacesAndTabs()
        guard reader.index == reader.scalars.count else {
            return .failure(.trailingText)
        }
        guard case .object(let members) = value else {
            return .failure(.notAnObject)
        }
        let object = JSONObjectLine(
            members: members,
            duplicateKeys: reader.duplicateKeys,
            unpairedSurrogates: reader.unpairedSurrogates
        )
        return .success(object)
    }

    private func peek() -> Unicode.Scalar? {
        index < scalars.count ? scalars[index] : nil
    }

    private mutating func skipSpacesAndTabs() {
        while let scalar = peek(), scalar == " " || scalar == "\t" {
            index += 1
        }
    }

    /// JSON whitespace. A line never holds LF, and a CR is rejected before parsing, so this is spaces and tabs.
    private mutating func skipWhitespace() {
        skipSpacesAndTabs()
    }

    private mutating func expect(_ scalar: Unicode.Scalar) throws {
        guard peek() == scalar else {
            throw JSONLineError.syntax("expected \"\(scalar)\" at \(index)")
        }
        index += 1
    }

    private mutating func parseValue() throws -> JSONValue {
        skipWhitespace()
        guard let scalar = peek() else {
            throw JSONLineError.syntax("value expected at \(index)")
        }
        switch scalar {
        case "{":
            return try parseObjectValue()
        case "[":
            return try parseArray()
        case "\"":
            return .string(try parseString())
        case "t":
            try parseLiteral("true")
            return .bool(true)
        case "f":
            try parseLiteral("false")
            return .bool(false)
        case "n":
            try parseLiteral("null")
            return .null
        case "-", "0"..."9":
            return .number(try parseNumber())
        default:
            throw JSONLineError.syntax("unexpected \"\(scalar)\" at \(index)")
        }
    }

    private mutating func enter() throws {
        depth += 1
        guard depth <= Self.maximumDepth else {
            throw JSONLineError.syntax("nesting deeper than \(Self.maximumDepth)")
        }
    }

    private mutating func parseObjectValue() throws -> JSONValue {
        try enter()
        defer {
            depth -= 1
        }
        try expect("{")
        var members: [JSONMember] = []
        var keys: Set<String> = []
        skipWhitespace()
        if peek() == "}" {
            index += 1
            return .object(members)
        }
        while true {
            skipWhitespace()
            guard peek() == "\"" else {
                throw JSONLineError.syntax("key expected at \(index)")
            }
            let key = try parseString()
            // Keys are compared as scalars, so "é" written two ways counts as two keys, as RFC 8259 compares them.
            let scalarKey = key.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: " ")
            let isFirst = keys.insert(scalarKey).inserted
            if !isFirst {
                duplicateKeys.append(key)
            }
            skipWhitespace()
            try expect(":")
            let value = try parseValue()
            if isFirst {
                members.append(JSONMember(key: key, value: value))
            }
            skipWhitespace()
            if peek() == "," {
                index += 1
                continue
            }
            try expect("}")
            return .object(members)
        }
    }

    private mutating func parseArray() throws -> JSONValue {
        try enter()
        defer {
            depth -= 1
        }
        try expect("[")
        var values: [JSONValue] = []
        skipWhitespace()
        if peek() == "]" {
            index += 1
            return .array(values)
        }
        while true {
            values.append(try parseValue())
            skipWhitespace()
            if peek() == "," {
                index += 1
                continue
            }
            try expect("]")
            return .array(values)
        }
    }

    private mutating func parseLiteral(_ word: String) throws {
        for expected in word.unicodeScalars {
            guard peek() == expected else {
                throw JSONLineError.syntax("invalid literal at \(index)")
            }
            index += 1
        }
    }

    private mutating func parseNumber() throws -> String {
        let start = index
        if peek() == "-" {
            index += 1
        }
        guard let first = peek(), ("0"..."9").contains(first) else {
            throw JSONLineError.syntax("digit expected at \(index)")
        }
        if first == "0" {
            index += 1
        } else {
            skipDigits()
        }
        if peek() == "." {
            index += 1
            guard skipDigits() > 0 else {
                throw JSONLineError.syntax("digit expected after \".\" at \(index)")
            }
        }
        if peek() == "e" || peek() == "E" {
            index += 1
            if peek() == "+" || peek() == "-" {
                index += 1
            }
            guard skipDigits() > 0 else {
                throw JSONLineError.syntax("digit expected in exponent at \(index)")
            }
        }
        return String(String.UnicodeScalarView(scalars[start..<index]))
    }

    @discardableResult
    private mutating func skipDigits() -> Int {
        var count = 0
        while let scalar = peek(), ("0"..."9").contains(scalar) {
            index += 1
            count += 1
        }
        return count
    }

    private mutating func parseString() throws -> String {
        try expect("\"")
        var result = String.UnicodeScalarView()
        while true {
            guard let scalar = peek() else {
                throw JSONLineError.syntax("unterminated string")
            }
            index += 1
            switch scalar {
            case "\"":
                return String(result)
            case "\\":
                result.append(try parseEscape())
            default:
                guard scalar.value >= 0x20 else {
                    throw JSONLineError.syntax("raw control character U+\(hex4(scalar.value)) in a string")
                }
                result.append(scalar)
            }
        }
    }

    private mutating func parseEscape() throws -> Unicode.Scalar {
        guard let scalar = peek() else {
            throw JSONLineError.syntax("unterminated escape")
        }
        index += 1
        switch scalar {
        case "\"":
            return "\""
        case "\\":
            return "\\"
        case "/":
            return "/"
        case "b":
            return "\u{08}"
        case "f":
            return "\u{0C}"
        case "n":
            return "\n"
        case "r":
            return "\r"
        case "t":
            return "\t"
        case "u":
            return try parseUnicodeEscape()
        default:
            throw JSONLineError.syntax("invalid escape \\\(scalar)")
        }
    }

    private mutating func parseUnicodeEscape() throws -> Unicode.Scalar {
        let first = try parseHex4()
        guard (0xD800...0xDFFF).contains(first) else {
            // Every other four-digit value is a scalar.
            return Unicode.Scalar(first) ?? "\u{FFFD}"
        }
        guard (0xD800...0xDBFF).contains(first), let second = lowSurrogateEscapeAhead() else {
            unpairedSurrogates += 1
            return "\u{FFFD}"
        }
        index += 6
        let value = 0x10000 + ((first - 0xD800) << 10) + (second - 0xDC00)
        return Unicode.Scalar(value) ?? "\u{FFFD}"
    }

    /// The value of a `\uDC00`–`\uDFFF` escape starting at the current index, without reading it.
    /// Anything else, a valid escape of another value included, is left for the next read.
    private func lowSurrogateEscapeAhead() -> UInt32? {
        guard index + 5 < scalars.count, scalars[index] == "\\", scalars[index + 1] == "u" else {
            return nil
        }
        var value: UInt32 = 0
        for offset in 2..<6 {
            guard let digit = hexValue(scalars[index + offset]) else {
                return nil
            }
            value = value * 16 + digit
        }
        return (0xDC00...0xDFFF).contains(value) ? value : nil
    }

    private mutating func parseHex4() throws -> UInt32 {
        var value: UInt32 = 0
        for _ in 0..<4 {
            guard let scalar = peek(), let digit = hexValue(scalar) else {
                throw JSONLineError.syntax("four hexadecimal digits expected after \\u at \(index)")
            }
            value = value * 16 + digit
            index += 1
        }
        return value
    }

    private func hexValue(_ scalar: Unicode.Scalar) -> UInt32? {
        switch scalar {
        case "0"..."9":
            return scalar.value - 0x30
        case "a"..."f":
            return scalar.value - 0x61 + 10
        case "A"..."F":
            return scalar.value - 0x41 + 10
        default:
            return nil
        }
    }

    private func hex4(_ value: UInt32) -> String {
        let digits = String(value, radix: 16, uppercase: true)
        return String(repeating: "0", count: max(0, 4 - digits.count)) + digits
    }
}
