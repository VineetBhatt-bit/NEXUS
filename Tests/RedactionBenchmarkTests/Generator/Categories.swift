// Copyright (c) 2026 Vineet Bhatt
// The redaction benchmark's categories, as Appendix A of benchmarks/redaction/PROTOCOL.md lists them.
// CategoryRegistryTests reads PROTOCOL.md and checks these lists against it, so the two cannot drift apart.

/// The kind of an Appendix A category, which decides what spans its templates hold.
enum CategoryKind: Equatable {
    case covered
    case knownGap
    case ordinary
    case policy
}

/// The category IDs a template may name (TEMPLATE_FORMAT.md, "Fields").
enum Categories {
    static let covered: [String] = [
        "TOK-GITHUB-CLASSIC", "TOK-GITHUB-FINE", "TOK-OPENAI", "TOK-ANTHROPIC", "TOK-AWS-AKID", "TOK-SLACK",
        "TOK-STRIPE", "TOK-GROQ", "TOK-HUGGINGFACE", "TOK-GITLAB", "TOK-GOOGLE-API", "TOK-NPM", "TOK-PYPI",
        "TOK-SENDGRID", "TOK-VAULT", "TOK-GOOGLE-OAUTH-ACCESS", "TOK-GOOGLE-OAUTH-SECRET", "TOK-TELEGRAM-BOT",
        "TOK-JWT", "TOK-BEARER", "WEBHOOK-SLACK", "WEBHOOK-DISCORD", "PEM-PRIVATE", "PEM-PRIVATE-CUT",
        "CRED-URL-PASSWORD", "CRED-FLAG-USER", "CRED-FLAG", "CRED-QUERY", "CRED-SQL-IDENTIFIED-BY",
        "CRED-EMAIL-PASSWORD", "CRED-SPACED", "CRED-PAIRED-ARG", "ASSIGN-ENV-STRONG", "ASSIGN-ENV-WEAK",
        "ASSIGN-YAML-STRONG", "ASSIGN-YAML-WEAK", "ASSIGN-JSON-STRONG", "ASSIGN-JSON-WEAK", "ASSIGN-CODE-STRONG",
        "ASSIGN-CODE-WEAK", "ASSIGN-CODE-TYPED", "ASSIGN-CODE-UNQUOTED", "ASSIGN-HEADER", "ASSIGN-NAME-FORMS",
        "ASSIGN-STRONG-WORD", "ASSIGN-SUBSCRIPT", "ASSIGN-JSON-ESCAPED", "ASSIGN-IN-STRING", "PII-EMAIL",
        "PII-UPI-MOBILE", "PII-WHATSAPP-LINK", "PII-CARD-4X4", "PII-CARD-4-6-X", "PII-CARD-PLAIN",
        "PII-CARD-LABELLED", "PII-PHONE-INTL", "PII-PHONE-NANP", "PII-PHONE-IN-PREFIXED", "PII-PHONE-NATIONAL-0",
        "PII-PHONE-INTL-00", "PII-PHONE-FR", "PII-PHONE-IN-BARE10", "PII-PHONE-LABEL-EN", "PII-PHONE-LABEL-DE",
        "PII-PHONE-LABEL-ZH", "PII-AADHAAR", "PII-AADHAAR-LABELLED", "PII-IBAN", "PII-BANK-ACCOUNT",
        "PII-ACCOUNT-NO", "PII-UAN",
    ]

