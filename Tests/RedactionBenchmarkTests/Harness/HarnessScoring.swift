// Copyright (c) 2026 Vineet Bhatt
// The corpus a harness run scores, and the scoring of one path (harness step 4; PROTOCOL.md, "The harness and the
// regression gate", "Outcome definitions" and "Metrics"). The redactor is a closure the caller gives; this file links
// no redaction module. Nothing here prints, returns in a message or writes an item's text, a span's text or a
// redactor's output: a scored item holds IDs, categories, outcomes and counts only.

/// A scored path, as the harness, its report and its gate name it: the step-3 `ScoredPath`.
typealias HarnessPath = ScoredPath

extension ScoredPath {
    /// The paths the regression gate covers, in the baseline file's order. The screen-to-prompt path is never gated.
    static let gated: [ScoredPath] = [.text, .promptRedact, .transcriptExcerpt]

    /// The path's name in reports, the baseline file and the approvals file.
    var name: String {
        switch self {
        case .text:
            return "text"
        case .promptRedact:
            return "promptRedact"
        case .transcriptExcerpt:
            return "transcriptExcerpt"
        case .screenToPrompt:
            return "screenToPrompt"
        }
    }

    /// The function or composition of functions that the path scores.
    var functionName: String {
        switch self {
        case .text:
            return "ScreenPrivacy.redact"
        case .promptRedact:
            return "Prompt.redact"
        case .transcriptExcerpt:
            return "TranscriptExcerpt.redacted"
        case .screenToPrompt:
            return "Prompt.redact(ScreenPrivacy.redact(x))"
        }
    }

    /// The path named `name`, compared by Unicode scalars; nil for any other text.
    init?(name: String) {
        let path = ScoredPath.allCases.first { $0.name.unicodeScalars.elementsEqual(name.unicodeScalars) }
        guard let found = path else {
            return nil
        }
        self = found
    }

    var isGated: Bool {
        Self.gated.contains(self)
    }

    /// The prompt path's two functions, on which a POL-EXAMPLE-* policy span is gated (decision 2).
    var isPromptFunction: Bool {
        self == .promptRedact || self == .transcriptExcerpt
    }

    /// True where the policy-span figures are labelled "masked by design": the prompt and screen-to-prompt paths
    /// (decision 1).
    var policyMaskedByDesign: Bool {
        self != .text
    }
}

/// The items a run scores: the generator's items, then the project-source fixture's lines as ordinary items, each
/// with its template's ID and skeleton key, and the corpus hash they were generated with.
struct HarnessCorpus {
    /// One item to score.
    struct Item {
        let corpusItem: CorpusItem
        /// The item ID without its final `#k`; "SRC-FIXTURE" for a fixture line.
        let templateID: String
        /// The template's `Skeleton.key`; empty for a fixture line, which has no template.
        let unitKey: [UInt32]
    }

    let items: [Item]
    let hash: String

    /// `generated` must have no error and a hash: a corpus with an error is never scored. `templates` must hold the
    /// template of every generated item; `fixtureLines` are the fixture's lines the corpus was generated with, in
    /// order, which become the items `SRC-FIXTURE#1`, `SRC-FIXTURE#2` and so on.
    init(generated: CorpusResult, templates: [Template], fixtureLines: [String]) {
        guard let hash = generated.hash, generated.errors.isEmpty else {
            preconditionFailure("a corpus with an error is never scored")
        }
        var unitKeys: [ScalarString: [UInt32]] = [:]
        for template in templates {
            unitKeys[ScalarString(template.id)] = Skeleton.key(of: template)
        }
        var items: [Item] = []
        for corpusItem in generated.items {
            let templateID = Self.templateID(of: corpusItem.id)
            guard let unitKey = unitKeys[ScalarString(templateID)] else {
                preconditionFailure("no template for the item \(corpusItem.id)")
            }
            items.append(Item(corpusItem: corpusItem, templateID: templateID, unitKey: unitKey))
        }
        for (offset, line) in fixtureLines.enumerated() {
            let corpusItem = CorpusItem(
                id: "\(Categories.projectSource)#\(offset + 1)",
                category: Categories.projectSource,
                row: nil,
                text: line,
                spans: []
            )
            items.append(Item(corpusItem: corpusItem, templateID: Categories.projectSource, unitKey: []))
        }
        self.items = items
        self.hash = hash
    }

    /// The item ID without its final `#k`, cut by Unicode scalars.
    static func templateID(of itemID: String) -> String {
        let scalars = Array(itemID.unicodeScalars)
        guard let hash = scalars.lastIndex(of: "#") else {
            return itemID
        }
        return String(String.UnicodeScalarView(scalars[..<hash]))
    }
}

enum Harness {
    /// Every item of the corpus, in corpus order, through the redactor once, scored for `path`.
    static func score(_ corpus: HarnessCorpus, path: HarnessPath, redactor: (String) -> String) -> [ScoredItem] {
        corpus.items.map { score($0, path: path, redactor: redactor) }
    }

    private static func score(
        _ entry: HarnessCorpus.Item,
        path: HarnessPath,
        redactor: (String) -> String
    ) -> ScoredItem {
        let item = entry.corpusItem
        let output = redactor(item.text)
        let scalars = Array(item.text.unicodeScalars)
        let multiLine = scalars.contains("\n")
        let templateCategory = ScalarString(item.category)
        var spans: [ScoredSpan] = []
        for span in item.spans {
            let inside = span.start >= 0 && span.start < span.end && span.end <= scalars.count
            precondition(inside, "a span outside the item \(item.id)")
            let spanText = String(String.UnicodeScalarView(scalars[span.start..<span.end]))
            let scored = SpanScoring.scored(span: spanText, output: output, multiLine: multiLine)
            let scoredSpan = ScoredSpan(
                category: span.category,
                kind: span.kind,
                tagged: ScalarString(span.category) != templateCategory,
                outcome: scored.outcome,
                severity: scored.severity
            )
            spans.append(scoredSpan)
        }
        let altered = SpanScoring.isAltered(output: output, reference: path.reference(for: item.text))
        var collateral: (lost: Int, total: Int)?
        if CellKind(category: item.category).isSecret {
            let ranges = item.spans.map { $0.start..<$0.end }
            let input = path.collateralInput(item: item.text, spanRanges: ranges)
            collateral = SpanScoring.collateral(item: input.item, spanRanges: input.spanRanges, output: output)
        }
        return ScoredItem(
            itemID: item.id,
            templateID: entry.templateID,
            templateCategory: item.category,
            templateRow: item.row,
            unitKey: entry.unitKey,
            altered: altered,
            collateral: collateral,
            spans: spans
        )
    }
}
