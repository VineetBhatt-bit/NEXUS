// Copyright (c) 2026 Vineet Bhatt
// Reads a template's item text (TEMPLATE_FORMAT.md, "Item text"): characters, braces, placeholders and spans.
// The checks here do not depend on the template's category; TemplateRules adds those that do.

/// Every rule a template can break. Tests check for the rule, so each has a stable name.
enum TemplateRule: String, Equatable {
    // Files and lines
    case byteOrderMark
    case invalidUTF8
    case carriageReturn
    case jsonSyntax
    case notOneObject
    case duplicateKey
    // Fields
    case unknownField
    case missingField
    case nullValue
    case fieldType
    case emptyField
    case idFormat
    case duplicateID
    case unknownCategory
    case otherOutsideHeldOut
    case rowRequired
    case rowNotAllowed
    case rowValue
    case instances
    case sourceRequired
    case shapeRequired
    case shapeNotAllowed
    case shapeID
    // Item text
    case forbiddenCharacter
    case strayBrace
    case badPlaceholder
    case markerInPlaceholder
    case unknownClass
    case arity
    case argument
    case length
    case choice
    case unbalancedMarker
    case emptySpan
    case spanEdgeWhitespace
    case tagPosition
    // Rules that depend on the category
    case tagCategory
    case spanRequirement
    case emailPlacement
    case phonePlacement
    case pemCutEnd
    // Generation (TEMPLATE_FORMAT.md, "Item checks"): an item that failed every one of its 20 attempts
    case itemCheck
    // The project-source fixture (TEMPLATE_FORMAT.md, "Corpus hash")
    case blankLine
}

/// A problem in one template's item text, before its line and ID are known.
struct ItemIssue: Error, Equatable {
    let rule: TemplateRule
    let detail: String

    init(_ rule: TemplateRule, _ detail: String) {
        self.rule = rule
        self.detail = detail
    }
}

/// A piece of text: literal, or a placeholder the generator fills in.
enum ItemSegment: Equatable {
    case text(String)
    case value(Placeholder)
}

/// One span: its optional `CAT` tag and its content.
struct ItemSpan: Equatable {
    let tag: String?
    let segments: [ItemSegment]
}

/// A piece of an item: context or a span.
enum ItemPart: Equatable {
    case context(ItemSegment)
    case span(ItemSpan)
}

/// An item's text, read into context and spans.
struct ParsedItem: Equatable {
    let parts: [ItemPart]

    var spans: [ItemSpan] {
        parts.compactMap { part in
            if case .span(let span) = part {
                return span
            }
            return nil
        }
    }

    /// Every placeholder, in the order written, `CAT` tags included.
    var placeholders: [Placeholder] {
        var result: [Placeholder] = []
        for part in parts {
            switch part {
            case .context(.value(let placeholder)):
                result.append(placeholder)
            case .context(.text):
                continue
            case .span(let span):
                if let tag = span.tag {
                    result.append(Placeholder(className: "CAT", arguments: [tag], valueClass: .categoryTag(tag)))
                }
                for case .value(let placeholder) in span.segments {
                    result.append(placeholder)
                }
            }
        }
        return result
    }

    /// True when the item has a placeholder that produces text, so its instances can differ.
    var hasValuePlaceholder: Bool {
        placeholders.contains { $0.valueClass.producesText }
    }
}

/// The result of reading an item's text: the item, when its structure could be read, and every problem found.
/// When a placeholder's class or arguments are wrong, the item holds a `.invalid` stand-in for it and
/// `hasInvalidPlaceholder` is true; such an item is used only to find more errors, never to make a template.
struct ItemReading: Equatable {
    let item: ParsedItem?
    let issues: [ItemIssue]
    let hasInvalidPlaceholder: Bool
}

enum ItemMarkup {
    static let spanOpen: Unicode.Scalar = "\u{27E6}"
    static let spanClose: Unicode.Scalar = "\u{27E7}"

