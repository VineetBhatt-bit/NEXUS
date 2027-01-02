// Copyright (c) 2026 Vineet Bhatt
import CoreGraphics
import Foundation

/// Removes secrets from recognized screen text before it is shown to the user or sent to a
/// model. Screen text is always untrusted evidence; recognition never calls tools.
///
/// Redaction is best effort:
/// - Known token formats are removed wherever they appear.
/// - A line that assigns a credential (`DB_PASSWORD=…`, `"apiKey": "…"`) is removed whole,
///   because OCR can split or distort a value.
/// - A line that only passes a credential around in code (`self.password = password`) is
///   kept, so coding problems stay intact.
///
/// OCR can still produce text that no rule recognizes, so the user reviews every preview
/// before sharing it.
public enum ScreenPrivacy {
    public static func redact(_ text: String) -> String {
        let result = NSMutableString(string: text)
        // Replace from the end so earlier ranges stay valid.
        for range in sensitiveRanges(in: text).reversed() {
            result.replaceCharacters(in: range, with: "[redacted]")
        }
        return result as String
    }

    /// Map whole-document matches back to OCR lines, including multiline private keys.
    static func sensitiveBounds(in lines: [ScreenLine]) -> [CGRect] {
        let joined = lines.map(\.text).joined(separator: "\n")
        let spans = sensitiveRanges(in: joined)
        var offset = 0
        return lines.compactMap { line in
            let length = (line.text as NSString).length
            let range = NSRange(location: offset, length: length)
            offset += length + 1
            return spans.contains(where: { NSIntersectionRange(range, $0).length > 0 }) ? line.bounds : nil
        }
    }

    /// Sorted, non-overlapping ranges of `text` to hide.
    ///
    /// On most of the long-line shapes measured in benchmarks/results/2027-01-01-redaction-speed.md, redaction takes
    /// time in proportion to the line's length. Its "Still slower" section lists the exceptions: shapes that take time
    /// in proportion to the length but longer, and pairs whose values hold a character that is not ASCII that still
    /// take time growing with the square of the line's length (a quoted value after a weak name; a token holding
    /// `...` or `…` or starting with `your-` or `your_`; a reference or `<…>` after an upper-case name such as
    /// `PASSWORD`). A line is read once for all the matches on it, and a rule that starts inside a run of name
    /// characters stops trying the rest of the run once one start fails. `AssignmentScan` and `ValueTables` build
    /// their lookup tables over the whole text, not the line, the first time a value needs them, each one `Int` per
    /// UTF-16 unit: estimated from the code, at most about 275 bytes per UTF-16 unit when all 34 are built, and
    /// measured (peak memory above a line with no pair) at about 130 to 150 bytes per unit for one value of
    /// 1,000,000 characters.
    static func sensitiveRanges(in text: String) -> [NSRange] {
        let nsText = text as NSString
        let whole = NSRange(location: 0, length: nsText.length)
        let lines = LineTable(nsText)
        var ranges: [NSRange] = []

        for pattern in patterns {
            for match in pattern.expression.matches(in: text, range: whole) {
                let range = match.range(at: pattern.group)
                guard range.location != NSNotFound && range.length > 0 else { continue }
                if let accept = pattern.accept, !accept(nsText.substring(with: range)) {
                    continue
                }
                if pattern.skipOnExampleLines && lines.isExampleLine(containing: range) {
                    continue
                }
                ranges.append(range)
            }
        }
        ranges += keyBlockRanges(in: text, nsText, whole)
        ranges += AssignmentScan(text, nsText, lines).credentialLines()
        ranges += spacedAssignmentRanges(in: text, nsText, whole, lines)

        // `setenv("API_KEY", "value")`, `getenv("DB_PASSWORD", "value")`,
        // `add_argument("--token", default="value")`: hide only the value.
        for match in pairedArguments.matches(in: text, range: whole) {
            let name = nsText.substring(with: match.range(at: 2))
            let valueRange = match.range(at: 4)
            if strength(of: name) != .none && isGeneratedSecret(nsText.substring(with: valueRange)) {
                ranges.append(valueRange)
            }
        }

        ranges += connectionPasswordRanges(in: text, nsText, whole, lines)
        return merged(ranges)
    }

    /// `ENV DB_PASSWORD value`, `WITH PASSWORD 'value'`, `Your API key is value`: only the value is hidden, and only
    /// when it looks generated. The value is checked first, and the word before the name is read only when the name
    /// alone is not strong, from the end of the line's text before the name rather than from the line's start.
    private static func spacedAssignmentRanges(in text: String, _ nsText: NSString, _ whole: NSRange,
                                               _ lines: LineTable) -> [NSRange] {
        var ranges: [NSRange] = []
        for match in spacedAssignment.matches(in: text, range: whole) {
            let valueRange = match.range(at: 3)
            // No value: a run of name characters that `spacedAssignment` skipped whole.
            guard valueRange.location != NSNotFound else {
                continue
            }
            guard isGeneratedSecret(nsText.substring(with: valueRange)) else {
                continue
            }
            let nameRange = match.range(at: 1)
            let name = nsText.substring(with: nameRange)
            if strength(of: name) == .strong {
                ranges.append(valueRange)
                continue
            }
            let line = lines.lineRange(containing: match.range)
            let previousWord = wordBefore(nameRange.location, lineStart: line.location, in: nsText)
            if !previousWord.isEmpty && strength(of: previousWord + " " + name) == .strong {
                ranges.append(valueRange)
            }
        }
        return ranges
    }

    /// The word just before `location` on its line, after any spaces or tabs: `API` in `Your API key is …`.
    /// It is read from a window that ends at `location` and starts where an ASCII character follows another, so
    /// that the window's characters are the line's own; the window doubles until a character that is not a letter
    /// ends the word inside it, or until it reaches the line's start.
    private static func wordBefore(_ location: Int, lineStart: Int, in text: NSString) -> String {
        var windowStart = max(lineStart, location - 32)
        while true {
            let atBreak = windowStart == lineStart
                || (text.character(at: windowStart - 1) < 0x80 && text.character(at: windowStart) < 0x80)
            if atBreak {
                let window = text.substring(with: NSRange(location: windowStart, length: location - windowStart))
                let (word, reachesStart) = trailingWord(of: window)
                if !reachesStart || windowStart == lineStart {
                    return word
                }
            }
            windowStart = max(lineStart, location - 2 * (location - windowStart))
        }
    }

    /// The letters at the end of `before`, after dropping its trailing spaces and tabs, and whether they run back
    /// to its first character.
    private static func trailingWord(of before: String) -> (word: String, reachesStart: Bool) {
        let characters = Array(before)
        var end = characters.count
        while end > 0 && (characters[end - 1] == " " || characters[end - 1] == "\t") {
            end -= 1
        }
        var start = end
        while start > 0 && characters[start - 1].isLetter {
            start -= 1
        }
        return (String(characters[start..<end]), start == 0)
    }

    private static func isGeneratedSecret(_ value: String) -> Bool {
        looksGenerated(value) && !isPlaceholder(value) && !isReference(value)
    }

    // MARK: - Token formats

    private struct Pattern {
        let expression: NSRegularExpression
        /// The capture group to hide. Group 0 hides the whole match.
        let group: Int
        /// A further check on the text to hide. A match that fails it is left alone.
        let accept: ((String) -> Bool)?
        /// Coding-problem examples (`Input:`, `Output:`) often contain phone numbers and
        /// email addresses as test data, as in "Masking Personal Information" problems.
        let skipOnExampleLines: Bool

        init(_ pattern: String, hiding group: Int = 0, accept: ((String) -> Bool)? = nil,
             skipOnExampleLines: Bool = false) {
            expression = try! NSRegularExpression(pattern: pattern)
            self.group = group
            self.accept = accept
            self.skipOnExampleLines = skipOnExampleLines
        }
    }

