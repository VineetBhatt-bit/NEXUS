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
                if range.location != NSNotFound && range.length > 0 {
                    ranges.append(range)
                }
            }
        }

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

        init(_ pattern: String, hiding group: Int = 0) {
            expression = try! NSRegularExpression(pattern: pattern)
            self.group = group
        }
    }

    /// Formats that are sensitive wherever they appear.
    private static let patterns: [Pattern] = [
        // PEM private key blocks, including blocks cut off at the end of the region.
        Pattern(#"(?is)-{2,}\s*BEGIN\s+[A-Z ]*PRIVATE\s+KEY\s*-{2,}.*?(?:-{2,}\s*END\s+[A-Z ]*PRIVATE\s+KEY\s*-{2,}|\z)"#),
        // HTTP bearer credentials.
        Pattern(#"(?i)\bBearer\s+[A-Za-z0-9._~+/-]+=*"#),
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
        // Email addresses, tolerating OCR spaces around the @.
        Pattern(#"[A-Za-z0-9._%+\-]+\s*@\s*[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#),
        // Long digit runs such as phone or card numbers.
        Pattern(#"(?<!\d)(?:\+?\d[ ()\-]*){10,19}(?!\d)"#),
    ]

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
        if isReference(token) || isPlaceholder(token) {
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
    private static func isReference(_ text: String) -> Bool {
        if text == "?" || text.contains("${") || text.contains("$(") || text.contains("{{") || text.contains("\\(") {
            return true
        }
        if text.contains("{}") || text.range(of: #"\{\d+\}"#, options: .regularExpression) != nil {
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