    /// Characters no item may hold (TEMPLATE_FORMAT.md, "Characters"). Line breaks other than LF are among them.
    static let forbiddenScalars: [Unicode.Scalar] = [
        "\u{0000}", "\u{000B}", "\u{000C}", "\u{000D}", "\u{0085}", "\u{2028}", "\u{2029}", "\u{FEFF}"
    ]

    private enum Token {
        case literal(String.UnicodeScalarView)
        case placeholder(Placeholder)
        case open
        case close
    }

    /// What reading one placeholder gave.
    private enum PlaceholderReading {
        case placeholder(Placeholder, end: Int)
        /// The placeholder's end is known, but its class or arguments are wrong; reading goes on after it.
        case invalid(ItemIssue, end: Int)
        /// The markup itself is broken, so reading the item stops.
        case broken(ItemIssue)
    }

    /// Reads an item's text and returns every problem found.
    ///
    /// Reading stops only at a break in the markup itself: a brace that starts no placeholder, an unclosed
    /// placeholder or CHOICE, or unbalanced span markers. Wrong classes and arguments are all reported, and
    /// the item is returned whenever the markers balance, with stand-ins for the wrong placeholders.
    static func parse(_ item: String) -> ItemReading {
        var issues: [ItemIssue] = []
        for scalar in item.unicodeScalars where forbiddenScalars.contains(scalar) {
            issues.append(ItemIssue(.forbiddenCharacter, "U+\(hex(scalar.value)) is not allowed in an item"))
        }
        let tokenizing = tokenize(Array(item.unicodeScalars))
        issues += tokenizing.issues
        guard let tokens = tokenizing.tokens else {
            return ItemReading(item: nil, issues: issues, hasInvalidPlaceholder: false)
        }
        let building = build(tokens)
        issues += building.issues
        let hasInvalid = !tokenizing.issues.isEmpty
        return ItemReading(item: building.item, issues: issues, hasInvalidPlaceholder: hasInvalid)
    }

    // MARK: - Tokens

    /// The tokens, or nil if the markup is broken, and the issues found while reading them.
    private static func tokenize(_ scalars: [Unicode.Scalar]) -> (tokens: [Token]?, issues: [ItemIssue]) {
        var tokens: [Token] = []
        var issues: [ItemIssue] = []
        var literal = String.UnicodeScalarView()
        var index = 0
        func flush() {
            if !literal.isEmpty {
                tokens.append(.literal(literal))
                literal = String.UnicodeScalarView()
            }
        }
        while index < scalars.count {
            let scalar = scalars[index]
            let next: Unicode.Scalar? = index + 1 < scalars.count ? scalars[index + 1] : nil
            switch scalar {
            case "{":
                if next == "{" {
                    literal.append("{")
                    index += 2
                    continue
                }
                switch readPlaceholder(scalars, from: index) {
                case .placeholder(let placeholder, let end):
                    flush()
                    tokens.append(.placeholder(placeholder))
                    index = end
                case .invalid(let issue, let end):
                    flush()
                    issues.append(issue)
                    let stand = Placeholder(className: "", arguments: [], valueClass: .invalid)
                    tokens.append(.placeholder(stand))
                    index = end
                case .broken(let issue):
                    return (nil, issues + [issue])
                }
            case "}":
                guard next == "}" else {
                    let issue = ItemIssue(.strayBrace, "a single `}` at \(index); write `}}` for a literal `}`")
                    return (nil, issues + [issue])
                }
                literal.append("}")
                index += 2
            case spanOpen:
                flush()
                tokens.append(.open)
                index += 1
            case spanClose:
                flush()
                tokens.append(.close)
                index += 1
            default:
                literal.append(scalar)
                index += 1
            }
        }
        flush()
        return (tokens, issues)
    }

