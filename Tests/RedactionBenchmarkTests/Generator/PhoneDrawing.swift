// Copyright (c) 2026 Vineet Bhatt
// Draws PHONE values (TEMPLATE_FORMAT.md, "PHONE"). Each value is its span text, with the head that Appendix A's
// span boundary leaves out (`+`, `00` or `(`) returned apart, for the generator to write before the span.

enum PhoneDrawer {
    /// E.164 country codes for INTL, INTL-00 and INTL-DOTS. 1 and 91 are left out: they belong to the North
    /// American and Indian formats.
    static let countryCodes = [
        "20", "27", "30", "31", "32", "33", "34", "36", "39", "40", "41", "43", "44", "45", "46", "47", "48", "49",
        "52", "54", "55", "60", "61", "62", "63", "64", "65", "66", "81", "82", "84", "86", "90", "92", "94",
        "234", "254", "351", "353", "358", "420", "852", "880", "966", "971", "972"
    ]

    static func draw(_ format: PhoneFormat, style: String?, stream: inout DrawStream) -> DrawnValue {
        let chosen = style ?? defaultStyle(format, stream: &stream)
        while true {
            let value = drawOnce(format, style: chosen, stream: &stream)
            let digits = value.text.compactMap(\.wholeNumberValue)
            // No PHONE number has a run of 5 identical digits, whatever its row says.
            let noRun = !Checksums.hasRunOfIdenticalDigits(digits, length: 5)
            if noRun && extraCheck(format, chosen, digits) && !readsAsNorthAmerican(format, value.text) {
                return value
            }
        }
    }

    /// An INTL-DOTS number whose digits after the `+` read `NXX.NXX.XXXX` fits PII-PHONE-NANP's form (a `+` does
    /// not stop it), so it would not be a gap item; such a draw is made again.
    static func readsAsNorthAmerican(_ format: PhoneFormat, _ text: String) -> Bool {
        guard format == .intlDots else {
            return false
        }
        let groups = text.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard groups.map(\.count) == [3, 3, 4] else {
            return false
        }
        let leads = groups.prefix(2).compactMap { $0.first?.wholeNumberValue }
        return leads.count == 2 && leads.allSatisfy { (2...9).contains($0) }
    }

    /// INTL gives its standard form and IN-55 its space unless a style is written; other formats draw one.
    private static func defaultStyle(_ format: PhoneFormat, stream: inout DrawStream) -> String? {
        switch format {
        case .intl:
            return nil
        case .in55:
            return "space"
        default:
            return format.styles.isEmpty ? nil : stream.pick(format.styles)
        }
    }

    /// The labelled form's own rules: `grouped` and `plus` never start with 1, and no first 8 digits read as a date.
    private static func extraCheck(_ format: PhoneFormat, _ style: String?, _ digits: [Int]) -> Bool {
        guard format == .label else {
            return true
        }
        if style != "cn" && digits.first == 1 {
            return false
        }
        return !Checksums.startsWithDate(digits)
    }

    private static func drawOnce(
        _ format: PhoneFormat,
        style: String?,
        stream: inout DrawStream
    ) -> DrawnValue {
        switch format {
        case .intl:
            let separator = stream.pick([" ", "-"])
            let total = style == "short" ? stream.int(in: 8...9) : stream.int(in: 10...15)
            return DrawnValue(head: "+", text: international(total: total, separator: separator, stream: &stream))
        case .intl00:
            let separator = stream.pick([" ", "-"])
            // The `00` counts among the 8 to 15 digits; at least 10 in all keeps clear of the separator rule.
            let total = stream.int(in: 10...15) - 2
            return DrawnValue(head: "00", text: international(total: total, separator: separator, stream: &stream))
        case .intlDots:
            let total = stream.int(in: 10...15)
            return DrawnValue(head: "+", text: international(total: total, separator: ".", stream: &stream))
        case .nanp, .nanpSpaced, .nanpBare:
            return northAmerican(format, style: style, stream: &stream)
        case .inPrefixed:
            let mobile = indianMobile(stream: &stream)
            let first = String(mobile.prefix(5))
            let second = String(mobile.suffix(5))
            switch style {
            case "plus91":
                return DrawnValue(head: "+", text: "91 \(first) \(second)")
            case "91":
                return DrawnValue(text: "91-\(first)-\(second)")
            default:
                return DrawnValue(text: "0" + mobile)
            }
        case .national0:
            let london = "7946 0" + ValueDrawer.digitString(3, stream: &stream, firstNonZero: false)
            if style == "paren" {
                return DrawnValue(head: "(", text: "020) " + london)
            }
            if stream.int(in: 0...1) == 0 {
                return DrawnValue(text: "020 " + london)
            }
            return DrawnValue(text: "07700 900" + ValueDrawer.digitString(3, stream: &stream, firstNonZero: false))
        case .fr:
            let separator = stream.pick([" ", ".", "-"])
            var text = "0" + String(stream.int(in: 1...9))
            for _ in 0..<4 {
                text += separator + ValueDrawer.digitString(2, stream: &stream, firstNonZero: false)
            }
            return DrawnValue(text: text)
        case .inBare10:
            return DrawnValue(text: indianMobile(stream: &stream))
        case .label:
            return labelled(style: style, stream: &stream)
        case .in55:
            let mobile = indianMobile(stream: &stream)
            let separator = style == "hyphen" ? "-" : " "
            return DrawnValue(text: String(mobile.prefix(5)) + separator + String(mobile.suffix(5)))
        }
    }