    /// Formats that are sensitive wherever they appear.
    private static let patterns: [Pattern] = [
        // PEM private key blocks, including blocks cut off at the end of the region. A dash run is
        // tried only from its first dash: tried from every dash, each try rescanned the rest of the
        // run, and 12,000 dashes took about 4 s. The leftmost match always starts at a run's first
        // dash, and so does its END line, so this matches exactly what the unanchored form did.
        // The whitespace after BEGIN and END is taken whole (`\s++`): spaces split between `\s+` and
        // `[A-Z ]*` were tried every way, and `-----BEGIN` before 12,000 spaces took about 1 s. The
        // first split tried gave `\s+` all of it, and every other split reads the same label after it.
        Pattern(#"(?is)(?<!-)-{2,}\s*BEGIN\s++[A-Z ]*PRIVATE\s+KEY\s*-{2,}.*?"#
                + #"(?:(?<!-)-{2,}\s*END\s++[A-Z ]*PRIVATE\s+KEY\s*-{2,}|\z)"#),
        // HTTP bearer credentials, after "Bearer" and spaces or a colon (`Bearer: …`). Only a value that
        // looks generated is hidden, so prose such as "Bearer tokens are…" stays readable (CAP-18). Never
        // crosses a line break.
        Pattern(#"(?i)\bBearer(?:[ \t]*:[ \t]*|[ \t]+)([A-Za-z0-9._~+/|%-]+=*)"#,
                hiding: 1, accept: ScreenPrivacy.isBearerCredential),
        // Bearer values of 16 or more lower-case letters, with any `.xxx` parts after them, or of 4 or more
        // digits. A shorter lower-case value stays, because prose puts words such as "scheme" after "Bearer".
        // The value is hidden whole or not at all: it must not continue with other characters, so a hyphenated
        // word ("telecommunications-grade") stays.
        Pattern(#"(?i)\bBearer(?:[ \t]*:[ \t]*|[ \t]+)((?-i:[a-z]{16,})(?:\.[A-Za-z0-9]+)*|[0-9]{4,})"#
                + #"(?![A-Za-z0-9_~+/|%=-]|\.[A-Za-z0-9])"#,
                hiding: 1, accept: ScreenPrivacy.isPlainBearerCredential),
        // GitHub, OpenAI-style `sk-`, AWS access key IDs and Slack tokens.
        Pattern(#"\b(?:gh[pousr]_[A-Za-z0-9_]{12,}|github_pat_[A-Za-z0-9_]{12,}|sk-[A-Za-z0-9_-]{12,}|(?:AKIA|ASIA)[A-Z0-9]{16}|xox[baprs]-[A-Za-z0-9-]{10,})\b"#),
        // Stripe, Groq, Hugging Face, GitLab, Google, npm and PyPI tokens.
        Pattern(#"\b(?:(?:sk|rk)_(?:live|test)_[A-Za-z0-9]{10,}|gsk_[A-Za-z0-9]{20,}|hf_[A-Za-z0-9]{20,}|glpat-[A-Za-z0-9_-]{16,}|AIza[0-9A-Za-z_-]{30,}|npm_[A-Za-z0-9]{30,}|pypi-[A-Za-z0-9_-]{16,})"#),
        // SendGrid, HashiCorp Vault and Google OAuth access tokens, Google OAuth client secrets.
        Pattern(#"\b(?:SG\.[A-Za-z0-9_-]{16,}\.[A-Za-z0-9_-]{16,}|hv[sb]\.[A-Za-z0-9_-]{20,}|ya29\.[A-Za-z0-9_-]{20,}|GOCSPX-[A-Za-z0-9_-]{20,})"#),
        // Telegram bot tokens.
        Pattern(#"\bbot\d{6,12}:[A-Za-z0-9_-]{30,}"#),
        // Slack and Discord webhook URLs: hide the secret path.
        Pattern(#"hooks\.slack\.com/services/([A-Za-z0-9/]+)"#, hiding: 1),
        Pattern(#"discord(?:app)?\.com/api/webhooks/\d+/([A-Za-z0-9_-]{20,})"#, hiding: 1),
        // Credentials in URL query strings: ?key=VALUE, &password=VALUE, &sig=VALUE.
        Pattern(#"(?i)[?&](?:key|api[_-]?key|access[_-]?token|token|auth|sig|signature|password|passwd|pwd|secret|client[_-]?secret)=([^&\s#'"]{6,})"#, hiding: 1),
        // SQL: IDENTIFIED BY 'VALUE'.
        Pattern(#"(?i)\bidentified\s+by\s+(['"])([^'"\n]+)\1"#, hiding: 2),
        // JSON Web Tokens.
        Pattern(#"\beyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b"#),
        // The password in URL user info: postgres://user:PASSWORD@host. A scheme is tried once per run of scheme
        // characters: tried from each letter after `.`, `-` or `+`, each try rescanned the rest of the run (12,000
        // characters of `a-a-a-…` took about 0.5 s). Every start in a run ends the scheme where the run ends, so when
        // one start fails they all do; the empty alternative then takes the run, and that match has no group 1.
        Pattern(#"(?i)\b[a-z][a-z0-9+.-]*+(?:://[^\s:/@]*:([^\s/@]+)@|)"#, hiding: 1),
        // Basic-auth flags: curl -u user:PASSWORD, --user user:PASSWORD.
        Pattern(#"(?:^|\s)(?:-u|--user)(?:[ \t]+|=)['"]?[^\s:'"]+:([^\s'"]+)"#, hiding: 1),
        // Credential flags: --password VALUE, --api-key=VALUE. Not stdin (`-`) or `$VARIABLE`.
        Pattern(#"(?i)(?:^|\s)--?(?:[a-z0-9]+-)*(?:password|passwd|pass|token|secret|api-?key|access-?key|auth-?token)(?:[ \t]+|=)(?!['"]?[-$])['"]?([^\s'"]+)"#, hiding: 1),

        // Email addresses (CAP-17). OCR may add up to two spaces on either side of the @, but
        // never a line break (decorators). The ending must be a real domain ending
        // (`isEmailAddress`), which rules out `q @ k.T`, `x@self.weight`, `@user.save` and
        // `@click.prevent`. Not matched: ssh targets, `[user@host]`
        // prompts, `scheme://user@host`, `git@…`, and a domain followed by `(`, `_`, another
        // label, or `:` and a path.
        // Each domain label is an atomic group. In a match every label is followed by a `.`, so it is the whole
        // run of letters, digits and `-` before that dot. The atomic group keeps only the longest label that ends
        // in a letter or digit, which is that run whenever a match can use it, so the matches are the same.
        // Without it, ICU went back into the labels when the ending failed, and each label doubled the time:
        // 18 labels (`x@ab.ab.…ab.1`) took about 0.05 s, so 30 would take minutes.
        Pattern(#"(?<![A-Za-z0-9._%+\-])(?<!://)(?<!\[)(?<!(?:ssh|scp|sftp|mosh|rsync) )(?!git@)"#
                + #"[A-Za-z0-9_][A-Za-z0-9._%+\-]*[ \t]{0,2}@[ \t]{0,2}"#
                + #"(?>[A-Za-z0-9](?:[A-Za-z0-9\-]*[A-Za-z0-9])?)(?:\.(?>[A-Za-z0-9](?:[A-Za-z0-9\-]*[A-Za-z0-9])?))*"#
                + #"\.[A-Za-z]{2,}(?![A-Za-z0-9_(]|:[\w.~\-]*/|\.[A-Za-z0-9])"#,
                accept: ScreenPrivacy.isEmailAddress, skipOnExampleLines: true),
        // The password in an `email:password` line. Like the PEM rule, it starts only where the
        // address characters start (12,000 of them took about 1.5 s); the leftmost match always did.
        Pattern(#"(?<![A-Za-z0-9._%+\-])[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}:([^\s/:@]{4,})(?=[\s,;]|$)"#,
                hiding: 1, accept: ScreenPrivacy.looksGenerated),
        // UPI IDs built from a mobile number (9876543210@upi) and WhatsApp links.
        Pattern(#"(?<![\w.\-])(\d{10})@[A-Za-z]{2,}(?![A-Za-z0-9])"#, hiding: 1),
        Pattern(#"(?i)\bwa\.me/(\d{8,15})"#, hiding: 1),

        // Numbers (CAP-2). Only card-, phone- and ID-shaped numbers are hidden; constants,
        // constraints, sample inputs, timestamps, decimals and IDs are left alone. A match
        // may be followed by a full stop, but not by a decimal digit.
        // Payment cards in groups of four (a CVV or expiry may follow).
        Pattern(#"(?<!\w)(?<![\d.\-][.\-])(?<!\d[ \-])(\d{4}( {1,2}|-)\d{4}\2\d{4}\2\d{4})(?!\w|[.\-]\d)"#,
                hiding: 1, accept: ScreenPrivacy.isPaymentCard),
        // American Express (4-6-5) and Diners (4-6-4), and ungrouped card numbers.
        Pattern(#"(?<!\w)(?<![\d.\-][.\-])(\d{4}([ \-])\d{6}\2\d{4,5}|\d{13,19})(?!\w|[.\-]\d)"#,
                hiding: 1, accept: ScreenPrivacy.isPaymentCard),
        // A card number after a card label, even if OCR misread a digit and Luhn fails.
        Pattern(#"(?i)(?<![a-z])(?:card|cc|visa|mastercard|amex|rupay|debit|credit)(?![a-z])[^\n\d]{0,20}(\d{4,5}[ \-]?\d{3,6}[ \-]?\d{4,5}(?:[ \-]?\d{1,4})?)(?![\w\-]|\.\d)"#,
                hiding: 1, accept: ScreenPrivacy.hasCardLength),
        // International phone numbers: +91 98765 43210, +1 (415) 555-0132, +44 7700 900123x12.
        Pattern(#"(?<![\w+])\+\d[\d ()\-]{6,18}\d(?!(?!x\d)\w|\.\d)"#,
                accept: ScreenPrivacy.isInternationalPhone, skipOnExampleLines: true),
        // North American numbers: 1-415-555-0132, (415) 555-0132, 415.555.0132x12.
        Pattern(#"(?<![\w.\-])(?:1[\-. ])?(?:\([2-9]\d{2}\)[ \-.]?|[2-9]\d{2}[\-.])[2-9]\d{2}[\-.]\d{4}(?!(?!x\d)[\w\-]|\.\d)"#,
                accept: ScreenPrivacy.hasConsistentSeparators, skipOnExampleLines: true),
        // Indian mobile numbers with a 0 or 91 prefix: 09876543210, 098765 43210, 91 98765 43210.
        Pattern(#"(?<![\w.\-+])(?:\+?91[ \-]?|0)[6-9]\d{4}[ \-]?\d{5}(?![\w\-]|\.\d)"#, skipOnExampleLines: true),
        // National numbers with a leading 0: 0135-2345678, 011-23456789, 020 7946 0958,
        // (02) 9876 5432, 07700 900123, 030 12345678.
        Pattern(#"(?<![\w.\-+])(?:0\d{2,4}|\(0\d{1,4}\))[ \-]?\d{3,4}[ \-]?\d{3,4}(?![\w\-]|\.\d)"#,
                accept: ScreenPrivacy.isNationalNumber, skipOnExampleLines: true),
        // International numbers dialled with 00 (0044 7700 900123) and French 01 23 45 67 89.
        Pattern(#"(?<![\w.\-+])00[1-9]\d{0,2}(?:[ \-]?\d{2,5}){2,4}(?![\w\-]|\.\d)"#,
                accept: ScreenPrivacy.isInternationalPhone, skipOnExampleLines: true),
        Pattern(#"(?<![\w.\-+])0[1-9](?:[ .\-]\d{2}){4}(?![\w\-]|\.\d)"#, skipOnExampleLines: true),
        // Bare 10-digit Indian mobile numbers, as in contact lists and seed data. Not right
        // after `=`, where a number is a value in code (`13! = 6227020800`); a labelled
        // `phone = 9876543210` is caught by the label rule.
        Pattern(#"(?<![\w.\-+=])(?<!= )[6-9]\d{9}(?![\w\-]|\.\d)"#,
                accept: ScreenPrivacy.lacksLongRepeats, skipOnExampleLines: true),
        // A number after a phone label, including field names: "Mobile: 98765 43210",
        // phoneNumber, phone_no, PHONE_NUMBER, Ph#, Fax:.
        Pattern(#"(?i)(?<![a-z])(?:phone|mobile|tel|telephone|telefon|handy|cell[ _\-]?phone|cell[ _\-.]?(?:no|num|number)|mob[ _\-.]*no|whatsapp|contact|fax|ph|手机|电话|联系电话)(?:[ _\-.]?(?:no|num|number|nr))?(?![a-z0-9])[^\n\d]{0,20}(\+?\(?\d{2,5}\)?(?:[ \-]\d{2,8}){1,4}|\+?\d{10,15})(?![\d:])"#,
                hiding: 1, accept: ScreenPrivacy.isLabeledPhone, skipOnExampleLines: true),
        // Aadhaar numbers: grouped and Verhoeff-valid, or after an Aadhaar or VID label.
        // A grouped number inside a longer row of numbers (`FY 2023 2024 2025 2026`) is data.
        Pattern(#"(?<![\w.\-])(?<!\d[ \-])([2-9]\d{3}([ \-])\d{4}\2\d{4})(?![\w\-]|\.\d|[ \-]\d)"#,
                hiding: 1, accept: ScreenPrivacy.isAadhaar),
        Pattern(#"(?i)(?<![a-z])(?:aadhaa?r|vid)(?![a-z])[^\n\d]{0,20}([2-9]\d{3}[ \-]?\d{4}[ \-]?\d{4}(?:[ \-]?\d{4})?)(?!\d)"#, hiding: 1),
        // IBANs, checked with mod 97.
        Pattern(#"\b([A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7}(?: ?[A-Z0-9]{1,3})?)\b"#, hiding: 1, accept: ScreenPrivacy.isIBAN),
        // Bank account and EPF UAN numbers after a label: "A/c No: 12345678901234",
        // "Bank account 123456789012", "UAN: 100123456789".
        Pattern(#"(?i)\bbank\s+account[^\n\d]{0,10}(\d{9,18})(?!\d)"#, hiding: 1),
        Pattern(#"(?i)(?<![a-z])uan(?![a-z])[^\n\d]{0,10}(\d{12})(?!\d)"#, hiding: 1),
        Pattern(#"(?i)(?<![a-z])(?:a/c|acct|account)[ ._\-]*(?:no\.?|num(?:ber)?|#|:)[^\n\d]{0,10}(\d{9,18})(?!\d)"#, hiding: 1),
    ]

    /// A character that OCR or an editor may show in place of an armour line's `-`: a dash,
    /// a minus sign or `_`.
    private static let armourDash = #"[\-\x{2010}-\x{2015}\x{2212}_\x{FE58}\x{FE63}\x{FF0D}]"#

    /// The UTF-16 code units of `armourDash`.
    private static let armourDashUnits: Set<unichar> = [
        0x2D, 0x2010, 0x2011, 0x2012, 0x2013, 0x2014, 0x2015, 0x2212, 0x5F, 0xFE58, 0xFE63, 0xFF0D,
    ]

    /// The BEGIN line of standard PGP private-key armour, followed by a line break or, on one
    /// line, a `\n` escape. The line must end there, so code that compares a line with it is kept.
    private static let pgpArmourBegin = try! NSRegularExpression(
        pattern: #"(?i)(?<=-{2}[ \t]{0,2})BEGIN[ \t]+PGP[ \t]+(?:PRIVATE|SECRET)[ \t]+KEY[ \t]+BLOCK[ \t]*-{2,}"#
            + #"[ \t]*(?:\r?\n|\\n)"#
    )

    /// The label of a private-key armour line: `RSA PRIVATE KEY`, `PGP PRIVATE KEY BLOCK`.
    private static let keyLabel = #"(?:[A-Z0-9]+[ \t]+){0,3}(?:PRIVATE|SECRET)[ \t]+KEY(?:[ \t]+BLOCK)?"#

    /// A private-key BEGIN line, from `BEGIN` to the end of its line: any dashes or none after
    /// the label, and up to three stray symbols that OCR may add (`|`). Spaces after the label and after
    /// each dash are taken whole (`[ \t]*+`): split with the last `[ \t]*` every way, a label before
    /// 12,000 spaces took about 0.7 s. Only that last `[ \t]*` could take them otherwise, and the match
    /// ends at the line's end either way.
    private static let keyBlockBegin = try! NSRegularExpression(
        pattern: #"(?im)(?<![A-Za-z0-9])BEGIN[ \t]+"# + keyLabel + #"[ \t]*+(?:"# + armourDash + #"[ \t]*+)*"#
            + #"[^A-Za-z0-9\s]{0,3}[ \t]*$"#
    )

    /// The END line that closes a block found by `keyBlockBegin`, with its trailing dashes.
    private static let keyBlockEnd = try! NSRegularExpression(
        pattern: #"(?i)(?<![A-Za-z0-9])END[ \t]+"# + keyLabel + #"(?:[ \t]*"# + armourDash + #")*"#
    )

    /// Complete PGP armour, and private-key blocks whose armour dashes are missing or changed
    /// (`BEGIN RSA PRIVATE KEY`, `—————BEGIN …`, `_____BEGIN …`) or that are cut off at the end
    /// of the region: from the BEGIN line to the next END line, or to the end of the text. A
    /// BEGIN line without key material after it hides nothing and leaves the rest of the text to
    /// be checked; complete PGP armour needs its END line instead. Matches start at BEGIN, so a
    /// long run of dashes is not scanned again from each dash; the dashes before BEGIN are added
    /// afterwards. The END lines are found once, so many BEGIN lines do not rescan the text.
    private static func keyBlockRanges(in text: String, _ nsText: NSString, _ whole: NSRange) -> [NSRange] {
        let ends = keyBlockEnd.matches(in: text, range: whole).map(\.range)
        // The end of the first END line that starts at or after `location`.
        func endOfFirstEnd(from location: Int) -> Int? {
            var low = 0
            var high = ends.count
            while low < high {
                let middle = (low + high) / 2
                if ends[middle].location < location {
                    low = middle + 1
                } else {
                    high = middle
                }
            }
            return low < ends.count ? NSMaxRange(ends[low]) : nil
        }
        let blocks = keyBlockBegin.matches(in: text, range: whole).compactMap { match -> NSRange? in
            let afterBegin = NSMaxRange(match.range)
            // Eight lines of key material fit in far fewer characters.
            let window = NSRange(location: afterBegin, length: min(whole.length - afterBegin, 4096))
            guard hasKeyBody(nsText.substring(with: window)) else {
                return nil
            }
            let end = endOfFirstEnd(from: afterBegin) ?? whole.length
            return NSRange(location: match.range.location, length: end - match.range.location)
        }
        let armours = pgpArmourBegin.matches(in: text, range: whole).compactMap { match -> NSRange? in
            endOfFirstEnd(from: NSMaxRange(match.range)).map {
                NSRange(location: match.range.location, length: $0 - match.range.location)
            }
        }
        return (blocks + armours).map { withLeadingDashes($0, in: nsText) }
    }

    /// `range` widened to the start of the armour dashes just before it on its line. Spaces
    /// before the first dash, such as indentation, are kept.
    private static func withLeadingDashes(_ range: NSRange, in text: NSString) -> NSRange {
        var start = range.location
        var firstDash = start
        while start > 0 {
            let unit = text.character(at: start - 1)
            if armourDashUnits.contains(unit) {
                firstDash = start - 1
            } else if unit != 0x20 && unit != 0x09 {
                break
            }
            start -= 1
        }
        return NSRange(location: firstDash, length: NSMaxRange(range) - firstDash)
    }

    /// One of the eight lines after the BEGIN line is key material. Lines end at any line break: Swift reads
    /// `\r\n` as one character, so splitting at `\n` alone missed every line of a CRLF key block.
    private static func hasKeyBody(_ afterBegin: String) -> Bool {
        let pieces = afterBegin.split(maxSplits: 9, omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        return pieces.dropFirst().prefix(8).contains(where: isKeyMaterial)
    }

    /// A line of key material: only base64 characters and spaces OCR may add. Key lines hold 64 or 70 characters.
    /// - Unbroken: a run of 32 or more that has a digit or both cases. A hexadecimal run is a hash such as a
    ///   commit ID, not key material.
    /// - Broken by OCR into at most four pieces: 40 or more characters in all, with a digit, and with at least a
    ///   quarter of the letters in each case, as random base64 has; words and identifiers (`convertToPkcs8`)
    ///   have far fewer capitals. Every piece of 12 or more has both cases, so a commit ID, a hexadecimal
    ///   fingerprint or an upper-case name is not key material.
    private static func isKeyMaterial(_ line: Substring) -> Bool {
        let isSpace: (Character) -> Bool = { $0 == " " || $0 == "\t" || $0 == "\r" }
        let base64 = line.allSatisfy { character in
            isSpace(character) || (character.isASCII && (character.isLetter || character.isNumber))
                || "+/=".contains(character)
        }
        let pieces = line.split(whereSeparator: isSpace)
        guard base64, let run = pieces.max(by: { $0.count < $1.count }) else {
            return false
        }
        let mixed = run.contains(where: \.isNumber)
            || (run.contains(where: \.isLowercase) && run.contains(where: \.isUppercase))
        if run.count >= 32 && mixed && !run.allSatisfy(\.isHexDigit) {
            return true
        }
        let joined = pieces.joined()
        guard pieces.count <= 4, joined.count >= 40, joined.contains(where: \.isNumber) else {
            return false
        }
        let letters = joined.filter(\.isLetter).count
        let upper = joined.filter(\.isUppercase).count
        let lower = joined.filter(\.isLowercase).count
        let oneCasePiece = pieces.contains { piece in
            piece.count >= 12 && !(piece.contains(where: \.isLowercase) && piece.contains(where: \.isUppercase))
        }
        return upper * 4 >= letters && lower * 4 >= letters && !oneCasePiece
    }

    /// Whether the line text `line` starts a coding-problem example (`Input:`, `Output:`).
    private static func isExampleLine(_ line: String) -> Bool {
        let start = line.trimmingCharacters(in: .whitespaces).lowercased()
        return exampleLinePrefixes.contains { start.hasPrefix($0) }
    }

    /// The lines of one text, each found once. `NSString.getLineStart` reads a whole line, and calling it for every
    /// match on a long line took time growing with the square of the line's length.
    private final class LineTable {
        private let text: NSString
        private var starts: [Int] = []
        private var ends: [Int] = []
        private var contentsEnds: [Int] = []
        private var built = false
        private var exampleLines: [NSRange: Bool] = [:]

        init(_ text: NSString) {
            self.text = text
        }

        /// The line or lines holding `range`, without the last line's terminator, as `NSString.getLineStart` gives
        /// them.
        func lineRange(containing range: NSRange) -> NSRange {
            let line = lineEnds(containing: range)
            return NSRange(location: line.start, length: line.contentsEnd - line.start)
        }

        /// What `NSString.getLineStart(_:end:contentsEnd:for:)` gives for `range`.
        func lineEnds(containing range: NSRange) -> (start: Int, end: Int, contentsEnd: Int) {
            if let index = line(holding: range) {
                return (starts[index], ends[index], contentsEnds[index])
            }
            var start = 0
            var end = 0
            var contentsEnd = 0
            text.getLineStart(&start, end: &end, contentsEnd: &contentsEnd, for: range)
            return (start, end, contentsEnd)
        }

        /// Whether the line holding `range` starts a coding-problem example; each line is read once.
        func isExampleLine(containing range: NSRange) -> Bool {
            let line = lineRange(containing: range)
            if let known = exampleLines[line] {
                return known
            }
            let result = ScreenPrivacy.isExampleLine(text.substring(with: line))
            exampleLines[line] = result
            return result
        }

        /// The index of the one line that holds all of `range`. Nil when the table cannot say, because the range
        /// crosses a line break or starts at the end of the text; NSString is asked then.
        private func line(holding range: NSRange) -> Int? {
            buildIfNeeded()
            guard range.location < text.length, !starts.isEmpty else {
                return nil
            }
            var low = 0
            var high = starts.count
            while high - low > 1 {
                let middle = (low + high) / 2
                if starts[middle] <= range.location {
                    low = middle
                } else {
                    high = middle
                }
            }
            guard starts[low] <= range.location, range.location < ends[low], NSMaxRange(range) <= ends[low] else {
                return nil
            }
            return low
        }

        /// Finds every line in order, each from the end of the one before. If NSString ever gave a line that did not
        /// start there, the table stays empty and every question goes to NSString.
        private func buildIfNeeded() {
            guard !built else {
                return
            }
            built = true
            var position = 0
            while position < text.length {
                var start = 0
                var end = 0
                var contentsEnd = 0
                text.getLineStart(&start, end: &end, contentsEnd: &contentsEnd,
                                  for: NSRange(location: position, length: 0))
                guard start == position, end > position else {
                    starts = []
                    ends = []
                    contentsEnds = []
                    return
                }
                starts.append(start)
                ends.append(end)
                contentsEnds.append(contentsEnd)
                position = end
            }
        }
    }

    /// Domain endings accepted besides two-letter country codes.
    private static let genericTopLevelDomains: Set<String> = [
        "com", "org", "net", "edu", "gov", "mil", "int", "info", "biz", "name", "pro", "mobi", "asia", "tel",
        "jobs", "travel", "museum", "aero", "coop", "app", "dev", "page", "cloud", "online", "site", "tech",
        "store", "shop", "email", "live", "blog", "club", "top", "xyz", "icu", "vip", "work", "link", "website",
        "space", "fun", "art", "design", "digital", "news", "media", "agency", "solutions", "systems", "network",
        "services", "company", "group", "academy", "school", "university", "college", "team", "today", "world",
        "global", "studio", "education", "consulting", "software", "codes", "health", "bank", "finance", "law",
    ]

    /// The text ends in a real domain ending, written in one case: `example.com`, `mail.co.uk`.
    private static func isEmailAddress(_ text: String) -> Bool {
        guard let ending = text.split(separator: ".").last.map(String.init) else { return false }
        let oneCase = ending == ending.lowercased() || ending == ending.uppercased()
        guard oneCase else { return false }
        return ending.count == 2 || genericTopLevelDomains.contains(ending.lowercased())
    }

    /// 13–19 digits with a real card network's prefix and length that pass the Luhn checksum.
    private static func isPaymentCard(_ text: String) -> Bool {
        let digits = text.compactMap(\.wholeNumberValue)
        guard Set(digits).count > 1, matchesCardNetwork(digits) else { return false }
        var sum = 0
        for (index, digit) in digits.reversed().enumerated() {
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }
        return sum % 10 == 0
    }

    /// Issuer prefixes and lengths of the major card networks. Checking them keeps compact
    /// timestamps (20240821115714) and rows of years from looking like cards.
    private static func matchesCardNetwork(_ digits: [Int]) -> Bool {
        func prefix(_ count: Int) -> Int {
            digits.prefix(count).reduce(0) { $0 * 10 + $1 }
        }
        let length = digits.count
        let two = prefix(2)
        let three = prefix(3)
        let four = prefix(4)
        if prefix(1) == 4 {
            return [13, 16, 19].contains(length)                        // Visa
        }
        if (51...55).contains(two) || (2221...2720).contains(four) {
            return length == 16                                         // Mastercard
        }
        if two == 34 || two == 37 {
            return length == 15                                         // American Express
        }
        let longCard = (16...19).contains(length)
        if (2200...2204).contains(four) || (3528...3589).contains(four) {
            return longCard                                             // Mir, JCB
        }
        if (300...305).contains(three) || [36, 38, 39].contains(two) {
            return (14...19).contains(length)                           // Diners Club
        }
        if four == 6011 || (644...649).contains(three) || [60, 62, 65, 81, 82].contains(two) || three == 508 {
            return longCard                                             // Discover, UnionPay, RuPay
        }
        if two == 50 || (56...58).contains(two) {
            return (13...19).contains(length)                           // Maestro
        }
        return false
    }

    /// International numbers have 8 to 15 digits (ITU E.164). Signed quantities such as
    /// "+134217728 bytes" or "+1234 -5678" are not phone numbers.
    private static func isInternationalPhone(_ text: String) -> Bool {
        let digitCount = text.filter(\.isNumber).count
        guard (8...15).contains(digitCount), !text.contains(" -"), lacksLongRepeats(text) else { return false }
        let separated = text.dropFirst().contains { " ()-".contains($0) }
        return separated || digitCount >= 10
    }

    /// 13–19 digits after a card label.
    private static func hasCardLength(_ text: String) -> Bool {
        (13...19).contains(text.filter(\.isNumber).count)
    }

    /// A national number with a trunk prefix: 10 to 12 digits, with a separator or parentheses.
    private static func isNationalNumber(_ text: String) -> Bool {
        let digitCount = text.filter(\.isNumber).count
        let separated = text.contains { " -()".contains($0) }
        return (10...12).contains(digitCount) && separated && lacksLongRepeats(text)
    }

    /// 415-555-0132 or 415.555.0132, but not 415-555.0132.
    private static func hasConsistentSeparators(_ text: String) -> Bool {
        Set(text.filter { $0 == "-" || $0 == "." }).count <= 1
    }

    /// Phone numbers rarely repeat one digit five times; constants such as 6000000000 do.
    private static func lacksLongRepeats(_ text: String) -> Bool {
        var run = 0
        var previous: Character?
        for character in text where character.isNumber {
            run = character == previous ? run + 1 : 1
            previous = character
            if run >= 5 {
                return false
            }
        }
        return true
    }

    /// A 10–13 digit number after a phone label that is not a date, an epoch time or an ID.
    private static func isLabeledPhone(_ text: String) -> Bool {
        let digits = text.filter(\.isNumber)
        guard (10...15).contains(digits.count), lacksLongRepeats(text) else { return false }
        // Epoch seconds and IDs starting with 1 are far more common after these words than
        // phone numbers. Exceptions: a country code, and 11-digit Chinese mobile numbers.
        let chineseMobile = digits.count == 11 && digits.hasPrefix("1") && "3456789".contains(digits.dropFirst().first ?? "0")
        if digits.first == "1" && !text.hasPrefix("+") && !chineseMobile {
            return false
        }
        return !startsWithDate(digits)
    }

    /// The first eight digits read as YYYYMMDD or DDMMYYYY.
    private static func startsWithDate(_ digits: String) -> Bool {
        let values = digits.prefix(8).compactMap(\.wholeNumberValue)
        guard values.count == 8 else { return false }
        func number(_ range: Range<Int>) -> Int {
            values[range].reduce(0) { $0 * 10 + $1 }
        }
        let years = 1900...2099
        if years.contains(number(0..<4)) && (1...12).contains(number(4..<6)) && (1...31).contains(number(6..<8)) {
            return true
        }
        return (1...31).contains(number(0..<2)) && (1...12).contains(number(2..<4)) && years.contains(number(4..<8))
    }

    /// A grouped Aadhaar number: Verhoeff-valid, and not three years in a row.
    private static func isAadhaar(_ text: String) -> Bool {
        let groups = text.split(whereSeparator: { $0 == " " || $0 == "-" }).compactMap { Int($0) }
        if groups.count == 3 && groups.allSatisfy({ (1900...2099).contains($0) }) {
            return false
        }
        return passesVerhoeff(text)
    }

    /// The Verhoeff checksum used by Aadhaar numbers.
    private static func passesVerhoeff(_ text: String) -> Bool {
        let multiplication: [[Int]] = [
            [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 2, 3, 4, 0, 6, 7, 8, 9, 5], [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
            [3, 4, 0, 1, 2, 8, 9, 5, 6, 7], [4, 0, 1, 2, 3, 9, 5, 6, 7, 8], [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
            [6, 5, 9, 8, 7, 1, 0, 4, 3, 2], [7, 6, 5, 9, 8, 2, 1, 0, 4, 3], [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
            [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
        ]
        let permutation: [[Int]] = [
            [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 5, 7, 6, 2, 8, 3, 0, 9, 4], [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
            [8, 9, 1, 6, 0, 4, 3, 5, 2, 7], [9, 4, 5, 3, 1, 2, 6, 8, 7, 0], [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
            [2, 7, 9, 3, 8, 0, 6, 4, 1, 5], [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
        ]
        var check = 0
        for (index, digit) in text.compactMap(\.wholeNumberValue).reversed().enumerated() {
            check = multiplication[check][permutation[index % 8][digit]]
        }
        return check == 0
    }

    /// The IBAN mod-97 check (ISO 13616).
    private static func isIBAN(_ text: String) -> Bool {
        let compact = text.filter { !$0.isWhitespace }
        guard (15...34).contains(compact.count) else { return false }
        let rearranged = compact.dropFirst(4) + compact.prefix(4)
        var remainder = 0
        for character in rearranged {
            guard let value = character.wholeNumberValue ?? character.asciiValue.map({ Int($0) - 55 }) else {
                return false
            }
            for digit in String(value) {
                remainder = (remainder * 10 + (digit.wholeNumberValue ?? 0)) % 97
            }
        }
        return remainder == 1
    }

    /// A Bearer value that looks generated: 16+ characters with digits or mixed case, or a
    /// 12+ character hex string. CamelCase type names (`AuthenticationScheme`) are not.
    private static func isBearerCredential(_ text: String) -> Bool {
        if isPlaceholder(text) {
            return false
        }
        let isHex = text.count >= 12
            && text.allSatisfy(\.isHexDigit)
            && text.contains(where: \.isNumber)
            && text.contains(where: \.isLetter)
        if isHex {
            return true
        }
        guard text.count >= 16, looksGenerated(text) else { return false }
        return !isCamelCaseName(text)
    }

    /// A lower-case or all-digit Bearer value that is not a placeholder such as `xxxx…`.
    private static func isPlainBearerCredential(_ text: String) -> Bool {
        !isPlaceholder(text)
    }

    /// `AuthenticationScheme`, `OAuth2AccessToken`: words that each start with a capital.
    ///
    /// The text is runs of capitals, of lower-case letters and of digits. It is a name when every lower-case
    /// run has two or more letters and follows capitals, and every capital run not followed by lower case has
    /// two or more. The pattern takes each run whole. The pattern it replaces,
    /// `^(?:[A-Z]+[a-z]{2,}|[A-Z]{2,}|\d+)+$`, says the same, but it tried every way of splitting a capital or digit
    /// run into words, so time grew exponentially with the run. After `Bearer `, 26 capitals and one lower-case
    /// letter took about 1 s, each two more capitals about three times as long; `Abcdefgh`, 18 digits and one
    /// lower-case letter took about 6 s, each two more digits about seven times as long.
    private static func isCamelCaseName(_ text: String) -> Bool {
        guard !text.contains(where: { "._~+/=|%-".contains($0) }) else { return false }
        let digitRuns = text.split(whereSeparator: { !$0.isNumber }).count
        guard digitRuns < 2 else { return false }
        return text.range(of: #"^(?:[A-Z]++[a-z]{2,}+|[A-Z]{2,}+(?![a-z])|\d++)+$"#,
                          options: .regularExpression) != nil
    }

    // MARK: - Credential assignments

    /// Candidate `name = value`, `name: value`, `name := value` and `name => value` pairs.
    /// Group 1 is the name, optionally preceded by one word ("API key"). Group 2 is the
    /// separator. The value, the rest of the line after spaces, is found by `AssignmentScan`, so that every pair on
    /// a line is seen. A quote or `]` may follow the name: `"apiKey":`, `['KEY'] =`.
    ///
    /// The second alternative, without groups, keeps a long run of name characters joined by `.` or `-` from being
    /// tried from each of its names. Every start in a run ends the name where the run ends, so once one start fails
    /// as a plain name, so do the rest. Only the letters at the run's end can still start a match, as the first
    /// word of a two-word name (`api key` in `1.api key=`), so the alternative takes the run up to them; a name
    /// cannot start right after a letter.
    private static let assignment = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z0-9_])(?:((?:[A-Za-z]+ )?[A-Za-z_][A-Za-z0-9_.-]*+)(?:\\?["'`])?\]?[ \t]*"#
            + #"(?<![=!<>])(:=|=>|[:=](?!=))|[A-Za-z_](?:[A-Za-z0-9_.-]*[0-9_.-])?)"#
    )

    /// A word followed by a value with only spaces between them, optionally joined by
    /// "by", "is" or "are". Group 1 is the word; group 3 the value, inside a lookahead.
    /// As in `assignment`, when the value does not follow a run of name characters, the empty alternative takes the
    /// run (a match without group 3), so that the run is not tried again from each of its names.
    private static let spacedAssignment = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z0-9_])([A-Za-z_][A-Za-z0-9_.-]*+)"#
            + #"(?:(?=[ \t]+(?:(?:[Bb][Yy]|[Ii][Ss]|[Aa][Rr][Ee])[ \t]+)?(['"]?)([^\s'"]+)\2)|)"#
    )

    /// A quoted name followed by a quoted value in an argument list. Group 2 is the name;
    /// group 4 the value. An optional keyword (`default=`) may precede the value.
    private static let pairedArguments = try! NSRegularExpression(
        pattern: #"(["'])(-{0,2}[A-Za-z_][A-Za-z0-9_.-]*)\1[ \t]*,[ \t]*(?:[A-Za-z_]+[ \t]*=[ \t]*)?(["'])([^"'\n]+)\3"#
    )

    /// `Password=` or `Pwd=` in any case, with optional spaces around `=`, then a value. Group 1 holds the spaces
    /// before `=` and group 2 those after it. Group 3 is the value: an ODBC `{…}` value, or a token up to `;` or
    /// whitespace whose first character is not a quote, `{`, `=` or `>`. Quotes and brackets inside the token are
    /// kept in it, so that a value is never cut in the middle (`cfg["pw"]`); `trimmedValue` removes the code
    /// around a string that ends there.
    ///
    /// A `{…}` value is matched only as far as its `{`; `connectionPasswordPairs` finds the `}`. Its pairs are the
    /// matches of the same pattern with `\{[^}\n]*\}` in place of the `\{`.
    private static let connectionPassword = try! NSRegularExpression(
        pattern: #"(?i)(?<![A-Za-z0-9_.$-])(?:password|pwd)([ \t]*)=([ \t]*)(\{|[^;\s"'`{=>][^;\s]*)"#
    )

    /// A `Password=` pair: the whole pair, whether there are spaces around its `=`, and the value.
    private struct PasswordPair {
        let range: NSRange
        let spaced: Bool
        let value: NSRange
    }

    /// The `Password=` pairs, in order, in time in proportion to the text's length. A pattern that matched `{…}`
    /// values itself read the line again for every `{` that no `}` closed there: 48,000 characters of
    /// `pwd={pwd={…` took about 2.6 s.
    ///
    /// A match whose value is not `{` is a pair as it is: the value alternatives are tried in the same order, and
    /// `\{[^}\n]*\}` fails on any other first character. A `{` is the start of a value when a `}` follows it before
    /// the next line feed; the value then runs to that `}`. When none does, no other match starts there either
    /// (fewer spaces leave a space or tab where the value or `=` must start), so the search goes on from the next
    /// position, as `matches(in:range:)` would. A stretch found once to hold no `}` before its line feed is not read
    /// again: no `{` in it can be closed.
    private static func connectionPasswordPairs(in text: String, _ nsText: NSString) -> [PasswordPair] {
        let length = nsText.length
        var pairs: [PasswordPair] = []
        var position = 0
        // A line feed (or the text's end) reached from a `{` without a `}`: no later `{` before it can be closed.
        var unclosedUntil = -1
        while position < length,
              let match = connectionPassword.firstMatch(
                in: text, options: .withTransparentBounds,
                range: NSRange(location: position, length: length - position)
              ) {
            var value = match.range(at: 3)
            if nsText.character(at: value.location) == 0x7B {
                var close: Int?
                if value.location > unclosedUntil {
                    var index = value.location + 1
                    var unit: unichar = 0
                    while index < length {
                        unit = nsText.character(at: index)
                        if unit == 0x7D || unit == 0x0A {
                            break
                        }
                        index += 1
                    }
                    if index < length && unit == 0x7D {
                        close = index
                    } else {
                        unclosedUntil = index
                    }
                }
                guard let close else {
                    position = match.range.location + 1
                    continue
                }
                value = NSRange(location: value.location, length: close + 1 - value.location)
            }
            let range = NSRange(location: match.range.location, length: NSMaxRange(value) - match.range.location)
            let spaced = match.range(at: 1).length > 0 || match.range(at: 2).length > 0
            pairs.append(PasswordPair(range: range, spaced: spaced, value: value))
            position = NSMaxRange(range)
        }
        return pairs
    }

    /// The connection-string keywords other than the password.
    private static let connectionKeywords = #"(?:server|data source|host|database|initial catalog|user ?id|uid|"#
        + #"user ?name|user|driver|dsn|provider|port|dbname)"#

    /// Another connection-string keyword followed by `=`, with optional spaces before it, which group 1 holds.
    /// `==` is a comparison, not a pair.
    private static let connectionKeyword = try! NSRegularExpression(
        pattern: #"(?i)(?<![A-Za-z0-9_.$-])"# + connectionKeywords + #"([ \t]*)=(?!=)"#
    )

    /// A connection-string keyword pair on a neighbouring line: it starts its line (after spaces or a quote) or
    /// follows a `;`, and a `;` ends it.
    private static let neighbourConnectionKeyword = try! NSRegularExpression(
        pattern: #"(?im)(?:^|;)[ \t"'`]*"# + connectionKeywords + #"([ \t]*)=(?!=)[^;\n]*;"#
    )

    /// How many lines above and below a password pair may hold the rest of its connection string.
    private static let connectionNeighbourLines = 3

    /// Connection-string password values (`Server=db;User Id=app;Password=value;`): only the value is hidden,
    /// whatever its shape. The pair must be joined to the rest by `;` and hold a value rather than a reference,
    /// and other connection-string keys must name the string:
    /// - `Password=value`: one other keyword pair written without spaces on the same line, or two of any kind;
    /// - `Password = value`: two other keyword pairs, and the pair must start its line or follow a `;` or quote;
    /// - a string split over lines, written without spaces around `=`: one unspaced keyword pair on the
    ///   password's line or on up to three lines on either side (not past a blank line), where a neighbour's pair
    ///   must start its line or follow a `;`, and end with a `;`. The password pair must start its line or follow
    ///   a `;`. Code such as `host = h;` over three lines then `password = pw;` is not a connection string.
    private static func connectionPasswordRanges(in text: String, _ nsText: NSString, _ whole: NSRange,
                                                 _ lines: LineTable) -> [NSRange] {
        // Each line's own keyword pairs, and those of its neighbours, are counted once.
        var lineCounts: [Int: KeywordCount] = [:]
        var neighbourCounts: [Int: KeywordCount] = [:]
        var aroundCounts: [Int: KeywordCount] = [:]
        func count(_ expression: NSRegularExpression, in line: NSRange) -> KeywordCount {
            var result = KeywordCount()
            for match in expression.matches(in: text, range: line) {
                result.add(spaced: match.range(at: 1).length > 0)
            }
            return result
        }
        func around(_ line: NSRange) -> KeywordCount {
            if let known = aroundCounts[line.location] {
                return known
            }
            var result = KeywordCount()
            for neighbour in neighbourLines(of: line, in: nsText, lines) {
                let counted = neighbourCounts[neighbour.location] ?? count(neighbourConnectionKeyword, in: neighbour)
                neighbourCounts[neighbour.location] = counted
                result.add(counted)
            }
            aroundCounts[line.location] = result
            return result
        }
        var ranges: [NSRange] = []
        for match in connectionPasswordPairs(in: text, nsText) {
            let line = lines.lineRange(containing: match.range)
            let raw = match.value
            let value = trimmedValue(raw, in: nsText)
            guard value.length > 0, isConnectionStringValue(nsText.substring(with: value)) else {
                continue
            }
            let spaced = match.spaced
            let before = previousCharacter(before: match.range.location, from: line.location, in: nsText)
            let after = nextCharacter(after: NSMaxRange(raw), upTo: NSMaxRange(line), in: nsText)
            let startsPair = before == nil || before == ";" || before.map { "\"'`".contains($0) } == true
            let joined = before == ";" || after == ";"
            if spaced && !startsPair {
                continue
            }
            var evidence = lineCounts[line.location] ?? count(connectionKeyword, in: line)
            lineCounts[line.location] = evidence
            if joined && evidence.names(passwordSpaced: spaced) {
                ranges.append(value)
                continue
            }
            // A string split over lines: the pair starts its line or follows a `;`, and is joined by a `;` on
            // its line or, as the last pair, by the `;` that ends the line above.
            guard !spaced, before == nil || before == ";" else {
                continue
            }
            guard joined || lastCharacter(ofLineBefore: line, in: nsText, lines) == ";" else {
                continue
            }
            evidence.add(around(line))
            if evidence.unspaced >= 1 {
                ranges.append(value)
            }
        }
        return ranges
    }

    /// Keyword pairs counted as evidence of a connection string.
    private struct KeywordCount {
        var unspaced = 0
        var spaced = 0

        mutating func add(spaced isSpaced: Bool) {
            if isSpaced {
                spaced += 1
            } else {
                unspaced += 1
            }
        }

        mutating func add(_ other: KeywordCount) {
            unspaced += other.unspaced
            spaced += other.spaced
        }

        /// Enough pairs to call the text a connection string. An unspaced password pair needs one unspaced
        /// keyword pair; otherwise two pairs of any kind are needed, because code writes `host = h;` too.
        func names(passwordSpaced: Bool) -> Bool {
            (!passwordSpaced && unspaced >= 1) || unspaced + spaced >= 2
        }
    }

    private static let closingPartners: [Character: Character] = [")": "(", "]": "[", "}": "{"]

    /// `raw` without the code that closes a string ending at the value: a quote, `)`, `]` or `}` that has no
    /// partner inside the value, and a `,` after one of them. `Password=abc";` hides `abc`.
    private static func trimmedValue(_ raw: NSRange, in text: NSString) -> NSRange {
        var characters = Array(text.substring(with: raw))
        var counts: [Character: Int] = [:]
        for character in characters where "\"'`()[]{}".contains(character) {
            counts[character, default: 0] += 1
        }
        while let last = characters.last {
            let previous = characters.count >= 2 ? characters[characters.count - 2] : nil
            let unpartnered: Bool
            if last == "," {
                unpartnered = previous.map { "\"'`)]}".contains($0) } ?? false
            } else if "\"'`".contains(last) {
                unpartnered = counts[last, default: 0] % 2 == 1
            } else if let opener = closingPartners[last] {
                unpartnered = counts[opener, default: 0] < counts[last, default: 0]
            } else {
                unpartnered = false
            }
            guard unpartnered else {
                break
            }
            counts[last, default: 0] -= 1
            characters.removeLast()
        }
        return NSRange(location: raw.location, length: (String(characters) as NSString).length)
    }

    /// A password value rather than a reference, placeholder, path or code. Code such as
    /// `connect(user=user, password=password)` joins pairs with commas instead, so the caller also requires a `;`.
    private static func isConnectionStringValue(_ candidate: String) -> Bool {
        if isPlaceholder(candidate) || isReference(candidate) || candidate.hasPrefix("<") {
            return false
        }
        // `Password=myPassword;` is the documentation's stand-in.
        if ["mypassword", "yourpassword"].contains(candidate.lowercased()) {
            return false
        }
        // `config.password`, `settings.DbPassword`: a reference to where the password is kept.
        if isDottedReference(candidate) {
            return false
        }
        // Code: a call or a subscript, such as `getPassword()`, `os.environ["X"]` or `cfg["pw"]`.
        if candidate.range(of: #"^[A-Za-z_$][A-Za-z0-9_$.]*[(\[]"#, options: .regularExpression) != nil {
            return false
        }
        return !["/", "~/", "./", "../"].contains(where: { candidate.hasPrefix($0) })
    }

    /// The last character before `location` on its line, skipping spaces and tabs; nil at the line's start.
    private static func previousCharacter(before location: Int, from lineStart: Int, in text: NSString) -> Character? {
        var index = location - 1
        while index >= lineStart && [0x20, 0x09].contains(text.character(at: index)) {
            index -= 1
        }
        return index >= lineStart ? Character(UnicodeScalar(text.character(at: index)) ?? " ") : nil
    }

    /// The first character at or after `location` before `end`, skipping spaces and tabs; nil at the end.
    private static func nextCharacter(after location: Int, upTo end: Int, in text: NSString) -> Character? {
        var index = location
        while index < end && [0x20, 0x09].contains(text.character(at: index)) {
            index += 1
        }
        return index < end ? Character(UnicodeScalar(text.character(at: index)) ?? " ") : nil
    }

    /// The last character of the line above `line` that is not a space or tab; nil for the first line.
    private static func lastCharacter(ofLineBefore line: NSRange, in text: NSString, _ lines: LineTable) -> Character? {
        guard line.location > 0 else {
            return nil
        }
        let previous = lines.lineRange(containing: NSRange(location: line.location - 1, length: 0))
        return previousCharacter(before: NSMaxRange(previous), from: previous.location, in: text)
    }

    /// Up to `connectionNeighbourLines` lines above and below `line`, stopping at a blank line or the text's edge.
    private static func neighbourLines(of line: NSRange, in text: NSString, _ lines: LineTable) -> [NSRange] {
        var result: [NSRange] = []
        var above = line
        for _ in 0..<connectionNeighbourLines {
            guard above.location > 0 else {
                break
            }
            above = lines.lineRange(containing: NSRange(location: above.location - 1, length: 0))
            if text.substring(with: above).trimmingCharacters(in: .whitespaces).isEmpty {
                break
            }
            result.append(above)
        }
        var below = line
        for _ in 0..<connectionNeighbourLines {
            let (_, end, contentsEnd) = lines.lineEnds(containing: below)
            guard end < text.length, end > contentsEnd else {
                break
            }
            below = lines.lineRange(containing: NSRange(location: end, length: 0))
            if text.substring(with: below).trimmingCharacters(in: .whitespaces).isEmpty {
                break
            }
            result.append(below)
        }
        return result
    }

    /// Coding-problem examples quote their inputs; those are test data, not secrets.
    private static let exampleLinePrefixes = ["input:", "output:", "example", "explanation:"]

    /// Whether a credential name labels a secret in a pair whose value has this kind.
    private static func isCredential(_ strength: NameStrength, kind: ValueKind, configuration: Bool,
                                     name: String) -> Bool {
        switch strength {
        case .strong:
            return kind == .literal || kind == .word || kind == .shortWord
        case .weak:
            if kind == .literal {
                return true
            }
            // Configuration such as JWT_SECRET=mysupersecret: a long plain value is data.
            return kind == .word && configuration && words(in: name).count >= 2
        case .none:
            return false
        }
    }

    /// Upper-case names such as `DB_PASSWORD` are configuration, not program variables.
    private static func isConfiguration(_ name: String) -> Bool {
        let identifier = name.split(separator: " ").last.map(String.init) ?? name
        return identifier.contains(where: \.isLetter)
            && identifier.allSatisfy { $0.isUppercase || $0.isNumber || $0 == "_" }
    }

    /// Finds the lines that assign a credential (`DB_PASSWORD=…`, `"apiKey": "…"`); they are hidden whole.
    ///
    /// A pair's value is the rest of its line. Copying and reading all of it for every pair took time growing with
    /// the square of the line's length: 12,000 characters of `pwd=pwd=…` took about 11 s. So:
    /// - a line already hidden is not checked again;
    /// - the text before a pair is read once for its whole line;
    /// - a weak name's value is first checked, without copying it, for the characters that a credential needs;
    /// - only the part of a value that `classify` reads is copied (`classifiedPart`), and none of a token that is
    ///   code however long it is.
    ///
    /// A pair is a credential exactly when it was one before: the checks are the same, in an order that reads less.
    private final class AssignmentScan {
        private let text: String
        private let nsText: NSString
        private let lines: LineTable
        private lazy var units = Array(text.utf16)
        /// For each UTF-16 unit, `numberBit`, `upperBit` and `lowerBit` for the character it belongs to.
        private lazy var characterBits = Self.characterBits(of: text)
        /// For each position, the first position at or after it (or the text's end) with a space or tab, with a
        /// character that ends an unquoted token (`tokenStops`), with a bracket, with a character that is not an
        /// ASCII letter, and with one that is not ASCII. Each is built when first needed.
        private lazy var spaceOrTabPositions = Self.nextPositions(in: units) { $0 == 0x20 || $0 == 0x09 }
        private lazy var tokenStopPositions = Self.nextPositions(in: units) {
            $0 == 0x20 || $0 == 0x09 || Self.tokenStops.contains($0)
        }
        private lazy var bracketPositions = Self.nextPositions(in: units) { Self.brackets.contains($0) }
        private lazy var nonLetterPositions = Self.nextPositions(in: units) { !Self.isLetter($0) }
        private lazy var nonASCIIPositions = Self.nextPositions(in: units) { $0 >= 0x80 }
        /// `classify`'s checks on whole values, for values it would read far.
        private lazy var valueTables = ValueTables(units)
        private var newline = Cursor()
        private var number = Cursor()
        private var upper = Cursor()
        private var lower = Cursor()
        /// For the last value end asked about, where the whitespace before it starts.
        private var trailingSpace: (end: Int, start: Int)?
        private var current: LineFacts?

        init(_ text: String, _ nsText: NSString, _ lines: LineTable) {
            self.text = text
            self.nsText = nsText
            self.lines = lines
        }

        func credentialLines() -> [NSRange] {
            var ranges: [NSRange] = []
            var hiddenLine: Int?
            let whole = NSRange(location: 0, length: nsText.length)
            for match in ScreenPrivacy.assignment.matches(in: text, range: whole) {
                let nameRange = match.range(at: 1)
                // No name: a run of name characters that `assignment` skipped whole.
                guard nameRange.location != NSNotFound else {
                    continue
                }
                let line = lines.lineRange(containing: match.range)
                // Matches come in order, so a hidden line's other pairs follow it at once.
                guard line.location != hiddenLine else {
                    continue
                }
                if isCredential(name: nameRange, separator: match.range(at: 2), line: line) {
                    ranges.append(line)
                    hiddenLine = line.location
                }
            }
            return ranges
        }

        private func isCredential(name nameRange: NSRange, separator separatorRange: NSRange, line: NSRange) -> Bool {
            let name = nsText.substring(with: nameRange)
            let strength = ScreenPrivacy.strength(of: name)
            guard strength != .none else {
                return false
            }
            let facts = lineFacts(for: line)
            if startsExample(facts, before: nameRange.location) {
                return false
            }
            let configuration = ScreenPrivacy.isConfiguration(name)
            var start = NSMaxRange(separatorRange)
            while start < units.count && (units[start] == 0x20 || units[start] == 0x09) {
                start += 1
            }
            let end = newline.first(from: start, in: units) { $0 == 0x0A }
            if strength == .weak && !mayHoldWeakCredential(start, end, configuration: configuration, name: name) {
                return false
            }
            let separator = nsText.substring(with: separatorRange)
            let quote = facts.quotes.openQuote(before: separatorRange.location - line.location)
            let dataLine = nameRange.location <= facts.firstNonData
            let kind: ValueKind
            switch classifiedPart(from: start, to: end, separator: separator, quote: quote,
                                  configuration: configuration, dataLine: dataLine, weak: strength == .weak) {
            case .notCredential:
                return false
            case .code:
                kind = .code
            case .known(let known, _):
                kind = known
            case .upTo(let readEnd):
                kind = ScreenPrivacy.classify(
                    value: nsText.substring(with: NSRange(location: start, length: readEnd - start)),
                    separator: separator,
                    insideString: quote,
                    configuration: configuration,
                    dataLine: dataLine
                )
            }
            return ScreenPrivacy.isCredential(strength, kind: kind, configuration: configuration, name: name)
        }

        private func lineFacts(for line: NSRange) -> LineFacts {
            if let current, current.range == line {
                return current
            }
            let facts = LineFacts(line, in: nsText, units)
            current = facts
            return facts
        }

        /// The line's text before the name, without spaces at its start, begins `Input:` or another example prefix.
        /// Those prefixes are short, so 64 units after the first character that is not a space decide it.
        private func startsExample(_ facts: LineFacts, before location: Int) -> Bool {
            let first = facts.firstNonBlank
            guard location > first else {
                return false
            }
            let window = NSRange(location: first, length: min(location, first + 64) - first)
            return ScreenPrivacy.isExampleLine(nsText.substring(with: window))
        }

        /// A weak name labels a credential only when its value looks generated, which needs a number or both cases,
        /// or when a configuration name of two or more words has a long plain value, which needs a
        /// lower-case letter. Every value `classify` can read is made of the scalars in `start..<end` (and spaces), so
        /// a value without them is not a credential.
        private func mayHoldWeakCredential(_ start: Int, _ end: Int, configuration: Bool, name: String) -> Bool {
            let hasNumber = number.first(from: start, in: characterBits) { $0 & Self.numberBit != 0 } < end
            let hasUpper = upper.first(from: start, in: characterBits) { $0 & Self.upperBit != 0 } < end
            let hasLower = lower.first(from: start, in: characterBits) { $0 & Self.lowerBit != 0 } < end
            if hasNumber || (hasUpper && hasLower) {
                return true
            }
            return hasLower && configuration && ScreenPrivacy.words(in: name).count >= 2
        }

        /// A character whose first scalar has a numeric type (`Character.isNumber`).
        private static let numberBit: UInt8 = 1
        /// A character that `Character.isUppercase` may call upper case.
        private static let upperBit: UInt8 = 2
        /// A character that `Character.isLowercase` may call lower case.
        private static let lowerBit: UInt8 = 4

        /// The bits of every UTF-16 unit of `text`, set from its scalar, so that a character is a number, upper case or
        /// lower case only if one of its scalars has that bit. A scalar gets the bits of the character it makes on its
        /// own. It also gets the upper-case bit if lower-casing changes it, and the lower-case bit if upper-casing
        /// changes it: a character of several scalars is upper case only if lower-casing changes it, and lower case
        /// only if upper-casing does. It is a number only if its first scalar has a numeric type.
        private static func characterBits(of text: String) -> [UInt8] {
            var bits: [UInt8] = []
            bits.reserveCapacity(text.utf16.count)
            var known: [UInt32: UInt8] = [:]
            for scalar in text.unicodeScalars {
                let value = scalar.value
                var bit: UInt8 = 0
                if value < 0x80 {
                    if value >= 0x30 && value <= 0x39 {
                        bit = numberBit
                    } else if value >= 0x41 && value <= 0x5A {
                        bit = upperBit
                    } else if value >= 0x61 && value <= 0x7A {
                        bit = lowerBit
                    }
                } else if let cached = known[value] {
                    bit = cached
                } else {
                    let character = Character(scalar)
                    let properties = scalar.properties
                    if properties.numericType != nil {
                        bit |= numberBit
                    }
                    if character.isUppercase || properties.changesWhenLowercased {
                        bit |= upperBit
                    }
                    if character.isLowercase || properties.changesWhenUppercased {
                        bit |= lowerBit
                    }
                    known[value] = bit
                }
                bits.append(bit)
                if value > 0xFFFF {
                    bits.append(bit)
                }
            }
            return bits
        }

        /// The part of an assignment's value that `classify` reads.
        private enum Part {
            /// `start..<end`: classifying it gives the same kind as classifying the whole value.
            case upTo(Int)
            /// The value's token is code, however long it is (`isCode`), so the kind is known without copying it. The
            /// value must be ASCII from its start through `through` (or its end), where every character `classify`
            /// looks at before the token has been read. (`windowPart` gives its cut here, which nothing reads.)
            case code(through: Int)
            /// `classify` would read far (`longValue` units or more), so the kind was worked out from tables
            /// (`ValueTables`) instead. As for `code`, the value must be ASCII from its start through `through`, just
            /// past the last character `classify` reads (or its end).
            case known(ValueKind, through: Int)
            /// The name is weak and its value cannot be a generated secret, whatever its kind (`quotedPartVerdict`).
            case notCredential
        }

        /// How far `classify` may read a value before its kind is worked out from tables instead. Shorter values
        /// are copied and classified as before.
        private static let longValue = 64

        /// The part of the value `start..<end` that `classify` reads with these arguments. It is worked out over ASCII
        /// text only, where each character is one UTF-16 unit, and the value is cut only between two ASCII
        /// characters, so the characters before the cut are the same. Otherwise, the value may still be cut after a
        /// window of its first characters (`windowPart`). In every other case it is the whole value.
        private func classifiedPart(from start: Int, to end: Int, separator: String, quote: Character?,
                                    configuration: Bool, dataLine: Bool, weak: Bool) -> Part {
            let part: Part?
            if let quote {
                part = quote.asciiValue.flatMap { quotedPart(UInt16($0), from: start, to: end) }
            } else {
                part = unquotedPart(from: start, to: end, colon: separator == ":", configuration: configuration,
                                    dataLine: dataLine)
            }
            switch part {
            case .code(let through) where nonASCIIPositions[start] > min(through, end - 1):
                return .code(through: through)
            case .known(let kind, let through) where nonASCIIPositions[start] > min(through, end - 1):
                return .known(kind, through: through)
            case .upTo(let reach) where reach < end && nonASCIIPositions[start] > reach:
                return .upTo(reach)
            default:
                if let cut = windowPart(from: start, to: end, separator: separator, quote: quote,
                                        configuration: configuration, weak: weak) {
                    return cut
                }
                return .upTo(end)
            }
        }

        /// A part for a long value that the ASCII reading above could not place, such as one with other characters
        /// near its start (`password=é(password=é(…`): 48,000 characters of such pairs took about a minute, because
        /// every pair's value, the rest of the line, was copied and classified. The value is cut at the first
        /// position at least 16, then 64, then 256 units into it (the first two searched to 32 and 128) where an
        /// ASCII character that is not whitespace is followed by another ASCII character. There is always a grapheme
        /// break there, so the characters before the cut are the value's own, and `classify` trims nothing from the
        /// cut's end. A cut is used only when `partVerdict` (or, when the separator is inside a string,
        /// `quotedPartVerdict`) finds that `classify` gives the same kind for `start..<cut` as for the whole value, or
        /// that the kind is `.code` (`code`'s `through` is not used here). Nil for a short value or when no cut is
        /// found.
        private func windowPart(from start: Int, to end: Int, separator: String, quote: Character?,
                                configuration: Bool, weak: Bool) -> Part? {
            guard end - start > 2 * Self.longValue else {
                return nil
            }
            var window = 16
            var searchFrom = start + window
            while window <= 256 {
                // The last window is searched up to the value's end. A name that starts another pair is ASCII, so on
                // a line of pairs the search stops at the next name at the latest.
                let limit = window == 256 ? end - 1 : min(end - 1, start + 2 * window)
                var cut = max(searchFrom, start + window)
                while cut <= limit {
                    let before = units[cut - 1]
                    if before < 0x80 && units[cut] < 0x80 && !Self.isWhitespaceOrNewline(before) {
                        break
                    }
                    cut += 1
                }
                if cut <= limit {
                    let part = nsText.substring(with: NSRange(location: start, length: cut - start))
                    let verdict: ScreenPrivacy.PartVerdict
                    if let quote {
                        verdict = ScreenPrivacy.quotedPartVerdict(part, quote: quote, weak: weak)
                    } else {
                        verdict = ScreenPrivacy.partVerdict(part, separator: separator, configuration: configuration,
                                                            noMoreSpaces: spaceOrTabPositions[cut] >= end)
                    }
                    switch verdict {
                    case .notCredential:
                        return .notCredential
                    case .code:
                        return .code(through: cut)
                    case .sameKind:
                        return .upTo(cut)
                    case .mayDiffer:
                        break
                    }
                }
                searchFrom = cut + 1
                window *= 4
            }
            return nil
        }

        /// How far `classify` reads a value whose separator is inside a string (`insideString` is `quote`): up to and
        /// through the first `quote` that does not follow a backslash (`prefix(of:upToUnescaped:)`, whose first
        /// character never counts as escaped). When that string is long, or has no closing quote and the value is
        /// long, its kind is worked out from tables. Nil when the value is short and has no closing quote.
        private func quotedPart(_ quote: UInt16, from start: Int, to end: Int) -> Part? {
            if let close = valueTables.unescapedQuote(quote, from: start, to: end) {
                guard close + 1 - start >= Self.longValue else {
                    return .upTo(close + 1)
                }
                let kind = valueTables.quotedKind(start, close, interpolating: false, inMessage: true)
                return .known(kind, through: close + 1)
            }
            guard end - start >= Self.longValue else {
                return nil
            }
            return .known(valueTables.quotedKind(start, end, interpolating: false, inMessage: true), through: end - 1)
        }

        /// How far `classify` reads an unquoted value (`insideString` nil), step by step as it does: trimming, a type
        /// annotation after `:`, a quoted value, the words and the token. Nil when the text is not ASCII or the value
        /// is read to its end.
        private func unquotedPart(from start: Int, to end: Int, colon: Bool, configuration: Bool,
                                  dataLine: Bool) -> Part? {
            let valueEnd = trimmedEnd(from: start, to: end)
            var valueStart = start
            while valueStart < valueEnd {
                guard units[valueStart] < 0x80 else {
                    return nil
                }
                guard Self.isWhitespaceOrNewline(units[valueStart]) else {
                    break
                }
                valueStart += 1
            }
            guard valueStart < valueEnd else {
                // All whitespace: an empty value.
                return .upTo(start)
            }
            switch valuePart(from: valueStart, to: valueEnd, colon: colon, configuration: configuration,
                             dataLine: dataLine) {
            case .code(let through):
                return .code(through: through)
            case .known(let kind, let through):
                return .known(kind, through: through)
            case .upTo(let needed):
                return keepingTrim(needed, valueEnd: valueEnd).map(Part.upTo)
            case .notCredential:
                return .notCredential
            case nil:
                return nil
            }
        }

        /// `needed`, or just past the first character at or after it that is not whitespace. `classify` trims the
        /// value's end, so a cut just after a `\r` would drop it from the token.
        private func keepingTrim(_ needed: Int, valueEnd: Int) -> Int? {
            guard needed < valueEnd else {
                return valueEnd
            }
            var cut = needed
            while Self.isWhitespaceOrNewline(units[cut - 1]) {
                guard units[cut] < 0x80 else {
                    return nil
                }
                cut += 1
            }
            return cut
        }

        /// `unquotedPart` for the trimmed value `start..<end`.
        private func valuePart(from start: Int, to end: Int, colon: Bool, configuration: Bool,
                               dataLine: Bool) -> Part? {
            var valueStart = start
            let valueEnd = end
            var needed = valueStart + 1
            // The separator `classify` goes on with: a type annotation turns `:` into `=`.
            var colonValue = colon
            if colon {
                guard let annotation = annotationReach(from: valueStart, to: valueEnd) else {
                    return nil
                }
                needed = max(needed, annotation.needed)
                if let assigned = annotation.assignedStart {
                    guard assigned < valueEnd else {
                        // `name: Type =` with nothing after it: an empty value.
                        return .upTo(needed)
                    }
                    valueStart = assigned
                    colonValue = false
                }
            }
            // A quote, or a one-letter prefix and a quote (`f"…"`), starts a quoted value.
            let first = units[valueStart]
            needed = max(needed, min(valueStart + 2, valueEnd))
            var second: UInt16?
            if valueStart + 1 < valueEnd {
                guard units[valueStart + 1] < 0x80 else {
                    return nil
                }
                second = units[valueStart + 1]
            }
            let prefixed = second.map(Self.isQuote) == true && Self.quotePrefixes.contains(first)
            if Self.isQuote(first) || prefixed {
                let quote = prefixed ? second! : first
                let bodyStart = valueStart + (prefixed ? 2 : 1)
                let close = valueTables.unescapedQuote(quote, from: bodyStart, to: valueEnd)
                // Without a closing quote, the whole body is read.
                let reach = close.map { max(needed, $0 + 1) } ?? valueEnd
                guard reach - start >= Self.longValue else {
                    return close.map { _ in .upTo(reach) }
                }
                let kind: ValueKind
                if close == nil && !valueTables.hasLetterOrNumber(bodyStart, valueEnd) {
                    // A label such as `"Password: "` whose closing quote is the value: `")`.
                    kind = .empty
                } else {
                    let interpolating = quote == 0x60 || (prefixed && [0x66, 0x46, 0x24].contains(first))
                    kind = valueTables.quotedKind(bodyStart, close ?? valueEnd, interpolating: interpolating,
                                                  inMessage: false)
                }
                return .known(kind, through: Self.lastRead(reach, valueEnd: valueEnd))
            }
            return tokenPart(from: valueStart, to: valueEnd, needed: needed, configuration: configuration,
                             colon: colonValue, dataLine: dataLine)
        }

        /// The words and the token of an unquoted value `start..<end` that starts with a character that is not a
        /// space: a scheme word (`Bearer`) dropped, the token up to a stop character, and, when the token is all
        /// letters, whether there are three words after the scheme. The token is found from tables, not by reading
        /// it, because on a line of pairs with nothing between them each token runs to the line's end.
        private func tokenPart(from start: Int, to end: Int, needed: Int, configuration: Bool, colon: Bool,
                               dataLine: Bool) -> Part? {
            var needed = needed
            var wordsSeen = 1
            var wordEnd = min(spaceOrTab(from: start), end)
            var tokenStart = start
            if wordEnd < end && isAuthScheme(start..<wordEnd) {
                guard let second = afterSpacesAndTabs(from: wordEnd, to: end), second < end else {
                    return nil
                }
                wordsSeen = 2
                tokenStart = second
                wordEnd = min(spaceOrTab(from: second), end)
                needed = max(needed, second + 1)
            }
            let stops = configuration ? spaceOrTabPositions : tokenStopPositions
            let tokenEnd = min(stops[tokenStart], end)
            guard nonASCIIPositions[tokenStart] >= tokenEnd else {
                return nil
            }
            if tokenEnd > tokenStart && isCode(tokenStart..<tokenEnd, configuration: configuration) {
                // A character after one that was read can join it (`=>` then a combining mark is not `=>`).
                return .code(through: Self.lastRead(max(needed, tokenEnd), valueEnd: end))
            }
            needed = max(needed, tokenEnd, tokenStart + 1)
            let allLetters = tokenEnd > tokenStart && nonLetterPositions[tokenStart] >= tokenEnd
            var threeWords = false
            if allLetters {
                // `words.count >= 3` after the scheme is dropped: the start of the third word after it.
                let wanted = wordsSeen + 2
                var position = wordEnd
                while wordsSeen < wanted {
                    guard let next = afterSpacesAndTabs(from: position, to: end) else {
                        return nil
                    }
                    guard next < end else {
                        break
                    }
                    wordsSeen += 1
                    if wordsSeen == wanted {
                        needed = max(needed, next + 1)
                        threeWords = true
                        break
                    }
                    position = min(spaceOrTab(from: next), end)
                }
            }
            guard needed - start >= Self.longValue else {
                return .upTo(needed)
            }
            let kind = valueTables.tokenKind(tokenStart, tokenEnd, threeWords: threeWords, colon: colon,
                                             dataLine: dataLine, configuration: configuration)
            return .known(kind, through: Self.lastRead(needed, valueEnd: end))
        }

        /// The `through` of a `code` or `known` part that reads up to `reach` in a value trimmed to end at
        /// `valueEnd`. Past the value's last character nothing can join it: `classify` trims the whitespace there, so
        /// a line that ends in a no-break space still takes the fast path.
        private static func lastRead(_ reach: Int, valueEnd: Int) -> Int {
            min(reach, valueEnd - 1)
        }

        /// A token that `classify` calls code, whatever else it holds: a reference (`$name`, `@name`, `:name`,
        /// `%s`, `%(`), a path (`/…`, `~/…`, `./…`, `../…`), or, for a name that is not configuration, `&…` or a
        /// token with a bracket in it. `classify` returns `.code` at these checks, and every check before them
        /// returns `.code` or goes on, so the rest of the token is never read.
        private func isCode(_ token: Range<Int>, configuration: Bool) -> Bool {
            let first = units[token.lowerBound]
            let second: UInt16? = token.count > 1 ? units[token.lowerBound + 1] : nil
            let third: UInt16? = token.count > 2 ? units[token.lowerBound + 2] : nil
            if let second {
                let isWord = Self.isLetter(second) || (second >= 0x30 && second <= 0x39) || second == 0x5F
                if (first == 0x24 || first == 0x40 || first == 0x3A) && isWord {
                    return true
                }
                if first == 0x25 && (Self.isLetter(second) || second == 0x28) {
                    return true
                }
            }
            let isPath = first == 0x2F
                || (second == 0x2F && (first == 0x7E || first == 0x2E))
                || (first == 0x2E && second == 0x2E && third == 0x2F)
            if isPath {
                return true
            }
            guard !configuration else {
                return false
            }
            return first == 0x26 || bracketPositions[token.lowerBound] < token.upperBound
        }

        /// `valueAfterTypeAnnotation`: the first `=` decides. It starts an annotation when a space comes before it,
        /// neither `=` nor `>` after it, and the text before it is a type (`String`, `Map<K, V>`); any other `=`, or
        /// a character no type holds, means there is none, whatever follows. Nil when the text is not ASCII.
        private func annotationReach(from start: Int, to end: Int) -> (needed: Int, assignedStart: Int?)? {
            var index = start
            while index < end {
                let unit = units[index]
                guard unit < 0x80 else {
                    return nil
                }
                if unit == 0x3D {
                    var next: UInt16?
                    if index + 1 < end {
                        guard units[index + 1] < 0x80 else {
                            return nil
                        }
                        next = units[index + 1]
                    }
                    let reach = min(index + 2, end)
                    let previous: UInt16? = index > start ? units[index - 1] : nil
                    guard next != 0x3D && next != 0x3E && previous == 0x20 else {
                        return (reach, nil)
                    }
                    var annotationEnd = index
                    while annotationEnd > start
                            && (units[annotationEnd - 1] == 0x20 || units[annotationEnd - 1] == 0x09) {
                        annotationEnd -= 1
                    }
                    let validHead = Self.isLetter(units[start]) || units[start] == 0x5F || units[start] == 0x26
                    let hasTab = (start..<annotationEnd).contains { units[$0] == 0x09 }
                    guard validHead && !hasTab else {
                        return (reach, nil)
                    }
                    guard let assigned = afterSpacesAndTabs(from: index + 1, to: end) else {
                        return nil
                    }
                    return (max(reach, min(assigned + 1, end)), assigned)
                }
                if !Self.isAnnotationCharacter(unit) {
                    return (index + 1, nil)
                }
                index += 1
            }
            // No `=`: no annotation, and none in any shorter value either.
            return (start + 1, nil)
        }

        /// The first position at or after `start` before `end` that is not a space or tab; nil at a unit that is not
        /// ASCII.
        private func afterSpacesAndTabs(from start: Int, to end: Int) -> Int? {
            var index = start
            while index < end {
                guard units[index] < 0x80 else {
                    return nil
                }
                guard units[index] == 0x20 || units[index] == 0x09 else {
                    break
                }
                index += 1
            }
            return index
        }

        /// `Bearer`, `Basic`, `Token` or `Digest` in any case.
        private func isAuthScheme(_ range: Range<Int>) -> Bool {
            guard range.count == 5 || range.count == 6, range.allSatisfy({ Self.isLetter(units[$0]) }) else {
                return false
            }
            let word = String(decoding: range.map { UInt8(units[$0] | 0x20) }, as: UTF8.self)
            return ScreenPrivacy.authSchemes.contains(word)
        }

        /// Where the whitespace and line breaks at the end of `start..<end` start; `start` if it is all whitespace.
        private func trimmedEnd(from start: Int, to end: Int) -> Int {
            if trailingSpace?.end != end {
                var index = end
                while index > 0 && Self.isWhitespaceOrNewline(units[index - 1]) {
                    index -= 1
                }
                trailingSpace = (end, index)
            }
            return max(start, trailingSpace!.start)
        }

        private func spaceOrTab(from position: Int) -> Int {
            spaceOrTabPositions[position]
        }

        /// For each position of `units` and for its end, the first position at or after it whose unit passes
        /// `test`, or `units.count`.
        private static func nextPositions(in units: [UInt16], where test: (UInt16) -> Bool) -> [Int] {
            var positions = [Int](repeating: units.count, count: units.count + 1)
            var next = units.count
            for index in stride(from: units.count - 1, through: 0, by: -1) {
                if test(units[index]) {
                    next = index
                }
                positions[index] = next
            }
            return positions
        }

        /// A UTF-16 unit that is a whitespace or line-break character (`CharacterSet.whitespacesAndNewlines`).
        private static func isWhitespaceOrNewline(_ unit: UInt16) -> Bool {
            Unicode.Scalar(unit).map(CharacterSet.whitespacesAndNewlines.contains) ?? false
        }

        private static func isLetter(_ unit: UInt16) -> Bool {
            (unit >= 0x41 && unit <= 0x5A) || (unit >= 0x61 && unit <= 0x7A)
        }

        private static func isQuote(_ unit: UInt16) -> Bool {
            unit == 0x22 || unit == 0x27 || unit == 0x60
        }

        /// The letters that may come before a quote in a quoted value: `f"…"`, `r'…'`, `$"…"`.
        private static let quotePrefixes = Set("fFrRbBuU$@".utf16)

        /// Characters that end an unquoted token of a name that is not configuration, besides spaces and tabs.
        private static let tokenStops = Set(",;)}".utf16)

        /// The brackets that make a token code (`classify`): `(`, `[`, `{`, `<`.
        private static let brackets = Set("([{<".utf16)

        /// An ASCII character a type annotation may hold (`valueAfterTypeAnnotation`), or a tab, which is trimmed
        /// from its ends.
        private static func isAnnotationCharacter(_ unit: UInt16) -> Bool {
            let isDigit = unit >= 0x30 && unit <= 0x39
            return isLetter(unit) || isDigit || unit == 0x09 || annotationSymbols.contains(unit)
        }

        private static let annotationSymbols = Set("_.<>[]?&!, ".utf16)
    }

    /// `classify`'s checks on a whole token or quoted text, answered from tables built once per text, for ASCII text,
    /// where every UTF-16 unit is one character. `AssignmentScan` uses them for values that `classify` would read far.
    /// On a line of pairs with nothing between them each value runs to the line's end, and reading every one took time
    /// growing with the square of the line's length (48,000 characters of `PASSWORD=$(…` took about 10 s).
    ///
    /// Each check names the one in `classify` that it answers and gives the same result for the text
    /// `start..<end`, which must be ASCII. A table holds, for each position and for the text's end, the first
    /// position at or after it where a test passes (`next`), or the smallest end of a piece of text that starts at or
    /// after it (`ends`), so that whether `start..<end` holds such a character or piece is one look-up.
    private final class ValueTables {
        private let units: [UInt16]

        init(_ units: [UInt16]) {
            self.units = units
        }

        private lazy var letters = next { Self.isLetter($0) }
        private lazy var digits = next { Self.isDigit($0) }
        private lazy var lowercase = next { $0 >= 0x61 && $0 <= 0x7A }
        private lazy var uppercase = next { $0 >= 0x41 && $0 <= 0x5A }
        /// `Character.isWhitespace` for ASCII: tab through carriage return, and space.
        private lazy var whitespace = next { ($0 >= 0x09 && $0 <= 0x0D) || $0 == 0x20 }
        private lazy var spaces = next { $0 == 0x20 }
        private lazy var nonSpaces = next { $0 != 0x20 }
        /// Neither a space nor a tab (`CharacterSet.whitespaces` for ASCII).
        private lazy var nonBlanks = next { $0 != 0x20 && $0 != 0x09 }
        private lazy var braces = next { $0 == 0x7B }
        private lazy var brackets = next { $0 == 0x28 || $0 == 0x5B || $0 == 0x7B || $0 == 0x3C }
        private lazy var nonLetters = next { !Self.isLetter($0) }
        private lazy var nonXs = next { $0 != 0x78 && $0 != 0x58 }
        private lazy var nonStars = next { $0 != 0x2A }
        /// Not a capital, digit or `_`.
        private lazy var nonSnake = next { !(($0 >= 0x41 && $0 <= 0x5A) || Self.isDigit($0) || $0 == 0x5F) }
        /// Not a letter, digit or `_`.
        private lazy var nonWord = next { !Self.isWord($0) }
        private lazy var nonAlphanumeric = next { !Self.isLetter($0) && !Self.isDigit($0) }
        /// Not a character of a dotted reference: a letter, digit, `_`, `$`, `.`, `?` or `!`.
        private lazy var nonDotted = next { !Self.isWord($0) && ![0x24, 0x2E, 0x3F, 0x21].contains($0) }
        private lazy var dots = next { $0 == 0x2E }
        /// Neither `?` nor `!`, which `isDottedReference` removes first.
        private lazy var nonMarks = next { $0 != 0x3F && $0 != 0x21 }
        /// A `.` whose next character after any `?` and `!` is a `.` or a digit: the part after it is empty or does
        /// not start with a letter, `_` or `$`.
        private lazy var badDots = positions { index in
            guard self.units[index] == 0x2E else {
                return false
            }
            let head = self.nonMarks[index + 1]
            return head < self.units.count && (self.units[head] == 0x2E || Self.isDigit(self.units[head]))
        }
        /// Quotes that do not follow a backslash.
        private lazy var doubleQuotes = positions { self.isUnescaped(0x22, at: $0) }
        private lazy var singleQuotes = positions { self.isUnescaped(0x27, at: $0) }
        private lazy var backticks = positions { self.isUnescaped(0x60, at: $0) }
        /// `${`, `$(`, `{{`, `\(`, `{}`, and `{` with digits and `}` (`isReference`).
        private lazy var referenceEnds = ends { index in
            let first = self.units[index]
            guard first == 0x24 || first == 0x7B || first == 0x5C, index + 1 < self.units.count else {
                return nil
            }
            let second = self.units[index + 1]
            switch first {
            case 0x24:
                return second == 0x7B || second == 0x28 ? index + 2 : nil
            case 0x5C:
                return second == 0x28 ? index + 2 : nil
            default:
                if second == 0x7B || second == 0x7D {
                    return index + 2
                }
                return self.slotEnd(from: index, head: Self.isDigit, body: Self.isDigit)
            }
        }
        /// `{`, a letter or `_`, letters, digits or `_`, and `}` (`isReference` with brace slots).
        private lazy var nameSlotEnds = ends { index in
            self.slotEnd(from: index, head: { Self.isLetter($0) || $0 == 0x5F }, body: Self.isWord)
        }
        /// `...` (`isPlaceholder`).
        private lazy var ellipsisEnds = ends { index in
            self.hasText([0x2E, 0x2E, 0x2E], at: index) ? index + 3 : nil
        }
        /// TOKEN, KEY, SECRET, JWT or PASSWORD (`isPlaceholder`).
        private lazy var snakeWordEnds = ends { index in
            Self.snakeWords.first { self.hasText($0, at: index) }.map { index + $0.count }
        }
        /// For each position, one past the last character before it that is not a space or tab, or 0.
        private lazy var blankStarts: [Int] = {
            var result = [Int](repeating: 0, count: units.count + 1)
            for index in units.indices {
                result[index + 1] = units[index] == 0x20 || units[index] == 0x09 ? result[index] : index + 1
            }
            return result
        }()
        /// For each position, the last `.` before it, or -1.
        private lazy var previousDots: [Int] = {
            var result = [Int](repeating: -1, count: units.count + 1)
            for index in units.indices {
                result[index + 1] = units[index] == 0x2E ? index : result[index]
            }
            return result
        }()

        private static let snakeWords: [[UInt16]] = ["TOKEN", "KEY", "SECRET", "JWT", "PASSWORD"].map {
            Array($0.utf16)
        }

        /// The first `quote` at or after `start` before `end` that is unescaped as `prefix(of:upToUnescaped:)` reads
        /// text starting at `start`: the first character never counts as escaped.
        func unescapedQuote(_ quote: UInt16, from start: Int, to end: Int) -> Int? {
            guard start < end else {
                return nil
            }
            if units[start] == quote {
                return start
            }
            let table = quote == 0x22 ? doubleQuotes : (quote == 0x27 ? singleQuotes : backticks)
            let found = table[start + 1]
            return found < end ? found : nil
        }

        /// `body.contains(where: { $0.isLetter || $0.isNumber })`.
        func hasLetterOrNumber(_ start: Int, _ end: Int) -> Bool {
            letters[start] < end || digits[start] < end
        }

        /// `classify` for an unquoted value, from its token on: the token is `start..<end`, `threeWords` tells whether
        /// the value has three words after any scheme, and `colon` and `dataLine` are as `classify` has them.
        func tokenKind(_ start: Int, _ end: Int, threeWords: Bool, colon: Bool, dataLine: Bool,
                       configuration: Bool) -> ValueKind {
            let count = end - start
            guard count > 0 else {
                return .empty
            }
            if isReference(start, end, braceSlots: !configuration) || isPlaceholder(start, end) {
                return .code
            }
            if count <= 6 && Int(text(start, end)) != nil {
                return .code
            }
            if threeWords && nonLetters[start] >= end {
                return .code
            }
            if isPath(start, end) {
                return .code
            }
            if configuration {
                return plainKind(start, end)
            }
            if units[start] == 0x26 || brackets[start] < end {
                return .code
            }
            if count <= 16 && ScreenPrivacy.codeWords.contains(text(start, end).lowercased()) {
                return .code
            }
            if isDottedReference(start, end) {
                return .code
            }
            guard isIdentifier(start, end) else {
                return plainKind(start, end)
            }
            let generated = count >= 16 && digits[start] < end && uppercase[start] < end && lowercase[start] < end
            if generated {
                return .literal
            }
            if colon && dataLine && !isTypeName(start, end) {
                return plainKind(start, end)
            }
            return .code
        }

        /// `classifyQuoted(text, interpolating:inMessage:)`.
        func quotedKind(_ start: Int, _ end: Int, interpolating: Bool, inMessage: Bool) -> ValueKind {
            // Trimmed of spaces and tabs.
            let contentStart = nonBlanks[start]
            guard contentStart < end else {
                return .empty
            }
            let contentEnd = blankStarts[end]
            if isAuthScheme(contentStart, contentEnd) {
                return .code
            }
            // The words between spaces, and the text after a first word that is a scheme. Joining the other words
            // with one space, as `classifyQuoted` does, changes none of the checks below.
            let firstEnd = min(spaces[contentStart], contentEnd)
            var wordCount = 1
            var secondStart = contentEnd
            if firstEnd < contentEnd {
                secondStart = nonSpaces[firstEnd]
                wordCount = min(spaces[secondStart], contentEnd) < contentEnd ? 3 : 2
            }
            let from = wordCount >= 2 && isAuthScheme(contentStart, firstEnd) ? secondStart : contentStart
            if isReference(from, contentEnd, braceSlots: true) || isPlaceholder(from, contentEnd) {
                return .code
            }
            if interpolating && braces[from] < contentEnd {
                return .code
            }
            if inMessage && wordCount >= 3 {
                return .code
            }
            return plainKind(from, contentEnd)
        }

        /// `isReference(text, braceSlots:)`.
        private func isReference(_ start: Int, _ end: Int, braceSlots: Bool) -> Bool {
            let count = end - start
            if count == 1 && units[start] == 0x3F {
                return true
            }
            if referenceEnds[start] <= end || (braceSlots && nameSlotEnds[start] <= end) {
                return true
            }
            guard count >= 2 else {
                return false
            }
            let second = units[start + 1]
            switch units[start] {
            case 0x24, 0x40, 0x3A:
                return Self.isWord(second)
            case 0x25:
                return Self.isLetter(second) || second == 0x28
            default:
                return false
            }
        }

        /// `isPlaceholder(text)`. The words it compares the whole text with hold no space, so text with a space is
        /// none of them, even after `classifyQuoted` joins its words with one space.
        private func isPlaceholder(_ start: Int, _ end: Int) -> Bool {
            let count = end - start
            if units[start] == 0x3C && units[end - 1] == 0x3E {
                return true
            }
            if ellipsisEnds[start] <= end {
                return true
            }
            if count >= 3 && (nonXs[start] >= end || nonStars[start] >= end) {
                return true
            }
            let isWord = count <= 16 && spaces[start] >= end
            if isWord && ScreenPrivacy.placeholderWords.contains(text(start, end).lowercased()) {
                return true
            }
            if isUpperSnake(start, end) {
                return true
            }
            guard count >= 4 && text(start, start + 4).lowercased() == "your" else {
                return false
            }
            return count == 4 || [0x2D, 0x5F, 0x20, 0x3C].contains(units[start + 4])
        }

        /// `^(?=[A-Z0-9_]*+$)[A-Z0-9_]*?(?:TOKEN|KEY|SECRET|JWT|PASSWORD)` (`isPlaceholder`). As
        /// `range(of:options:)` runs it, `$` matches only at the text's end, not before a line break that ends it.
        private func isUpperSnake(_ start: Int, _ end: Int) -> Bool {
            nonSnake[start] >= end && snakeWordEnds[start] <= end
        }

        /// `isDottedReference(token)`: without `?` and `!`, two or more parts between dots, each starting with a
        /// letter, `_` or `$` and holding only letters, digits, `_` and `$`.
        private func isDottedReference(_ start: Int, _ end: Int) -> Bool {
            guard nonDotted[start] >= end && dots[start] < end && badDots[start] >= end else {
                return false
            }
            let head = nonMarks[start]
            guard head < end && (Self.isLetter(units[head]) || units[head] == 0x5F || units[head] == 0x24) else {
                return false
            }
            return nonMarks[previousDots[end] + 1] < end
        }

        /// `isIdentifier(token)`.
        private func isIdentifier(_ start: Int, _ end: Int) -> Bool {
            (Self.isLetter(units[start]) || units[start] == 0x5F) && nonWord[start] >= end
        }

        /// `isTypeName(token)`.
        private func isTypeName(_ start: Int, _ end: Int) -> Bool {
            units[start] >= 0x41 && units[start] <= 0x5A && lowercase[start] < end && nonAlphanumeric[start] >= end
        }

        /// `plainKind(text)`, with `looksGenerated`.
        private func plainKind(_ start: Int, _ end: Int) -> ValueKind {
            let isLong = end - start >= 8 && whitespace[start] >= end
            let hasLower = lowercase[start] < end
            let hasDigit = digits[start] < end
            let mixedCase = hasLower && uppercase[start] < end
            if isLong && letters[start] < end && (hasDigit || mixedCase) {
                return .literal
            }
            return isLong && hasLower ? .word : .shortWord
        }

        /// A path prefix: `/`, `~/`, `./` or `../`.
        private func isPath(_ start: Int, _ end: Int) -> Bool {
            let first = units[start]
            if first == 0x2F {
                return true
            }
            guard end - start >= 2 && (first == 0x7E || first == 0x2E) else {
                return false
            }
            if units[start + 1] == 0x2F {
                return true
            }
            return first == 0x2E && units[start + 1] == 0x2E && end - start >= 3 && units[start + 2] == 0x2F
        }

        /// `authSchemes.contains(text.lowercased())`.
        private func isAuthScheme(_ start: Int, _ end: Int) -> Bool {
            (end - start == 5 || end - start == 6) && ScreenPrivacy.authSchemes.contains(text(start, end).lowercased())
        }

        /// The end of `{`, one `head` and any `body` units, and `}`, starting at `index`.
        private func slotEnd(from index: Int, head: (UInt16) -> Bool, body: (UInt16) -> Bool) -> Int? {
            guard units[index] == 0x7B, index + 1 < units.count, head(units[index + 1]) else {
                return nil
            }
            var close = index + 2
            while close < units.count && body(units[close]) {
                close += 1
            }
            return close < units.count && units[close] == 0x7D ? close + 1 : nil
        }

        private func hasText(_ piece: [UInt16], at index: Int) -> Bool {
            index + piece.count <= units.count && piece.indices.allSatisfy { units[index + $0] == piece[$0] }
        }

        private func isUnescaped(_ quote: UInt16, at index: Int) -> Bool {
            units[index] == quote && (index == 0 || units[index - 1] != 0x5C)
        }

        private func text(_ start: Int, _ end: Int) -> String {
            String(decoding: units[start..<end], as: UTF16.self)
        }

        private func next(_ test: (UInt16) -> Bool) -> [Int] {
            positions { test(self.units[$0]) }
        }

        /// For each position and for the end, the first position at or after it that passes `test`, or the end.
        private func positions(_ test: (Int) -> Bool) -> [Int] {
            var result = [Int](repeating: units.count, count: units.count + 1)
            var found = units.count
            for index in stride(from: units.count - 1, through: 0, by: -1) {
                if test(index) {
                    found = index
                }
                result[index] = found
            }
            return result
        }

        /// For each position and for the end, the smallest `end(start)` of the starts at or after it, or `Int.max`.
        private func ends(_ end: (Int) -> Int?) -> [Int] {
            var result = [Int](repeating: Int.max, count: units.count + 1)
            var smallest = Int.max
            for index in stride(from: units.count - 1, through: 0, by: -1) {
                if let found = end(index) {
                    smallest = min(smallest, found)
                }
                result[index] = smallest
            }
            return result
        }

        private static func isLetter(_ unit: UInt16) -> Bool {
            (unit >= 0x41 && unit <= 0x5A) || (unit >= 0x61 && unit <= 0x7A)
        }

        private static func isDigit(_ unit: UInt16) -> Bool {
            unit >= 0x30 && unit <= 0x39
        }

        private static func isWord(_ unit: UInt16) -> Bool {
            isLetter(unit) || isDigit(unit) || unit == 0x5F
        }
    }

    /// What every pair on one line needs from the line's text before the pair.
    private final class LineFacts {
        let range: NSRange
        /// The first position that is not a space (`CharacterSet.whitespaces`), or the line's end.
        let firstNonBlank: Int
        /// The first position that is not a space, tab, `-` or quote, or the line's end. A name at or before it
        /// starts its line, as in YAML, `.env` files and HTTP headers (`dataLine`).
        let firstNonData: Int
        var quotes: QuoteScan

        init(_ range: NSRange, in text: NSString, _ units: [UInt16]) {
            self.range = range
            let end = NSMaxRange(range)
            var index = range.location
            while index < end && (Unicode.Scalar(units[index]).map(CharacterSet.whitespaces.contains) ?? false) {
                index += 1
            }
            firstNonBlank = index
            index = range.location
            while index < end && [0x20, 0x09, 0x2D, 0x22, 0x27].contains(units[index]) {
                index += 1
            }
            firstNonData = index
            quotes = QuoteScan(text.substring(with: range))
        }
    }

    /// `openQuote(in:)` of a line's text up to each separator in turn, reading each character once.
    private struct QuoteScan {
        private let line: String
        private var index: String.Index
        private var offset = 0
        private var counts = QuoteCounts()
        private var previous: Character?

        init(_ line: String) {
            self.line = line
            index = line.startIndex
        }

        /// The quote still open before the UTF-16 offset `end` in the line. The line's characters that end by then
        /// are counted. One that runs past `end` (a prepended mark joined to the separator) is neither a quote nor
        /// a backslash in the text before `end` either.
        mutating func openQuote(before end: Int) -> Character? {
            while index < line.endIndex {
                let character = line[index]
                let length = character.utf16.count
                guard offset + length <= end else {
                    break
                }
                counts.add(character, after: previous)
                previous = character
                offset += length
                index = line.index(after: index)
            }
            return counts.openQuote
        }
    }

    /// The unescaped quotes counted by `openQuote(in:)`.
    struct QuoteCounts {
        private var double = 0
        private var single = 0
        private var backtick = 0

        mutating func add(_ character: Character, after previous: Character?) {
            guard previous != "\\" else {
                return
            }
            switch character {
            case "\"":
                double += 1
            case "'":
                single += 1
            case "`":
                backtick += 1
            default:
                break
            }
        }

        /// Single quotes count only when there are no double quotes, because apostrophes are common in prose.
        var openQuote: Character? {
            if double % 2 == 1 {
                return "\""
            }
            if double == 0 && single % 2 == 1 {
                return "'"
            }
            if backtick % 2 == 1 {
                return "`"
            }
            return nil
        }
    }

    /// The first position at or after a given one where a test holds, or the end. It is remembered, so a later
    /// question from a position not before the last one reads nothing again while the answer still lies ahead.
    private struct Cursor {
        private var from = Int.max
        private var found = 0

        mutating func first<Item>(from position: Int, in items: [Item], where test: (Item) -> Bool) -> Int {
            if from <= position && position <= found {
                return found
            }
            var index = position
            while index < items.count && !test(items[index]) {
                index += 1
            }
            from = position
            found = index
            return index
        }
    }

    enum NameStrength {
        case none
        /// Names such as `token` and `secret` that also label ordinary program variables.
        case weak
        /// Names such as `password` and `api_key` that almost always label a secret.
        case strong
    }

    private static let strongEndings: [[String]] = [
        ["PASSWORD"], ["PASSWD"], ["PASSPHRASE"], ["APIKEY"], ["API", "KEY"], ["API", "KEYS"],
        ["ACCESS", "KEY"], ["SECRET", "KEY"], ["PRIVATE", "KEY"], ["CLIENT", "SECRET"],
        ["ACCESS", "TOKEN"], ["REFRESH", "TOKEN"], ["AUTH", "TOKEN"], ["AUTHORIZATION"],
        ["ACCOUNT", "KEY"], ["STORAGE", "KEY"], ["SUBSCRIPTION", "KEY"], ["ENCRYPTION", "KEY"],
        ["SIGNING", "KEY"], ["MASTER", "KEY"], ["LICENSE", "KEY"], ["COOKIE"],
        ["COOKIE", "KEY"], ["APP", "KEY"], ["AUTH", "KEY"],
    ]

    private static let weakEndings: [[String]] = [
        ["TOKEN"], ["SECRET"], ["CREDENTIAL"], ["CREDENTIALS"],
    ]

    /// Credential words written without a separator: PGPASSWORD, mypassword, secretkey.
    private static let gluedStrongSuffixes = [
        "PASSWORD", "PASSWD", "APIKEY", "SECRETKEY", "ACCESSKEY", "ACCESSTOKEN", "AUTHTOKEN", "CLIENTSECRET",
    ]

    /// Trailing words that qualify a credential name: DB_PASSWORD_PROD, SECRET_KEY_BASE.
    private static let qualifiers: Set<String> = [
        "PROD", "PRODUCTION", "STAGING", "STAGE", "DEV", "DEVELOPMENT", "TEST", "LIVE", "SANDBOX",
        "LOCAL", "BASE", "BACKUP", "OLD", "NEW", "PRIMARY", "SECONDARY",
    ]

    static func strength(of name: String) -> NameStrength {
        var parts = words(in: name)
        var removed = 0
        while removed < 2, parts.count > 1, let last = parts.last, isQualifier(last) {
            parts.removeLast()
            removed += 1
        }
        if strongEndings.contains(where: { parts.ends(with: $0) }) {
            return .strong
        }
        // Custom HTTP headers such as `x-functions-key` or `X-Vault-Token` carry credentials.
        if parts.count >= 2, parts.first == "X", let last = parts.last, ["KEY", "TOKEN", "SECRET"].contains(last) {
            return .strong
        }
        if let last = parts.last, !last.hasPrefix("NO") {
            // `NOPASSWD` in sudoers is a rule, not a password.
            if gluedStrongSuffixes.contains(where: { last.hasSuffix($0) }) {
                return .strong
            }
        }
        if weakEndings.contains(where: { parts.ends(with: $0) }) {
            return .weak
        }
        // PASS, PWD and PW (DB_PASS, MYSQL_PWD, `pass:`). Weak, because `PWD=/path` and
        // `TEST_PASS = 0` are not passwords; their values do not look generated.
        if let last = parts.last, ["PASS", "PWD", "PW"].contains(last) {
            return .weak
        }
        return .none
    }

    private static func isQualifier(_ word: String) -> Bool {
        if qualifiers.contains(word) || word.allSatisfy(\.isNumber) {
            return true
        }
        return word.count > 1 && word.first == "V" && word.dropFirst().allSatisfy(\.isNumber)
    }

    /// Split `OPENAI_API_KEY`, `stripeSecret`, `DBPassword`, `x-api-key` or `API key` into
    /// upper-case words.
    static func words(in name: String) -> [String] {
        let characters = Array(name)
        var result: [String] = []
        var current = ""
        for (index, character) in characters.enumerated() {
            if "_-. ".contains(character) {
                if !current.isEmpty {
                    result.append(current)
                }
                current = ""
                continue
            }
            let previous: Character? = index > 0 ? characters[index - 1] : nil
            let next: Character? = index + 1 < characters.count ? characters[index + 1] : nil
            // stripeSecret: an upper-case letter after a lower-case letter or digit.
            let startsCamelWord = character.isUppercase
                && (previous?.isLowercase == true || previous?.isNumber == true)
            // DBPassword: the last capital of an acronym that is followed by a word.
            let endsAcronym = character.isUppercase
                && previous?.isUppercase == true
                && next?.isLowercase == true
            if (startsCamelWord || endsAcronym) && !current.isEmpty {
                result.append(current)
                current = ""
            }
            current.append(character)
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result.map { $0.uppercased() }
    }

    // MARK: - Values

    enum ValueKind {
        /// Nothing to hide.
        case empty
        /// Code, a reference, a type, a placeholder or prose rather than a secret value.
        case code
        /// A value that looks generated: long, no spaces, digits or mixed case.
        case literal
        /// A plain value of eight or more characters that is not all capitals.
        case word
        /// Any other plain value, such as a short word or an all-capitals constant.
        case shortWord
    }

    /// Words that start an expression or name a type rather than hold a secret.
    private static let codeWords: Set<String> = [
        "none", "null", "nil", "nullptr", "true", "false", "undefined", "string", "str", "int",
        "number", "bool", "boolean", "data", "any", "optional", "char", "float", "double", "bytes",
        "object", "void", "new", "await", "try", "yield", "typeof", "async", "function", "lambda",
        "make", "self", "this", "var", "let", "const",
    ]

    /// HTTP authorization schemes that precede the credential itself.
    private static let authSchemes: Set<String> = ["bearer", "basic", "token", "digest"]

    static func classify(
        value raw: String,
        separator: String,
        insideString quote: Character?,
        configuration: Bool,
        dataLine: Bool
    ) -> ValueKind {
        if let quote {
            // The separator sits inside a string literal (a label, prompt or message), so
            // the value is the rest of that string: `input("Password: ")`.
            return classifyQuoted(prefix(of: raw, upToUnescaped: quote), interpolating: false, inMessage: true)
        }

        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var separator = separator
        // `let apiKey: String = "…"`: skip the type annotation and classify the assigned value.
        if separator == ":", let assigned = valueAfterTypeAnnotation(value) {
            value = assigned
            separator = "="
        }
        guard let first = value.first else { return .empty }

        // Quoted values, including f"…", r'…', b"…" and C# $"…" strings.
        let characters = Array(value)
        let prefixed = characters.count >= 2 && "fFrRbBuU$@".contains(first) && "\"'`".contains(characters[1])
        if "\"'`".contains(first) || prefixed {
            let quote = prefixed ? characters[1] : first
            let body = String(characters.dropFirst(prefixed ? 2 : 1))
            let interpolating = quote == "`" || (prefixed && "fF$".contains(first))
            let content = prefix(of: body, upToUnescaped: quote)
            let closed = content.count < body.count
            if !closed && !body.contains(where: { $0.isLetter || $0.isNumber }) {
                // A label such as `"Password: "` whose closing quote is the value: `")`.
                return .empty
            }
            return classifyQuoted(content, interpolating: interpolating, inMessage: false)
        }

        // Unquoted values.
        let stops = configuration ? CharacterSet.whitespaces : CharacterSet.whitespaces.union(CharacterSet(charactersIn: ",;)}"))
        var words = value.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        if words.count >= 2, authSchemes.contains(words[0].lowercased()) {
            words.removeFirst()
            value = words.joined(separator: " ")
        }
        let token = String(value.unicodeScalars.prefix { !stops.contains($0) })
        if token.isEmpty {
            return .empty
        }
        if isReference(token, braceSlots: !configuration) || isPlaceholder(token) {
            return .code
        }
        if token.count <= 6 && Int(token) != nil {
            return .code
        }
        // Prose such as `password: The password to validate.`
        if words.count >= 3 && token.allSatisfy(\.isLetter) {
            return .code
        }
        // File paths name where a secret is stored, not the secret.
        if ["/", "~/", "./", "../"].contains(where: { token.hasPrefix($0) }) {
            return .code
        }
        if configuration {
            // `.env` and similar files are not evaluated, so brackets and dots are data.
            return plainKind(token)
        }
        if token.hasPrefix("&") || token.contains(where: { "([{<".contains($0) }) {
            return .code
        }
        if codeWords.contains(token.lowercased()) || isDottedReference(token) {
            return .code
        }
        if isIdentifier(token) {
            // Variable names are rarely 16 or more characters mixing case and digits.
            let generated = token.count >= 16
                && token.contains(where: \.isNumber)
                && token.contains(where: \.isUppercase)
                && token.contains(where: \.isLowercase)
            if generated {
                return .literal
            }
            // A bare word is a variable in code, but data in YAML or an HTTP header line.
            if separator == ":" && dataLine && !isTypeName(token) {
                return plainKind(token)
            }
            return .code
        }
        return plainKind(token)
    }

    /// Whether `classify` gives the same kind for `part` as for the whole unquoted value (`insideString` nil) that
    /// starts with it, or `.code` for both. `part` ends at a grapheme break of the value, in an ASCII character that
    /// is not whitespace;
    /// `noMoreSpaces` says that no space or tab follows `part` in the value. Besides the arguments, `classify` reads
    /// only these, and each is checked here as `classify` computes it:
    /// - the type annotation after `:`. A qualifying `=` before the part's last character is the value's first one
    ///   too. With none, a later `=` would take the whole part into its annotation, so a part that no annotation may
    ///   hold gives nil for the value as well. Otherwise the part is not used.
    /// - the first two characters, which make a quoted value; a quoted value is not cut.
    /// - the words split at spaces and tabs: the first is dropped when it is a scheme word and a second follows. The
    ///   part's words are the value's, the last one perhaps longer. With two or more in the part, the scheme word is
    ///   dropped from both or neither. With one, it is dropped from neither whenever the part is used: a token that a
    ///   stop character ends inside the part has that character in the first word, and a token that starts as code
    ///   or holds a bracket or `&` has a character that is not a letter; a scheme word has neither. With three or more
    ///   words left in the part, or no space or tab after it, both have three or more or neither has.
    /// - the token. When a stop character ends it inside the part, it is the value's token. When it runs to the
    ///   part's end, the part's token starts the value's. A token that starts as a path or a reference makes the kind
    ///   `.code` (`startsAsCode`), and so does, for a name that is not configuration, a token holding a bracket or
    ///   starting with `&` (every check before that one returns `.code` or goes on); the part's token having such a
    ///   start or holding such a bracket means the value's does.
    static func partVerdict(_ part: String, separator: String, configuration: Bool, noMoreSpaces: Bool) -> PartVerdict {
        var value = part.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            return .mayDiffer
        }
        if separator == ":" {
            guard value.last != "=" else {
                return .mayDiffer
            }
            if let assigned = valueAfterTypeAnnotation(value) {
                value = assigned
            } else if mayBeAnnotation(value) {
                return .mayDiffer
            }
        }
        let characters = Array(value)
        guard characters.count >= 2 else {
            return .mayDiffer
        }
        let first = characters[0]
        let prefixed = "fFrRbBuU$@".contains(first) && "\"'`".contains(characters[1])
        if "\"'`".contains(first) || prefixed {
            return .mayDiffer
        }
        var words = value.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        if words.count >= 2, authSchemes.contains(words[0].lowercased()) {
            words.removeFirst()
            value = words.joined(separator: " ")
        }
        let stops = configuration ? CharacterSet.whitespaces : unquotedTokenStops
        let scalars = value.unicodeScalars
        let tokenScalars = scalars.prefix { !stops.contains($0) }
        let token = String(tokenScalars)
        if !token.isEmpty && startsAsCode(token) {
            return .code
        }
        if !configuration && !token.isEmpty
            && (token.hasPrefix("&") || token.contains(where: { "([{<".contains($0) })) {
            return .code
        }
        guard tokenScalars.count < scalars.count else {
            return .mayDiffer
        }
        let sameProse = token.isEmpty || words.count >= 3 || noMoreSpaces || !token.allSatisfy(\.isLetter)
        return sameProse ? .sameKind : .mayDiffer
    }

    /// `partVerdict` for a value whose separator is inside a string opened with `quote`, which `classify` reads as
    /// `classifyQuoted(prefix(of: value, upToUnescaped: quote), interpolating: false, inMessage: true)`. The part's
    /// characters are the value's first ones, so a closing quote inside the part ends the same text for both. Without
    /// one, the value's text starts with the part's: with three or more words split at spaces in the part, the value's
    /// text has them too, cannot be a scheme word, and is a message, which `classifyQuoted` calls `.code` (every check
    /// before that one returns `.code`); and a part that is a reference (`holdsReference`) makes the value's text one.
    /// For a weak name, which labels a credential only when the text is generated (`.literal`) or a configuration
    /// value's long word (`.word`), whitespace other than a space in the part is whitespace in the value's text too,
    /// after any scheme word is dropped (a scheme word has none), so `plainKind` calls it neither.
    static func quotedPartVerdict(_ part: String, quote: Character, weak: Bool) -> PartVerdict {
        let content = prefix(of: part, upToUnescaped: quote)
        if content.count < part.count {
            return .sameKind
        }
        let trimmed = content.trimmingCharacters(in: .whitespaces)
        if trimmed.split(separator: " ").count >= 3 || holdsReference(trimmed) {
            return .code
        }
        if weak && trimmed.contains(where: { $0.isWhitespace && $0 != " " }) {
            return .notCredential
        }
        return .mayDiffer
    }

    /// The checks of `isReference` that more text after `text` cannot undo: the pieces it looks for anywhere, and its
    /// first two characters. A scheme word that `classifyQuoted` drops first holds none of them, so a text that
    /// starts with `text` is a reference too, and `classifyQuoted` calls it `.code`.
    private static func holdsReference(_ text: String) -> Bool {
        let pieces = ["${", "$(", "{{", "\\(", "{}"]
        if pieces.contains(where: { text.contains($0) }) {
            return true
        }
        if text.range(of: #"\{\d+\}"#, options: .regularExpression) != nil
            || text.range(of: #"\{[A-Za-z_][A-Za-z0-9_]*\}"#, options: .regularExpression) != nil {
            return true
        }
        guard let first = text.first, text.count >= 2 else {
            return false
        }
        let second = text[text.index(after: text.startIndex)]
        switch first {
        case "$", "@", ":":
            return second.isLetter || second.isNumber || second == "_"
        case "%":
            return second.isLetter || second == "("
        default:
            return false
        }
    }

    /// Whether `classify` calls a token code from its first characters alone: a path (`/`, `~/`, `./`, `../`) or a
    /// reference (`$x`, `@x`, `:x`, `%s`, `%(`), read as `classify` and `isReference` read them. Every check before
    /// these returns `.code` or goes on, so the rest of the token does not matter, and a token that starts with the
    /// part's token has the same first characters.
    private static func startsAsCode(_ token: String) -> Bool {
        if ["/", "~/", "./", "../"].contains(where: { token.hasPrefix($0) }) {
            return true
        }
        guard let first = token.first, token.count >= 2 else {
            return false
        }
        let second = token[token.index(after: token.startIndex)]
        switch first {
        case "$", "@", ":":
            return second.isLetter || second.isNumber || second == "_"
        case "%":
            return second.isLetter || second == "("
        default:
            return false
        }
    }

    /// What `partVerdict` found about classifying the start of a value instead of all of it.
    enum PartVerdict {
        /// The kind may differ.
        case mayDiffer
        /// The name is weak, and the whole value is not a credential whatever its kind.
        case notCredential
        /// The kind of the whole value is `.code`.
        case code
        /// `classify` gives the same kind for the part as for the whole value.
        case sameKind
    }

    /// `classify`'s stops for the token of a name that is not configuration.
    private static let unquotedTokenStops = CharacterSet.whitespaces.union(CharacterSet(charactersIn: ",;)}"))

    /// The characters that `valueAfterTypeAnnotation` allows in an annotation, and those it may start with.
    private static let annotationCharacters = CharacterSet.alphanumerics
        .union(CharacterSet(charactersIn: "_.<>[]?&!, "))
    private static let annotationHeads = CharacterSet.letters.union(CharacterSet(charactersIn: "_&"))

    /// Whether `valueAfterTypeAnnotation` could take `text`, and any text after it, as a type annotation: its first
    /// character may start one and every character may be in one.
    private static func mayBeAnnotation(_ text: String) -> Bool {
        let annotation = text.trimmingCharacters(in: .whitespaces)
        guard let head = annotation.unicodeScalars.first, annotationHeads.contains(head) else {
            return false
        }
        return annotation.unicodeScalars.allSatisfy(annotationCharacters.contains)
    }

    private static func classifyQuoted(_ text: String, interpolating: Bool, inMessage: Bool) -> ValueKind {
        var content = text.trimmingCharacters(in: .whitespaces)
        if content.isEmpty {
            return .empty
        }
        // `"Bearer " + token`: the literal is only the scheme; the credential is a variable.
        if authSchemes.contains(content.lowercased()) {
            return .code
        }
        let words = content.split(separator: " ").map(String.init)
        if words.count >= 2, authSchemes.contains(words[0].lowercased()) {
            content = words.dropFirst().joined(separator: " ")
        }
        if isReference(content) || isPlaceholder(content) {
            return .code
        }
        if interpolating && content.contains("{") {
            return .code
        }
        // Messages such as `"password: must contain a digit"` describe rules, not values.
        if inMessage && words.count >= 3 {
            return .code
        }
        return plainKind(content)
    }

    private static func plainKind(_ text: String) -> ValueKind {
        if looksGenerated(text) {
            return .literal
        }
        let isLong = text.count >= 8 && !text.contains(where: \.isWhitespace)
        let isAllCapitals = !text.contains(where: \.isLowercase)
        return isLong && !isAllCapitals ? .word : .shortWord
    }

    /// Eight or more characters without spaces, containing a letter and either a digit or
    /// both upper and lower case. Lower-case words joined by hyphens (`same-origin`) are not
    /// generated.
    private static func looksGenerated(_ text: String) -> Bool {
        guard text.count >= 8, !text.contains(where: \.isWhitespace) else { return false }
        let hasLetter = text.contains(where: \.isLetter)
        let hasDigit = text.contains(where: \.isNumber)
        let mixedCase = text.contains(where: \.isLowercase) && text.contains(where: \.isUppercase)
        return hasLetter && (hasDigit || mixedCase)
    }

    /// Shell, template, SQL and format-string references: `$TOKEN`, `${KEY}`, `%s`, `?`,
    /// `:name`, `{}`, `{0}`.
    private static func isReference(_ text: String, braceSlots: Bool = true) -> Bool {
        if text == "?" || text.contains("${") || text.contains("$(") || text.contains("{{") || text.contains("\\(") {
            return true
        }
        // Format and template slots: `{}`, `{0}`, `{token}`.
        if text.contains("{}") || text.range(of: #"\{\d+\}"#, options: .regularExpression) != nil {
            return true
        }
        if braceSlots && text.range(of: #"\{[A-Za-z_][A-Za-z0-9_]*\}"#, options: .regularExpression) != nil {
            return true
        }
        guard let first = text.first, text.count >= 2 else { return false }
        let second = text[text.index(after: text.startIndex)]
        switch first {
        case "$", "@", ":":
            return second.isLetter || second.isNumber || second == "_"
        case "%":
            return second.isLetter || second == "("
        default:
            return false
        }
    }

    /// Whole values, in lower case, that are placeholders, and documentation stand-ins such as `Bearer TOKEN`, `jwt`.
    /// (`ACCESS_TOKEN` and `MY_API_KEY_123` are found by the pattern below.)
    private static let placeholderWords: Set<String> = [
        "changeme", "change_me", "change-me", "placeholder", "todo", "[redacted]",
        "token", "jwt", "apikey", "api_key", "accesstoken", "access_token",
    ]

    /// Values that tell the reader what to fill in: `<your-key>`, `changeme`, `xxx`, `sk-...`.
    private static func isPlaceholder(_ text: String) -> Bool {
        let lower = text.lowercased()
        if text.hasPrefix("<") && text.hasSuffix(">") {
            return true
        }
        if lower.contains("...") || lower.contains("…") {
            return true
        }
        if text.count >= 3 && (lower.allSatisfy { $0 == "x" } || text.allSatisfy { $0 == "*" }) {
            return true
        }
        if placeholderWords.contains(lower) {
            return true
        }
        // Only capitals, digits and `_`, with one of the words in it. The pattern it replaces,
        // `^(?:MY_|YOUR_)?[A-Z0-9_]*(?:TOKEN|KEY|SECRET|JWT|PASSWORD)[A-Z0-9_]*$`, says the same, but it read
        // the rest of the text again for every word it found: `PASSWORD=` before 12,000 characters of
        // `KEYKEY…!` took about 2 s.
        let upperSnake = text.range(of: #"^(?=[A-Z0-9_]*+$)[A-Z0-9_]*?(?:TOKEN|KEY|SECRET|JWT|PASSWORD)"#,
                                    options: .regularExpression) != nil
        if upperSnake {
            return true
        }
        if lower.hasPrefix("your") {
            let rest = lower.dropFirst(4)
            return rest.isEmpty || "-_ <".contains(rest.first!)
        }
        return false
    }

    private static func isIdentifier(_ text: String) -> Bool {
        guard let first = text.first, first.isLetter || first == "_" else { return false }
        return text.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
    }

    /// `SecretStr`, `Password`: a capitalised identifier used as a type.
    private static func isTypeName(_ text: String) -> Bool {
        guard let first = text.first, first.isUppercase else { return false }
        return text.contains(where: \.isLowercase) && text.allSatisfy { $0.isLetter || $0.isNumber }
    }

    /// `process.env.GITHUB_TOKEN`, `config.password`, `session?.accessToken`.
    private static func isDottedReference(_ token: String) -> Bool {
        let cleaned = token.filter { $0 != "?" && $0 != "!" }
        let parts = cleaned.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 2 else { return false }
        return parts.allSatisfy { part in
            guard let head = part.first, head.isLetter || head == "_" || head == "$" else { return false }
            return part.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "$" }
        }
    }

    /// For `String = "…"` after a `:`, the text after the `=`. Nil when there is no
    /// type annotation followed by an assignment. The `=` must follow a space, so that
    /// data such as `Cookie: sessionid=…` is not mistaken for an annotation.
    private static func valueAfterTypeAnnotation(_ value: String) -> String? {
        let characters = Array(value)
        for index in characters.indices where characters[index] == "=" {
            let next: Character? = index + 1 < characters.count ? characters[index + 1] : nil
            let previous: Character? = index > 0 ? characters[index - 1] : nil
            if next == "=" || next == ">" || previous != " " {
                continue
            }
            let annotation = String(characters[..<index]).trimmingCharacters(in: .whitespaces)
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_.<>[]?&!, "))
            guard let head = annotation.unicodeScalars.first,
                  CharacterSet.letters.union(CharacterSet(charactersIn: "_&")).contains(head),
                  annotation.unicodeScalars.allSatisfy(allowed.contains) else {
                return nil
            }
            return String(characters[(index + 1)...]).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    // MARK: - Text helpers

    /// The quote character of a string literal that is still open at the end of `text`.
    /// Escaped quotes (`\"`) are ignored. Single quotes count only when there are no
    /// double quotes, because apostrophes are common in prose.
    static func openQuote(in text: String) -> Character? {
        var counts = QuoteCounts()
        var previous: Character?
        for character in text {
            counts.add(character, after: previous)
            previous = character
        }
        return counts.openQuote
    }

    /// `text` up to the first `quote` that is not escaped with a backslash.
    private static func prefix(of text: String, upToUnescaped quote: Character) -> String {
        var result = ""
        var previous: Character?
        for character in text {
            if character == quote && previous != "\\" {
                break
            }
            result.append(character)
            previous = character
        }
        return result
    }

    private static func merged(_ ranges: [NSRange]) -> [NSRange] {
        var result: [NSRange] = []
        for range in ranges.sorted(by: { $0.location < $1.location }) {
            if let last = result.last, range.location <= NSMaxRange(last) {
                let upper = max(NSMaxRange(last), NSMaxRange(range))
                result[result.count - 1] = NSRange(location: last.location, length: upper - last.location)
            } else {
                result.append(range)
            }
        }
        return result
    }
}

private extension Array where Element == String {
    func ends(with suffix: [String]) -> Bool {
        count >= suffix.count && Array(self[(count - suffix.count)...]) == suffix
    }
}
