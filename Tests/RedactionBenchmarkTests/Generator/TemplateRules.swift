// Copyright (c) 2026 Vineet Bhatt
// The template rules that depend on the category: each kind's spans, tags, where EMAIL and PHONE may stand,
// and PEM-PRIVATE-CUT's ending (TEMPLATE_FORMAT.md, "Spans", "EMAIL", "PHONE" and "Kinds of template").

enum TemplateRules {
    /// What the rules need to know about the template.
    struct Context {
        let category: String
        let kind: CategoryKind?
        let isOther: Bool
        /// True when the template has a `row` field, even one whose value is wrong (that is reported apart).
        let hasRow: Bool
    }

    static func check(_ item: ParsedItem, in context: Context) -> [ItemIssue] {
        var issues = checkSpanRequirements(item, context)
        issues += checkOutsideSpans(item)
        for span in item.spans {
            issues += checkTag(span, context)
            issues += checkWholeSpanClasses(span, context)
        }
        issues += checkCutPem(item, context)
        return issues
    }

    /// The rules that stay sound when some placeholders are `.invalid` stand-ins: whether the item has the spans
    /// its kind needs (but not whether they are tagged, since a stand-in may be a broken tag), and EMAIL or PHONE
    /// outside a span.
    static func checkWithInvalidPlaceholders(_ item: ParsedItem, in context: Context) -> [ItemIssue] {
        var issues: [ItemIssue] = []
        let hasSpan = !item.spans.isEmpty
        switch context.kind {
        case .ordinary:
            if hasSpan {
                issues.append(ItemIssue(.spanRequirement, "an ordinary template has no span"))
            }
        case .covered, .knownGap, .policy:
            if !hasSpan {
                issues.append(ItemIssue(.spanRequirement, "this template needs at least one span"))
            }
        case .none:
            if context.isOther && !hasSpan {
                issues.append(ItemIssue(.spanRequirement, "an OTHER template needs at least one span"))
            }
        }
        return issues + checkOutsideSpans(item)
    }

    /// EMAIL and PHONE outside a span: wrong whatever the category, so checked even when the category is unknown.
    static func checkOutsideSpans(_ item: ParsedItem) -> [ItemIssue] {
        var issues: [ItemIssue] = []
        for case .context(.value(let placeholder)) in item.parts {
            issues += checkOutsideSpan(placeholder)
        }
        return issues
    }

    /// A PEM-PRIVATE-CUT span runs to the end of the item (Appendix A), so an item has at most one, and ends
    /// with its `⟧`. A misplaced tag after it produces no text, so it does not count as coming after the span.
    private static func checkCutPem(_ item: ParsedItem, _ context: Context) -> [ItemIssue] {
        func isCutPem(_ span: ItemSpan) -> Bool {
            (span.tag ?? context.category) == "PEM-PRIVATE-CUT"
        }
        let cutSpans = item.spans.filter(isCutPem).count
        guard cutSpans > 0 else {
            return []
        }
        let textParts = item.parts.filter { part in
            if case .context(.value(let placeholder)) = part, case .categoryTag = placeholder.valueClass {
                return false
            }
            return true
        }
        guard cutSpans == 1, case .span(let last)? = textParts.last, isCutPem(last) else {
            return [ItemIssue(.pemCutEnd, "an item holds one PEM-PRIVATE-CUT span, and ends with that span's `⟧`")]
        }
        return []
    }

    // MARK: - Kinds of template

    private static func checkSpanRequirements(_ item: ParsedItem, _ context: Context) -> [ItemIssue] {
        let spans = item.spans
        if context.isOther {
            var issues: [ItemIssue] = []
            if spans.isEmpty {
                issues.append(ItemIssue(.spanRequirement, "an OTHER template needs at least one span"))
            }
            if spans.contains(where: { $0.tag != nil }) {
                issues.append(ItemIssue(.tagCategory, "an OTHER template's spans may not be tagged"))
            }
            return issues
        }
        switch context.kind {
        case .covered, .knownGap:
            guard spans.contains(where: { $0.tag == nil }) else {
                return [ItemIssue(.spanRequirement, "a secret template needs at least one untagged span")]
            }
            return []
        case .ordinary:
            guard spans.isEmpty else {
                return [ItemIssue(.spanRequirement, "an ordinary template has no span")]
            }
            return []
        case .policy:
            return checkPolicySpans(spans, category: context.category)
        case .none:
            return []
        }
    }

    private static func checkPolicySpans(_ spans: [ItemSpan], category: String) -> [ItemIssue] {
        guard !spans.isEmpty else {
            return [ItemIssue(.spanRequirement, "a policy template marks at least one policy span")]
        }
        if category == "POL-EXAMPLE-PHONE" {
            let allTagged = spans.allSatisfy { isCoveredPhoneCategory($0.tag) }
            guard allTagged else {
                return [ItemIssue(.tagCategory, "every POL-EXAMPLE-PHONE span is tagged with a PII-PHONE-* category")]
            }
            return []
        }
        guard spans.allSatisfy({ $0.tag == nil }) else {
            return [ItemIssue(.tagCategory, "\(category) spans are not tagged")]
        }
        return []
    }

