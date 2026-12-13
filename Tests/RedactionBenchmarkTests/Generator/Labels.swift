// Copyright (c) 2026 Vineet Bhatt
// The label words of Appendix A that item check 4 keeps away from unlabelled cards, phones and Aadhaar numbers,
// matched as each row defines them (PII-CARD-LABELLED, PII-PHONE-LABEL-EN, -DE, -ZH, PII-AADHAAR-LABELLED).

enum Labels {
    /// The unlabelled phone categories of item check 4.
    static let unlabelledPhoneCategories: Set<String> = [
        "PII-PHONE-INTL", "PII-PHONE-NANP", "PII-PHONE-IN-PREFIXED", "PII-PHONE-NATIONAL-0", "PII-PHONE-INTL-00",
        "PII-PHONE-FR", "PII-PHONE-IN-BARE10", "GAP-PHONE-NANP-SPACED", "GAP-PHONE-INTL-DOTS", "GAP-PHONE-NANP-BARE",
        "GAP-PHONE-IN-55"
    ]

    /// PII-CARD-LABELLED: `card`, `cc`, `visa`, `mastercard`, `amex`, `rupay`, `debit` or `credit`, any case, not
    /// next to a letter.
    static func hasCardLabel(_ text: [Unicode.Scalar]) -> Bool {
        let words = ["mastercard", "credit", "debit", "rupay", "card", "visa", "amex", "cc"]
        return words.contains { hasWord(text, $0) }
    }

    /// PII-AADHAAR-LABELLED: `aadhaar`, `aadhar` or `vid`, any case, not next to a letter.
    static func hasAadhaarLabel(_ text: [Unicode.Scalar]) -> Bool {
        ["aadhaar", "aadhar", "vid"].contains { hasWord(text, $0) }
    }

    /// PII-PHONE-LABEL-EN, -DE and -ZH's labels.
    static func hasPhoneLabel(_ text: [Unicode.Scalar]) -> Bool {
        let lowered = text.map(lower)
        for start in lowered.indices where start == 0 || !isLetter(lowered[start - 1]) {
            var ends = baseLabels.compactMap { matchBase($0, in: lowered, at: start) }
            if let mob = mobNumberEnd(in: lowered, at: start) {
                ends.append(mob)
            }
            for end in ends {
                let withSuffix = suffixEnd(in: lowered, at: end).map { labelEnds(in: lowered, at: $0) } ?? false
                if withSuffix || labelEnds(in: lowered, at: end) {
                    return true
                }
            }
        }
        // PII-PHONE-LABEL-ZH is "As PII-PHONE-LABEL-EN": no ASCII letter before the label, and no ASCII letter or
        // digit directly after it; other characters may follow, as in 手机号 and 电话号码.
        for label in [Array("手机".unicodeScalars), Array("电话".unicodeScalars)] where text.count >= label.count {
            for start in 0...(text.count - label.count) where Array(text[start..<start + label.count]) == label {
                let freeBefore = start == 0 || !isLetter(text[start - 1])
                let end = start + label.count
                let freeAfter = end >= text.count || !(isLetter(text[end]) || ItemChecks.isDigit(text[end]))
                if freeBefore && freeAfter {
                    return true
                }
            }
        }
        return false
    }

    /// The English and German labels, longest first so a longer label is tried before its prefix.
    private static let baseLabels: [String] = {
        var labels = [
            "telephone", "cellphone", "cell phone", "cell_phone", "cell-phone", "whatsapp", "contact", "telefon",
            "mobile", "handy", "phone", "tel", "fax", "ph"
        ]
        for separator in ["", " ", "_", "-", "."] {
            for suffix in ["number", "num", "no"] {
                labels.append("cell" + separator + suffix)
            }
        }
        return labels.sorted { $0.unicodeScalars.count > $1.unicodeScalars.count }
    }()

    /// Where a base label ends when it starts at `start`, or nil.
    private static func matchBase(_ base: String, in text: [Unicode.Scalar], at start: Int) -> Int? {
        let word = Array(base.unicodeScalars)
        if start + word.count <= text.count && Array(text[start..<start + word.count]) == word {
            return start + word.count
        }
        return nil
    }

    /// `mob`, then any spaces, `_`, `-` or `.`, then `no`.
    private static func mobNumberEnd(in text: [Unicode.Scalar], at start: Int) -> Int? {
        let mob = Array("mob".unicodeScalars)
        guard start + 3 <= text.count, Array(text[start..<start + 3]) == mob else {
            return nil
        }
        var cursor = start + 3
        while cursor < text.count, [" ", "_", "-", "."].contains(text[cursor]) {
            cursor += 1
        }
        let number = Array("no".unicodeScalars)
        guard cursor + 2 <= text.count, Array(text[cursor..<cursor + 2]) == number else {
            return nil
        }
        return cursor + 2
    }

    /// The optional suffix: a space, `_`, `-` or `.`, then `no`, `num`, `number` or `nr`.
    private static func suffixEnd(in text: [Unicode.Scalar], at end: Int) -> Int? {
        guard end < text.count, [" ", "_", "-", "."].contains(text[end]) else {
            return nil
        }
        for suffix in ["number", "num", "no", "nr"] {
            let word = Array(suffix.unicodeScalars)
            let from = end + 1
            if from + word.count <= text.count && Array(text[from..<from + word.count]) == word {
                return from + word.count
            }
        }
        return nil
    }

    /// A label is not followed by a letter or digit.
    private static func labelEnds(in text: [Unicode.Scalar], at end: Int) -> Bool {
        end >= text.count || !(isLetter(text[end]) || ItemChecks.isDigit(text[end]))
    }

    /// The word, in any case, with no letter directly before or after it.
    private static func hasWord(_ text: [Unicode.Scalar], _ word: String) -> Bool {
        let lowered = text.map(lower)
        let target = Array(word.unicodeScalars)
        guard lowered.count >= target.count else {
            return false
        }
        for start in 0...(lowered.count - target.count) where Array(lowered[start..<start + target.count]) == target {
            let before = start > 0 ? lowered[start - 1] : nil
            let afterIndex = start + target.count
            let after = afterIndex < lowered.count ? lowered[afterIndex] : nil
            let freeBefore = before.map { !isLetter($0) } ?? true
            let freeAfter = after.map { !isLetter($0) } ?? true
            if freeBefore && freeAfter {
                return true
            }
        }
        return false
    }

    private static func lower(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        ("A"..."Z").contains(scalar) ? Unicode.Scalar(scalar.value + 32) ?? scalar : scalar
    }

    private static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        ItemChecks.isLetter(scalar)
    }
}