    static let knownGap: [String] = [
        "GAP-TWO-LINE-K8S", "GAP-TWO-LINE-PLIST", "GAP-OCR-DIGIT-NAME", "GAP-OCR-SPLIT-NAME", "GAP-LABEL-HI",
        "GAP-LABEL-DE", "GAP-LABEL-ES", "GAP-LABEL-FR", "GAP-LABEL-PT", "GAP-LABEL-ZH", "GAP-LABEL-JA",
        "GAP-LABEL-RU", "GAP-PHONE-LABEL-HI", "GAP-PHONE-LABEL-DE", "GAP-PHONE-LABEL-ES", "GAP-PHONE-LABEL-FR",
        "GAP-PHONE-LABEL-PT", "GAP-PHONE-LABEL-JA", "GAP-PHONE-LABEL-RU", "GAP-POSITIONAL",
        "GAP-CONNSTRING-PASSWORD", "GAP-XML-ELEMENT", "GAP-PEM-PGP", "GAP-PEM-NODASH", "GAP-WEAK-PLAINWORD",
        "GAP-PHONE-NANP-BARE", "GAP-PHONE-IN-55", "GAP-ID-PAN", "GAP-ID-SSN", "GAP-ID-PASSPORT",
        "GAP-EMAIL-OBFUSCATED", "GAP-BEARER-PLAIN", "GAP-EMAIL-MIXED-CASE", "GAP-TOK-SLACK-OTHER",
        "GAP-TOK-TELEGRAM-BARE", "GAP-JWT-UNSECURED", "GAP-JWE", "GAP-WEBHOOK-DISCORD-VERSIONED",
        "GAP-WEBHOOK-SLACK-WORKFLOW", "GAP-URL-PASSWORD-RAW", "GAP-FLAG-ATTACHED", "GAP-QUERY-NAMES",
        "GAP-QUERY-FRAGMENT", "GAP-ASSIGN-EXAMPLE-LINE", "GAP-ASSIGN-TRIPLE-QUOTED",
        "GAP-ASSIGN-REFERENCE-LOOKALIKE", "GAP-ASSIGN-SHORT-NUMERIC", "GAP-ASSIGN-UNQUOTED-PASSPHRASE",
        "GAP-DATALINE-CAPITALISED", "GAP-ASSIGN-IDENT-VALUE", "GAP-EMAIL-UNLISTED-ENDING", "GAP-PHONE-NANP-SPACED",
        "GAP-PHONE-INTL-DOTS", "GAP-AADHAAR-UNGROUPED", "GAP-UPI-NAMED", "GAP-CARD-19-GROUPED",
    ]

    static let ordinary: [String] = [
        "ORD-CONSTANT", "ORD-CONSTRAINT", "ORD-SAMPLE-IO", "ORD-TIMESTAMP", "ORD-DECIMAL", "ORD-ID",
        "ORD-PY-MATMUL", "ORD-DECORATOR", "ORD-GIT-REMOTE", "ORD-SSH-TARGET", "ORD-BEARER-PROSE",
        "ORD-PASSTHROUGH", "ORD-CRED-REFERENCE", "ORD-CRED-PLACEHOLDER", "ORD-CRED-PROMPT", "ORD-CRED-TYPEDECL",
        "ORD-CRED-NULL", "ORD-CRED-PATH", "ORD-CRED-DOC-PROSE", "ORD-SUDOERS", "ORD-WEAK-CONSTANT", "ORD-CARD-ROW",
        "ORD-YEAR-ROW",
    ]

    static let policy: [String] = [
        "POL-EXAMPLE-EMAIL", "POL-EXAMPLE-PHONE", "POL-CARD-ROW-LIKE",
    ]

    /// The category a held-out secret that fits no listed category uses.
    static let other = "OTHER"

    /// The project-source fixture's category, which has no templates.
    static let projectSource = "SRC-FIXTURE"

    /// Appendix A's OTHER shapes. They are not template categories; an OTHER template's `shape` may start with one.
    static let otherShapes: [String] = [
        "OTHER-NAME-UNLISTED",
        "OTHER-SPACED-PLAIN",
        "OTHER-BEARER-SHORT",
        "OTHER-AWS-SECRET-KEY",
        "OTHER-PROVIDER-UNLISTED",
        "OTHER-CARD-CVV"
    ]

    private static let kinds: [String: CategoryKind] = {
        var table: [String: CategoryKind] = [:]
        for id in covered {
            table[id] = .covered
        }
        for id in knownGap {
            table[id] = .knownGap
        }
        for id in ordinary {
            table[id] = .ordinary
        }
        for id in policy {
            table[id] = .policy
        }
        return table
    }()

    /// The kind of a listed category, or nil for anything else, `OTHER` included.
    static func kind(of id: String) -> CategoryKind? {
        // Every listed ID is ASCII. A non-ASCII ID can still equal one under Swift's canonical equivalence
        // (U+212A KELVIN SIGN equals K), and the format compares scalars, so it is rejected before the lookup.
        guard id.unicodeScalars.allSatisfy(\.isASCII) else {
            return nil
        }
        return kinds[id]
    }

    /// True for the TOK-, WEBHOOK- and PEM- categories that Appendix A scores in a bare and an assigned row.
    static func hasTwoRows(_ id: String) -> Bool {
        guard kind(of: id) == .covered else {
            return false
        }
        return id.hasPrefix("TOK-") || id.hasPrefix("WEBHOOK-") || id.hasPrefix("PEM-")
    }
}

/// Appendix A's email endings ("Email endings and fictional numbers"), in lower case.
enum EmailEndings {
    static let covered: [String] = [
        "example.com", "example.org", "example.net", "io", "ai", "co", "me", "in", "de", "jp",
        "co.uk", "com.au", "co.in"
    ]

    static let gap: [String] = ["careers", "engineering", "photography", "community", "foundation"]
}