    /// True for a covered PII-PHONE-* category: the tag every POL-EXAMPLE-PHONE span carries.
    private static func isCoveredPhoneCategory(_ tag: String?) -> Bool {
        guard let tag, Categories.kind(of: tag) == .covered else {
            return false
        }
        return tag.unicodeScalars.starts(with: "PII-PHONE-".unicodeScalars)
    }

    // MARK: - Tags

    private static func checkTag(_ span: ItemSpan, _ context: Context) -> [ItemIssue] {
        guard let tag = span.tag, !context.isOther, context.kind != .policy else {
            // OTHER and policy templates are checked by their own span rules.
            return []
        }
        let tagKind = Categories.kind(of: tag)
        guard tagKind == .covered || tagKind == .knownGap else {
            return [ItemIssue(.tagCategory, "{CAT:\(tag)} must name a covered or known-gap category")]
        }
        guard tag != context.category else {
            return [ItemIssue(.tagCategory, "{CAT:\(tag)} repeats the template's own category; leave the tag out")]
        }
        if Categories.hasTwoRows(tag) && !context.hasRow {
            return [ItemIssue(.tagCategory, "{CAT:\(tag)} names a two-row category, so the template needs a `row`")]
        }
        return []
    }

    // MARK: - EMAIL and PHONE

    private static func checkOutsideSpan(_ placeholder: Placeholder) -> [ItemIssue] {
        switch placeholder.valueClass {
        case .email:
            return [ItemIssue(.emailPlacement, "an EMAIL placeholder is the whole content of a span")]
        case .phone:
            return [ItemIssue(.phonePlacement, "a PHONE placeholder is the whole content of a span")]
        default:
            return []
        }
    }

    private static func checkWholeSpanClasses(_ span: ItemSpan, _ context: Context) -> [ItemIssue] {
        let spanCategory = span.tag ?? context.category
        // A misplaced tag left in the span is reported as tagPosition; it does not count as content here.
        let content = span.segments.filter { segment in
            if case .value(let placeholder) = segment, case .categoryTag = placeholder.valueClass {
                return false
            }
            return true
        }
        var issues: [ItemIssue] = []
        for case .value(let placeholder) in content {
            switch placeholder.valueClass {
            case .email(let ending):
                guard content.count == 1 else {
                    issues.append(ItemIssue(.emailPlacement, "an EMAIL placeholder is the whole content of its span"))
                    continue
                }
                if let problem = emailProblem(ending: ending, spanCategory: spanCategory) {
                    issues.append(ItemIssue(.emailPlacement, problem))
                }
            case .phone(let format, let style):
                if context.category == "POL-EXAMPLE-PHONE" && !isCoveredPhoneCategory(span.tag) {
                    // The span's missing or wrong tag is already reported; one mistake gives one error.
                    continue
                }
                guard content.count == 1 else {
                    issues.append(ItemIssue(.phonePlacement, "a PHONE placeholder is the whole content of its span"))
                    continue
                }
                let allowed = format.allowedCategories(style: style)
                if !allowed.contains(spanCategory) {
                    let detail = "PHONE:\(format.rawValue) is not allowed in a \(spanCategory) span"
                    issues.append(ItemIssue(.phonePlacement, detail))
                }
            default:
                continue
            }
        }
        return issues
    }

    /// How an ending is written: all lower case, all upper case, a last label that mixes the two, or another mix.
    enum EndingCase: Equatable {
        case lower
        case upper
        case mixedLastLabel
        case otherMix
    }

    static func endingCase(_ ending: String) -> EndingCase {
        if ending == ending.lowercased() {
            return .lower
        }
        if ending == ending.uppercased() {
            return .upper
        }
        let lastLabel = ending.split(separator: ".").last.map(String.init) ?? ending
        let hasLower = lastLabel.unicodeScalars.contains { ("a"..."z").contains($0) }
        let hasUpper = lastLabel.unicodeScalars.contains { ("A"..."Z").contains($0) }
        return hasLower && hasUpper ? .mixedLastLabel : .otherMix
    }

    /// Why an EMAIL ending is not allowed in a span of this category, or nil if it is.
    private static func emailProblem(ending: String, spanCategory: String) -> String? {
        let base = ending.lowercased()
        let writtenCase = endingCase(ending)
        let oneCase = writtenCase == .lower || writtenCase == .upper
        switch spanCategory {
        case "PII-EMAIL", "POL-EXAMPLE-EMAIL":
            guard EmailEndings.covered.contains(base), oneCase else {
                return "\(spanCategory) takes a covered ending, all lower or all upper case, not \(ending)"
            }
            return nil
        case "GAP-EMAIL-UNLISTED-ENDING":
            guard EmailEndings.gap.contains(base), oneCase else {
                return "GAP-EMAIL-UNLISTED-ENDING takes a gap ending, all lower or all upper case, not \(ending)"
            }
            return nil
        case "GAP-EMAIL-MIXED-CASE":
            guard EmailEndings.covered.contains(base), writtenCase == .mixedLastLabel else {
                return "GAP-EMAIL-MIXED-CASE takes a covered ending whose last label mixes cases, not \(ending)"
            }
            return nil
        default:
            return "EMAIL is not allowed in a \(spanCategory) span"
        }
    }
}