    /// Reads one placeholder starting at its `{`.
    private static func readPlaceholder(_ scalars: [Unicode.Scalar], from start: Int) -> PlaceholderReading {
        var index = start + 1
        var name = String.UnicodeScalarView()
        while index < scalars.count, isNameScalar(scalars[index], first: name.isEmpty) {
            name.append(scalars[index])
            index += 1
        }
        let className = String(name)
        guard !className.isEmpty else {
            return .broken(ItemIssue(.badPlaceholder, "`{` at \(start) does not start a placeholder; write `{{`"))
        }
        guard index < scalars.count, scalars[index] == ":" || scalars[index] == "}" else {
            return .broken(ItemIssue(.badPlaceholder, "the placeholder at \(start) is malformed or unclosed"))
        }
        if className == "CHOICE" && scalars[index] == ":" {
            return readChoice(scalars, from: index + 1, start: start)
        }
        var arguments: [String] = []
        while scalars[index] == ":" {
            index += 1
            var argument = String.UnicodeScalarView()
            while index < scalars.count, scalars[index] != ":", scalars[index] != "}" {
                let scalar = scalars[index]
                if scalar == spanOpen || scalar == spanClose {
                    return .broken(ItemIssue(.markerInPlaceholder, "a span marker inside the placeholder at \(start)"))
                }
                if scalar == "{" {
                    return .broken(ItemIssue(.badPlaceholder, "a `{` inside the placeholder at \(start)"))
                }
                argument.append(scalar)
                index += 1
            }
            guard index < scalars.count else {
                return .broken(ItemIssue(.badPlaceholder, "the placeholder at \(start) is not closed"))
            }
            arguments.append(String(argument))
        }
        switch Placeholders.make(className: className, arguments: arguments) {
        case .success(let valueClass):
            let placeholder = Placeholder(className: className, arguments: arguments, valueClass: valueClass)
            return .placeholder(placeholder, end: index + 1)
        case .failure(let issue):
            return .invalid(issue, end: index + 1)
        }
    }

    private static func isNameScalar(_ scalar: Unicode.Scalar, first: Bool) -> Bool {
        if ("A"..."Z").contains(scalar) {
            return true
        }
        return !first && (("0"..."9").contains(scalar) || scalar == "_")
    }

    /// Reads a CHOICE argument (TEMPLATE_FORMAT.md, "Placeholders", CHOICE).
    private static func readChoice(
        _ scalars: [Unicode.Scalar],
        from argumentStart: Int,
        start: Int
    ) -> PlaceholderReading {
        var options: [String] = []
        var current = String.UnicodeScalarView()
        var raw = String.UnicodeScalarView()
        var index = argumentStart
        while true {
            guard index < scalars.count else {
                return .broken(ItemIssue(.choice, "the CHOICE at \(start) is not closed"))
            }
            let scalar = scalars[index]
            let next: Unicode.Scalar? = index + 1 < scalars.count ? scalars[index + 1] : nil
            switch scalar {
            case "\\":
                guard let escaped = next, escaped == "|" || escaped == "\\" else {
                    return .broken(ItemIssue(.choice, "only `\\|` and `\\\\` are escapes in the CHOICE at \(start)"))
                }
                current.append(escaped)
                raw.append(scalar)
                raw.append(escaped)
                index += 2
            case "}":
                if next == "}" {
                    current.append("}")
                    raw.append("}")
                    raw.append("}")
                    index += 2
                    continue
                }
                options.append(String(current))
                guard options.count >= 2, options.allSatisfy({ !$0.isEmpty }) else {
                    let issue = ItemIssue(.choice, "the CHOICE at \(start) needs two or more non-empty options")
                    return .invalid(issue, end: index + 1)
                }
                let placeholder = Placeholder(
                    className: "CHOICE",
                    arguments: [String(raw)],
                    valueClass: .choice(options)
                )
                return .placeholder(placeholder, end: index + 1)
            case "{":
                guard next == "{" else {
                    return .broken(ItemIssue(.choice, "a single `{` in the CHOICE at \(start); write `{{`"))
                }
                current.append("{")
                raw.append("{")
                raw.append("{")
                index += 2
            case "|":
                options.append(String(current))
                current = String.UnicodeScalarView()
                raw.append(scalar)
                index += 1
            case spanOpen, spanClose:
                return .broken(ItemIssue(.markerInPlaceholder, "a span marker inside the CHOICE at \(start)"))
            default:
                current.append(scalar)
                raw.append(scalar)
                index += 1
            }
        }
    }

