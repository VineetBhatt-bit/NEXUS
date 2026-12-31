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
    static func sensitiveRanges(in text: String) -> [NSRange] {
        let nsText = text as NSString
        let whole = NSRange(location: 0, length: nsText.length)
        var ranges: [NSRange] = []

        for pattern in patterns {
            for match in pattern.expression.matches(in: text, range: whole) {
                let range = match.range(at: pattern.group)
                guard range.location != NSNotFound && range.length > 0 else { continue }
                if let accept = pattern.accept, !accept(nsText.substring(with: range)) {
                    continue
                }
                if pattern.skipOnExampleLines && isExampleLine(containing: range, in: nsText) {
                    continue
                }
                ranges.append(range)
            }
        }
        ranges += keyBlockRanges(in: text, nsText, whole)

        for match in assignment.matches(in: text, range: whole) {
            let line = lineRange(containing: match.range, in: nsText)
            let nameRange = match.range(at: 1)
            let separatorRange = match.range(at: 2)
            let candidate = Assignment(
                name: nsText.substring(with: nameRange),
                separator: nsText.substring(with: separatorRange),
                value: nsText.substring(with: match.range(at: 3)),
                beforeName: nsText.substring(with: NSRange(location: line.location, length: nameRange.location - line.location)),
                beforeSeparator: nsText.substring(with: NSRange(location: line.location, length: separatorRange.location - line.location))
            )
            if candidate.isCredential {
                ranges.append(line)
            }
        }

        // `ENV DB_PASSWORD value`, `WITH PASSWORD 'value'`, `Your API key is value`:
        // hide only the value, and only when it looks generated.
        for match in spacedAssignment.matches(in: text, range: whole) {
            let line = lineRange(containing: match.range, in: nsText)
            let nameRange = match.range(at: 1)
            let valueRange = match.range(at: 3)
            let name = nsText.substring(with: nameRange)
            let before = nsText.substring(with: NSRange(location: line.location, length: nameRange.location - line.location))
            let previousWord = String(before.reversed().drop(while: { $0 == " " || $0 == "\t" }).prefix(while: \.isLetter).reversed())
            let isStrong = strength(of: name) == .strong
                || (!previousWord.isEmpty && strength(of: previousWord + " " + name) == .strong)
            if isStrong && isGeneratedSecret(nsText.substring(with: valueRange)) {
                ranges.append(valueRange)
            }
        }

        // `setenv("API_KEY", "value")`, `getenv("DB_PASSWORD", "value")`,
        // `add_argument("--token", default="value")`: hide only the value.
        for match in pairedArguments.matches(in: text, range: whole) {
            let name = nsText.substring(with: match.range(at: 2))
            let valueRange = match.range(at: 4)
            if strength(of: name) != .none && isGeneratedSecret(nsText.substring(with: valueRange)) {
                ranges.append(valueRange)
            }
        }

        // `Server=db;User Id=app;Password=value;`: hide only the value, whatever its shape, when
        // the line also names another connection-string key. Each line is searched once.
        var linesWithKeyword: [Int: Bool] = [:]
        for match in connectionPassword.matches(in: text, range: whole) {
            let valueRange = match.range(at: 1)
            let line = lineRange(containing: match.range, in: nsText)
            guard isConnectionStringPassword(match.range, value: valueRange, line: line, in: nsText) else {
                continue
            }
            let hasKeyword = linesWithKeyword[line.location]
                ?? (connectionKeyword.firstMatch(in: text, range: line) != nil)
            linesWithKeyword[line.location] = hasKeyword
            if hasKeyword {
                ranges.append(valueRange)
            }
        }
        return merged(ranges)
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
        // PEM private key blocks, including blocks cut off at the end of the region.
        Pattern(#"(?is)-{2,}\s*BEGIN\s+[A-Z ]*PRIVATE\s+KEY\s*-{2,}.*?(?:-{2,}\s*END\s+[A-Z ]*PRIVATE\s+KEY\s*-{2,}|\z)"#),
        // HTTP bearer credentials. Only a value that looks generated is hidden, so prose such
        // as "Bearer tokens are…" stays readable (CAP-18). Never crosses a line break.
        Pattern(#"(?i)\bBearer[ \t]+([A-Za-z0-9._~+/|%-]+=*)"#, hiding: 1, accept: ScreenPrivacy.isBearerCredential),
        // Bearer values of 16 or more lower-case letters, or of 4 or more digits. A shorter
        // lower-case value stays, because prose puts words such as "scheme" after "Bearer".
        Pattern(#"(?i)\bBearer[ \t]+((?-i:[a-z]{16,})|[0-9]{4,})(?![A-Za-z0-9_~+/|%=-]|\.[A-Za-z0-9])"#,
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
        // The password in URL user info: postgres://user:PASSWORD@host.
        Pattern(#"(?i)\b[a-z][a-z0-9+.-]*://[^\s:/@]*:([^\s/@]+)@"#, hiding: 1),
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
        Pattern(#"(?<![A-Za-z0-9._%+\-])(?<!://)(?<!\[)(?<!(?:ssh|scp|sftp|mosh|rsync) )(?!git@)[A-Za-z0-9_][A-Za-z0-9._%+\-]*[ \t]{0,2}@[ \t]{0,2}[A-Za-z0-9](?:[A-Za-z0-9\-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9\-]*[A-Za-z0-9])?)*\.[A-Za-z]{2,}(?![A-Za-z0-9_(]|:[\w.~\-]*/|\.[A-Za-z0-9])"#,
                accept: ScreenPrivacy.isEmailAddress, skipOnExampleLines: true),
        // The password in an `email:password` line.
        Pattern(#"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}:([^\s/:@]{4,})(?=[\s,;]|$)"#,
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
    /// the label, and up to three stray symbols that OCR may add (`|`).
    private static let keyBlockBegin = try! NSRegularExpression(
        pattern: #"(?im)(?<![A-Za-z0-9])BEGIN[ \t]+"# + keyLabel + #"[ \t]*(?:"# + armourDash + #"[ \t]*)*"#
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

    /// One of the eight lines after the BEGIN line is key material: only base64 characters and
    /// spaces OCR may add, with a run of 32 or more that has a digit or both cases. Key lines hold
    /// 64 or 70. A hexadecimal run is a hash such as a commit ID, not key material.
    private static func hasKeyBody(_ afterBegin: String) -> Bool {
        let pieces = afterBegin.split(separator: "\n", maxSplits: 9, omittingEmptySubsequences: false)
        let lines = pieces.dropFirst().prefix(8)
        return lines.contains { line in
            let isSpace: (Character) -> Bool = { $0 == " " || $0 == "\t" || $0 == "\r" }
            let base64 = line.allSatisfy { character in
                isSpace(character) || (character.isASCII && (character.isLetter || character.isNumber))
                    || "+/=".contains(character)
            }
            guard base64, let run = line.split(whereSeparator: isSpace).max(by: { $0.count < $1.count }) else {
                return false
            }
            let mixed = run.contains(where: \.isNumber)
                || (run.contains(where: \.isLowercase) && run.contains(where: \.isUppercase))
            return run.count >= 32 && mixed && !run.allSatisfy(\.isHexDigit)
        }
    }

    private static func isExampleLine(containing range: NSRange, in text: NSString) -> Bool {
        let line = lineRange(containing: range, in: text)
        let start = text.substring(with: line).trimmingCharacters(in: .whitespaces).lowercased()
        return exampleLinePrefixes.contains { start.hasPrefix($0) }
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
    private static func isCamelCaseName(_ text: String) -> Bool {
        guard !text.contains(where: { "._~+/=|%-".contains($0) }) else { return false }
        let digitRuns = text.split(whereSeparator: { !$0.isNumber }).count
        guard digitRuns < 2 else { return false }
        return text.range(of: #"^(?:[A-Z]+[a-z]{2,}|[A-Z]{2,}|\d+)+$"#, options: .regularExpression) != nil
    }

    // MARK: - Credential assignments

    /// Candidate `name = value`, `name: value`, `name := value` and `name => value` pairs.
    /// Group 1 is the name, optionally preceded by one word ("API key"). Group 2 is the
    /// separator. Group 3 is the rest of the line, captured in a lookahead so that every
    /// pair on a line is seen. A quote or `]` may follow the name: `"apiKey":`, `['KEY'] =`.
    private static let assignment = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z0-9_])((?:[A-Za-z]+ )?[A-Za-z_][A-Za-z0-9_.-]*)(?:\\?["'`])?\]?[ \t]*(?<![=!<>])(:=|=>|[:=](?!=))(?=[ \t]*([^\n]*))"#
    )

    /// A word followed by a value with only spaces between them, optionally joined by
    /// "by", "is" or "are". Group 1 is the word; group 3 the value, inside a lookahead.
    private static let spacedAssignment = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z0-9_])([A-Za-z_][A-Za-z0-9_.-]*)(?=[ \t]+(?:(?:[Bb][Yy]|[Ii][Ss]|[Aa][Rr][Ee])[ \t]+)?(['"]?)([^\s'"]+)\2)"#
    )

    /// A quoted name followed by a quoted value in an argument list. Group 2 is the name;
    /// group 4 the value. An optional keyword (`default=`) may precede the value.
    private static let pairedArguments = try! NSRegularExpression(
        pattern: #"(["'])(-{0,2}[A-Za-z_][A-Za-z0-9_.-]*)\1[ \t]*,[ \t]*(?:[A-Za-z_]+[ \t]*=[ \t]*)?(["'])([^"'\n]+)\3"#
    )

    /// `Password=` or `Pwd=` in any case, then a value up to `;`, whitespace or a quote, or an
    /// ODBC `{…}` value. Group 1 is the value.
    private static let connectionPassword = try! NSRegularExpression(
        pattern: #"(?i)(?<![A-Za-z0-9_.$-])(?:password|pwd)=(\{[^}\n]*\}|[^;\s"'`{][^;\s"'`]*)"#
    )

    /// Another connection-string keyword followed by `=`.
    private static let connectionKeyword = try! NSRegularExpression(
        pattern: #"(?i)(?<![A-Za-z0-9_.$-])(?:server|data source|host|database|initial catalog|user ?id|uid|"#
            + #"user ?name|user|driver|dsn|provider|port|dbname)="#
    )

    /// A password pair that may belong to a connection string: joined to the rest by `;`, and
    /// holding a value rather than a reference, placeholder, path or call. Code such as
    /// `connect(user=user, password=password)` joins pairs with commas instead. The caller also
    /// requires another connection-string keyword on the line.
    private static func isConnectionStringPassword(_ pair: NSRange, value: NSRange, line: NSRange,
                                                   in text: NSString) -> Bool {
        var previous = pair.location - 1
        while previous >= line.location && [0x20, 0x09].contains(text.character(at: previous)) {
            previous -= 1
        }
        let followsSemicolon = previous >= line.location && text.character(at: previous) == 0x3B
        let end = NSMaxRange(value)
        let followedBySemicolon = end < NSMaxRange(line) && text.character(at: end) == 0x3B
        guard followsSemicolon || followedBySemicolon else {
            return false
        }
        let candidate = text.substring(with: value)
        if isPlaceholder(candidate) || isReference(candidate) || candidate.hasPrefix("<") {
            return false
        }
        // `Password=myPassword;` is the documentation's stand-in.
        if ["mypassword", "yourpassword"].contains(candidate.lowercased()) {
            return false
        }
        // `user=u;password=getPassword();` is code: the value is a call.
        if candidate.range(of: #"^[A-Za-z_$][A-Za-z0-9_$.]*\(.*\)$"#, options: .regularExpression) != nil {
            return false
        }
        return !["/", "~/", "./", "../"].contains(where: { candidate.hasPrefix($0) })
    }

    /// Coding-problem examples quote their inputs; those are test data, not secrets.
    private static let exampleLinePrefixes = ["input:", "output:", "example", "explanation:"]

    /// One `name <separator> value` candidate and the line text around it.
    struct Assignment {
        let name: String
        let separator: String
        let value: String
        /// Line text before the name.
        let beforeName: String
        /// Line text before the separator.
        let beforeSeparator: String

        var isCredential: Bool {
            let lineStart = beforeName.trimmingCharacters(in: .whitespaces).lowercased()
            if exampleLinePrefixes.contains(where: { lineStart.hasPrefix($0) }) {
                return false
            }
            let strength = ScreenPrivacy.strength(of: name)
            guard strength != .none else { return false }

            let kind = ScreenPrivacy.classify(
                value: value,
                separator: separator,
                insideString: ScreenPrivacy.openQuote(in: beforeSeparator),
                configuration: isConfiguration,
                dataLine: isDataLine
            )
            switch strength {
            case .strong:
                return kind == .literal || kind == .word || kind == .shortWord
            case .weak:
                if kind == .literal {
                    return true
                }
                // Configuration such as JWT_SECRET=mysupersecret: a long plain value is data.
                return kind == .word && isConfiguration && ScreenPrivacy.words(in: name).count >= 2
            case .none:
                return false
            }
        }

        /// Upper-case names such as `DB_PASSWORD` are configuration, not program variables.
        private var isConfiguration: Bool {
            let identifier = name.split(separator: " ").last.map(String.init) ?? name
            return identifier.contains(where: \.isLetter)
                && identifier.allSatisfy { $0.isUppercase || $0.isNumber || $0 == "_" }
        }

        /// The name starts its line, as in YAML, `.env` files and HTTP headers.
        private var isDataLine: Bool {
            beforeName.trimmingCharacters(in: CharacterSet(charactersIn: " \t-\"'")).isEmpty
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
        if ["changeme", "change_me", "change-me", "placeholder", "todo", "[redacted]"].contains(lower) {
            return true
        }
        // Documentation stand-ins: `Bearer TOKEN`, `ACCESS_TOKEN`, `MY_API_KEY_123`, `jwt`.
        if ["token", "jwt", "apikey", "api_key", "accesstoken", "access_token"].contains(lower) {
            return true
        }
        let upperSnake = text.range(of: #"^(?:MY_|YOUR_)?[A-Z0-9_]*(?:TOKEN|KEY|SECRET|JWT|PASSWORD)[A-Z0-9_]*$"#,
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
        var counts: [Character: Int] = [:]
        var previous: Character?
        for character in text {
            if "\"'`".contains(character) && previous != "\\" {
                counts[character, default: 0] += 1
            }
            previous = character
        }
        let doubles = counts["\"", default: 0]
        if doubles % 2 == 1 {
            return "\""
        }
        if doubles == 0 && counts["'", default: 0] % 2 == 1 {
            return "'"
        }
        if counts["`", default: 0] % 2 == 1 {
            return "`"
        }
        return nil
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

    /// The line containing `range`, without its line terminator.
    private static func lineRange(containing range: NSRange, in text: NSString) -> NSRange {
        var start = 0
        var end = 0
        var contentsEnd = 0
        text.getLineStart(&start, end: &end, contentsEnd: &contentsEnd, for: range)
        return NSRange(location: start, length: contentsEnd - start)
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