    /// A country code and 2 to 4 groups of 2 to 5 digits, `total` digits in all, joined by one separator.
    private static func international(total: Int, separator: String, stream: inout DrawStream) -> String {
        let code = stream.pick(countryCodes)
        let rest = total - code.count
        let feasible = (2...4).filter { 2 * $0 <= rest && rest <= 5 * $0 }
        let sizes = groupSizes(count: stream.pick(feasible), total: rest, minimum: 2, maximum: 5, stream: &stream)
        let groups = sizes.map { ValueDrawer.digitString($0, stream: &stream, firstNonZero: false) }
        return ([code] + groups).joined(separator: separator)
    }

    /// `count` sizes from `minimum` to `maximum` that add up to `total`: each starts at the minimum, and the rest
    /// is handed out one at a time to a group drawn from those not yet full.
    static func groupSizes(count: Int, total: Int, minimum: Int, maximum: Int, stream: inout DrawStream) -> [Int] {
        var sizes = Array(repeating: minimum, count: count)
        for _ in 0..<(total - minimum * count) {
            let open = sizes.indices.filter { sizes[$0] < maximum }
            sizes[stream.pick(open)] += 1
        }
        return sizes
    }

    /// 10 digits, the first from 6 to 9.
    private static func indianMobile(stream: inout DrawStream) -> String {
        String(stream.int(in: 6...9)) + ValueDrawer.digitString(9, stream: &stream, firstNonZero: false)
    }

    /// NANP, NANP-SPACED and NANP-BARE. Odd item numbers use the fictional 555-0100 to 555-0199; even ones a
    /// generated exchange and line (TEMPLATE_FORMAT.md, "Fictional and generated numbers").
    private static func northAmerican(
        _ format: PhoneFormat,
        style: String?,
        stream: inout DrawStream
    ) -> DrawnValue {
        var area = ""
        repeat {
            let first = format == .nanpBare ? stream.int(in: 2...5) : stream.int(in: 2...9)
            area = "\(first)\(stream.int(in: 0...8))\(stream.int(in: 0...9))"
        } while area.hasSuffix("11")
        var exchange = "555"
        var line = "01" + ValueDrawer.digitString(2, stream: &stream, firstNonZero: false)
        if stream.itemNumber % 2 == 0 {
            repeat {
                exchange = "\(stream.int(in: 2...9))" + ValueDrawer.digitString(2, stream: &stream, firstNonZero: false)
            } while exchange.hasSuffix("11") || exchange == "555"
            line = ValueDrawer.digitString(4, stream: &stream, firstNonZero: false)
        }
        switch (format, style) {
        case (.nanpBare, _):
            return DrawnValue(text: area + exchange + line)
        case (.nanp, "dot"):
            return DrawnValue(text: "\(area).\(exchange).\(line)")
        case (.nanp, "paren"):
            return DrawnValue(head: "(", text: "\(area)) \(exchange)-\(line)")
        case (.nanp, "one"):
            return DrawnValue(text: "1-\(area)-\(exchange)-\(line)")
        case (.nanp, _):
            return DrawnValue(text: "\(area)-\(exchange)-\(line)")
        case (_, "paren"):
            return DrawnValue(head: "(", text: "\(area)) \(exchange) \(line)")
        case (_, "one"):
            return DrawnValue(text: "1 \(area) \(exchange) \(line)")
        default:
            return DrawnValue(text: "\(area) \(exchange) \(line)")
        }
    }

    /// PII-PHONE-LABEL-EN's number form, from its first digit.
    private static func labelled(style: String?, stream: inout DrawStream) -> DrawnValue {
        switch style {
        case "cn":
            let second = String(stream.int(in: 3...9))
            return DrawnValue(text: "1" + second + ValueDrawer.digitString(9, stream: &stream, firstNonZero: false))
        case "plus":
            let count = stream.int(in: 10...15)
            let first = String(stream.int(in: 2...9))
            let rest = ValueDrawer.digitString(count - 1, stream: &stream, firstNonZero: false)
            return DrawnValue(head: "+", text: first + rest)
        default:
            let total = stream.int(in: 10...15)
            let separator = stream.pick([" ", "-"])
            let feasible = (1...4).filter { 2 + 2 * $0 <= total && total <= 5 + 8 * $0 }
            let extra = stream.pick(feasible)
            var sizes = groupSizes(count: extra + 1, total: total, minimum: 2, maximum: 8, stream: &stream)
            // The first group holds 2 to 5 digits; any excess moves to a later group with room.
            while sizes[0] > 5, let target = sizes.indices.dropFirst().first(where: { sizes[$0] < 8 }) {
                sizes[0] -= 1
                sizes[target] += 1
            }
            let firstDigit = String(stream.scalar(from: Alphabet.scalars("023456789")))
            var groups = [firstDigit + ValueDrawer.digitString(sizes[0] - 1, stream: &stream, firstNonZero: false)]
            for size in sizes.dropFirst() {
                groups.append(ValueDrawer.digitString(size, stream: &stream, firstNonZero: false))
            }
            return DrawnValue(text: groups.joined(separator: separator))
        }
    }
}