    // MARK: - Spans

    /// Groups the tokens into context and spans. Unbalanced markers make the item unreadable.
    private static func build(_ tokens: [Token]) -> (item: ParsedItem?, issues: [ItemIssue]) {
        var parts: [ItemPart] = []
        var open: [ItemSegment]?
        for token in tokens {
            switch token {
            case .open:
                guard open == nil else {
                    return (nil, [ItemIssue(.unbalancedMarker, "a `⟦` inside a span: spans never nest")])
                }
                open = []
            case .close:
                guard let segments = open else {
                    return (nil, [ItemIssue(.unbalancedMarker, "a `⟧` with no open span")])
                }
                parts.append(.span(ItemSpan(tag: nil, segments: segments)))
                open = nil
            case .literal(let text):
                append(.text(String(text)), to: &parts, open: &open)
            case .placeholder(let placeholder):
                append(.value(placeholder), to: &parts, open: &open)
            }
        }
        guard open == nil else {
            return (nil, [ItemIssue(.unbalancedMarker, "a `⟦` that is never closed")])
        }
        var issues: [ItemIssue] = []
        var result: [ItemPart] = []
        for part in parts {
            switch part {
            case .context(.value(let placeholder)):
                if case .categoryTag = placeholder.valueClass {
                    issues.append(ItemIssue(.tagPosition, "{CAT:…} outside a span; a tag goes directly after `⟦`"))
                }
                result.append(part)
            case .context(.text):
                result.append(part)
            case .span(let span):
                let checked = checkSpan(span)
                issues += checked.issues
                result.append(.span(checked.span))
            }
        }
        return (ParsedItem(parts: result), issues)
    }

    private static func append(_ segment: ItemSegment, to parts: inout [ItemPart], open: inout [ItemSegment]?) {
        if open != nil {
            open?.append(segment)
        } else {
            parts.append(.context(segment))
        }
    }

    /// Takes a leading tag off a span and checks the span's content.
    private static func checkSpan(_ span: ItemSpan) -> (span: ItemSpan, issues: [ItemIssue]) {
        var segments = span.segments
        var tag: String?
        if case .value(let placeholder) = segments.first, case .categoryTag(let id) = placeholder.valueClass {
            tag = id
            segments.removeFirst()
        }
        var issues: [ItemIssue] = []
        for case .value(let placeholder) in segments {
            if case .categoryTag = placeholder.valueClass {
                issues.append(ItemIssue(.tagPosition, "{CAT:…} must come directly after `⟦`"))
            }
        }
        if segments.isEmpty {
            issues.append(ItemIssue(.emptySpan, "a span with no content"))
        } else {
            let startsWithSpace = edgeHasWhitespace(segments[0], atStart: true)
            let endsWithSpace = edgeHasWhitespace(segments[segments.count - 1], atStart: false)
            if startsWithSpace || endsWithSpace {
                let detail = "a span's value starts or ends with a space, tab or line break"
                issues.append(ItemIssue(.spanEdgeWhitespace, detail))
            }
        }
        return (ItemSpan(tag: tag, segments: segments), issues)
    }

    private static func edgeHasWhitespace(_ segment: ItemSegment, atStart: Bool) -> Bool {
        func isEdgeSpace(_ text: String) -> Bool {
            let scalar = atStart ? text.unicodeScalars.first : text.unicodeScalars.last
            return scalar == " " || scalar == "\t" || scalar == "\n"
        }
        switch segment {
        case .text(let text):
            return isEdgeSpace(text)
        case .value(let placeholder):
            if case .choice(let options) = placeholder.valueClass {
                return options.contains(where: isEdgeSpace)
            }
            return false
        }
    }

    private static func hex(_ value: UInt32) -> String {
        let digits = String(value, radix: 16, uppercase: true)
        return String(repeating: "0", count: max(0, 4 - digits.count)) + digits
    }
}
