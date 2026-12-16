// Copyright (c) 2026 Vineet Bhatt
// The per-path tally of scored items into category and row cells (PROTOCOL.md, "Metrics" and "Statistics"; owner
// decisions 1, 2, 9, 10, 11 and 12 of 2026-12-16; TEMPLATE_FORMAT.md, "Kinds of template" and "Skeleton").
// Category IDs are compared and hashed by their Unicode scalars, never by Swift's canonical equivalence.

/// A string compared and hashed by its Unicode scalars.
struct ScalarString: Hashable, ExpressibleByStringLiteral, CustomStringConvertible {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    init(stringLiteral value: String) {
        self.text = value
    }

    var description: String {
        text
    }

    static func == (left: ScalarString, right: ScalarString) -> Bool {
        left.text.unicodeScalars.elementsEqual(right.text.unicodeScalars)
    }

    func hash(into hasher: inout Hasher) {
        for scalar in text.unicodeScalars {
            hasher.combine(scalar.value)
        }
        hasher.combine(text.unicodeScalars.count)
    }

    func hasPrefix(_ prefix: String) -> Bool {
        text.unicodeScalars.starts(with: prefix.unicodeScalars)
    }
}

/// One scored span of an item on one path.
struct ScoredSpan {
    /// The span's own category: its tag's, or else its template's.
    let category: String
    let kind: GeneratedSpan.Kind
    let tagged: Bool
    let outcome: SpanOutcome
    /// The severity, present exactly when the span is partly exposed.
    let severity: Severity?

    init(category: String, kind: GeneratedSpan.Kind, tagged: Bool, outcome: SpanOutcome, severity: Severity?) {
        precondition((outcome == .partlyExposed) == (severity != nil), "severity goes with a partly exposed span")
        self.category = category
        self.kind = kind
        self.tagged = tagged
        self.outcome = outcome
        self.severity = severity
    }
}

/// One scored item on one path.
struct ScoredItem {
    let itemID: String
    let templateID: String
    let templateCategory: String
    let templateRow: TemplateRow?
    /// The template's skeleton key (`Skeleton.key`); templates with equal keys are one unit.
    let unitKey: [UInt32]
    /// Whether the output differs from the path's reference text.
    let altered: Bool
    /// Lost and total non-span scalars, for secret items on the text and prompt paths only.
    let collateral: (lost: Int, total: Int)?
    let spans: [ScoredSpan]
}

/// The kind of a cell, from `Categories.kind(of:)`; SRC-FIXTURE is ordinary. The generator accepts only listed
/// categories, and `OTHER` in the held-out file, so an unlisted ID comes from an OTHER template or a test. Such an
/// ID starting ORD- or POL- keeps the kind the spec gives those prefixes ("ordinary cells (ORD-* and SRC-FIXTURE)",
/// "policy cells (POL-*)"), and any other is a secret category of its own kind, as an OTHER template's is.
enum CellKind: Equatable {
    case covered
    case knownGap
    case ordinary
    case policy
    case other

    init(category: String) {
        let key = ScalarString(category)
        if key == ScalarString(Categories.projectSource) {
            self = .ordinary
            return
        }
        switch Categories.kind(of: category) {
        case .covered:
            self = .covered
        case .knownGap:
            self = .knownGap
        case .ordinary:
            self = .ordinary
        case .policy:
            self = .policy
        case nil:
            if key.hasPrefix("ORD-") {
                self = .ordinary
            } else if key.hasPrefix("POL-") {
                self = .policy
            } else {
                self = .other
            }
        }
    }

    /// Covered, known-gap and other categories hold secret spans.
    var isSecret: Bool {
        self == .covered || self == .knownGap || self == .other
    }
}

/// A cell: one category and, for the TOK-, WEBHOOK- and PEM- categories, one row.
struct CellKey: Hashable, CustomStringConvertible {
    let category: ScalarString
    let row: TemplateRow?

    init(category: String, row: TemplateRow?) {
        self.category = ScalarString(category)
        self.row = row
    }

    /// The cell of a span or template of `category` in a template with `templateRow`: the row is kept only for
    /// categories starting TOK-, WEBHOOK- or PEM-.
    static func of(category: String, templateRow: TemplateRow?) -> CellKey {
        let key = ScalarString(category)
        let hasRows = key.hasPrefix("TOK-") || key.hasPrefix("WEBHOOK-") || key.hasPrefix("PEM-")
        return CellKey(category: category, row: hasRows ? templateRow : nil)
    }

    var description: String {
        category.text + "|" + (row?.rawValue ?? "")
    }
}

/// Span counts by outcome.
struct OutcomeCounts: Equatable {
    var masked = 0
    var partlyExposed = 0
    var exposed = 0

    var total: Int {
        masked + partlyExposed + exposed
    }

    mutating func add(_ outcome: SpanOutcome) {
        switch outcome {
        case .masked:
            masked += 1
        case .partlyExposed:
            partlyExposed += 1
        case .exposed:
            exposed += 1
        }
    }
}

/// A median and a maximum.
struct MedianAndMax: Equatable {
    let median: Double
    let max: Double

    init?(_ values: [Double]) {
        guard let median = Stats.median(values), let max = values.max() else {
            return nil
        }
        self.median = median
        self.max = max
    }
}

/// Exposure severity over a cell's partly exposed spans.
struct SeveritySummary: Equatable {
    let longestRun: MedianAndMax
    let coveredShare: MedianAndMax
    let longestShare: MedianAndMax

    init?(_ severities: [Severity]) {
        guard let longestRun = MedianAndMax(severities.map { Double($0.longestRun) }),
              let coveredShare = MedianAndMax(severities.map(\.coveredShare)),
              let longestShare = MedianAndMax(severities.map(\.longestShare)) else {
            return nil
        }
        self.longestRun = longestRun
        self.coveredShare = coveredShare
        self.longestShare = longestShare
    }
}

/// A count over a count, or nil when the denominator is 0.
private func proportion(_ part: Int, _ whole: Int) -> Double? {
    whole == 0 ? nil : Double(part) / Double(whole)
}

/// A covered, known-gap or other category's figures.
struct SecretCell {
    let kind: CellKind
    /// Every secret span of the cell's category, wherever its template.
    let spans: OutcomeCounts
    /// Distinct skeletons among the templates of the cell's category and row.
    let units: Int
    let unitsAllMasked: Int
    /// Over the cell's partly exposed spans; nil when there are none.
    let severity: SeveritySummary?
    /// Pooled over the items of the cell's templates that carry collateral.
    let collateralLost: Int
    let collateralTotal: Int
    /// The median of those items' lost / total shares, items with total 0 left out.
    let collateralMedianShare: Double?

    var spanRecall: Double? {
        proportion(spans.masked, spans.total)
    }

    var partialExposure: Double? {
        proportion(spans.partlyExposed, spans.total)
    }

    var fullExposure: Double? {
        proportion(spans.exposed, spans.total)
    }

    var templateRecall: Double? {
        proportion(unitsAllMasked, units)
    }

    var collateralShare: Double? {
        proportion(collateralLost, collateralTotal)
    }

    var isLowN: Bool {
        spans.total < 30 || units < 5
    }
}

/// An ordinary category's figures, or the project-source fixture's.
struct OrdinaryCell {
    let items: Int
    let alteredItems: Int
    /// Distinct skeletons; nil for SRC-FIXTURE, which has no templates.
    let units: Int?
    let unitsWithAltered: Int?

    var alteredRate: Double? {
        proportion(alteredItems, items)
    }

    var isLowN: Bool {
        items < 30
    }
}

/// A policy-dependent category's figures.
struct PolicyCell {
    let items: Int
    let alteredItems: Int
    let units: Int
    let unitsWithAltered: Int
    /// Every policy span of the category's templates, whatever its tag.
    let policySpans: OutcomeCounts
    /// The same spans by their own category: the tag's, or the template's when untagged.
    let byTag: [ScalarString: OutcomeCounts]

    var alteredRate: Double? {
        proportion(alteredItems, items)
    }

    /// Policy spans left exposed, as the policy says, over all policy spans.
    var keptShare: Double? {
        proportion(policySpans.exposed, policySpans.total)
    }

    /// Policy spans masked over all policy spans; for POL-CARD-ROW-LIKE, the masked rate within card-like rows.
    var maskedRate: Double? {
        proportion(policySpans.masked, policySpans.total)
    }

    var isLowN: Bool {
        policySpans.total < 30 || units < 5
    }
}

/// One cell of the tally.
enum Cell {
    case secret(SecretCell)
    case ordinary(OrdinaryCell)
    case policy(PolicyCell)

    var kind: CellKind {
        switch self {
        case .secret(let cell):
            return cell.kind
        case .ordinary:
            return .ordinary
        case .policy:
            return .policy
        }
    }

    var isLowN: Bool {
        switch self {
        case .secret(let cell):
            return cell.isLowN
        case .ordinary(let cell):
            return cell.isLowN
        case .policy(let cell):
            return cell.isLowN
        }
    }

    var secret: SecretCell? {
        if case .secret(let cell) = self {
            return cell
        }
        return nil
    }

    var ordinary: OrdinaryCell? {
        if case .ordinary(let cell) = self {
            return cell
        }
        return nil
    }

    var policy: PolicyCell? {
        if case .policy(let cell) = self {
            return cell
        }
        return nil
    }
}

enum Tally {
    /// Running sums for one cell while the items are read.
    private struct Accumulator {
        var spans = OutcomeCounts()
        var severities: [Severity] = []
        var byTag: [ScalarString: OutcomeCounts] = [:]
        var items = 0
        var alteredItems = 0
        /// Per skeleton: for a secret cell, whether every untagged span so far is masked; otherwise whether any item
        /// so far is altered.
        var units: [[UInt32]: Bool] = [:]
        var collateralLost = 0
        var collateralTotal = 0
        var collateralShares: [Double] = []
    }

    /// Every cell that a template or a secret span of the items falls in, for one path.
    static func make(_ items: [ScoredItem]) -> [CellKey: Cell] {
        var cells: [CellKey: Accumulator] = [:]
        for item in items {
            let templateKey = CellKey.of(category: item.templateCategory, templateRow: item.templateRow)
            let templateKind = CellKind(category: item.templateCategory)
            var template = cells[templateKey] ?? Accumulator()
            template.items += 1
            if item.altered {
                template.alteredItems += 1
            }
            switch templateKind {
            case .covered, .knownGap, .other:
                addSecretTemplateItem(item, to: &template)
            case .ordinary:
                precondition(item.spans.isEmpty, "an ordinary item holds no span")
                template.units[item.unitKey] = (template.units[item.unitKey] ?? false) || item.altered
            case .policy:
                template.units[item.unitKey] = (template.units[item.unitKey] ?? false) || item.altered
                for span in item.spans {
                    precondition(span.kind == .policy, "a policy template holds policy spans only")
                    template.spans.add(span.outcome)
                    template.byTag[ScalarString(span.category), default: OutcomeCounts()].add(span.outcome)
                }
            }
            cells[templateKey] = template
            // Secret spans count in their own category's cell, wherever their template.
            for span in item.spans where span.kind == .secret {
                precondition(CellKind(category: span.category).isSecret, "a secret span has a secret category")
                let spanKey = CellKey.of(category: span.category, templateRow: item.templateRow)
                var cell = cells[spanKey] ?? Accumulator()
                cell.spans.add(span.outcome)
                if let severity = span.severity {
                    cell.severities.append(severity)
                }
                cells[spanKey] = cell
            }
        }
        var result: [CellKey: Cell] = [:]
        for (key, accumulator) in cells {
            result[key] = finish(key, accumulator)
        }
        return result
    }

    /// The template side of a secret item: its unit's all-masked state and its collateral.
    private static func addSecretTemplateItem(_ item: ScoredItem, to template: inout Accumulator) {
        var allMasked = true
        for span in item.spans {
            precondition(span.kind == .secret, "a secret template holds secret spans only")
            guard !span.tagged else {
                continue
            }
            precondition(ScalarString(span.category) == ScalarString(item.templateCategory),
                         "an untagged span has its template's category")
            if span.outcome != .masked {
                allMasked = false
            }
        }
        template.units[item.unitKey] = (template.units[item.unitKey] ?? true) && allMasked
        if let collateral = item.collateral {
            template.collateralLost += collateral.lost
            template.collateralTotal += collateral.total
            if collateral.total > 0 {
                template.collateralShares.append(Double(collateral.lost) / Double(collateral.total))
            }
        }
    }

    private static func finish(_ key: CellKey, _ accumulator: Accumulator) -> Cell {
        let kind = CellKind(category: key.category.text)
        let flags = Array(accumulator.units.values)
        switch kind {
        case .covered, .knownGap, .other:
            return .secret(SecretCell(
                kind: kind,
                spans: accumulator.spans,
                units: flags.count,
                unitsAllMasked: flags.filter { $0 }.count,
                severity: SeveritySummary(accumulator.severities),
                collateralLost: accumulator.collateralLost,
                collateralTotal: accumulator.collateralTotal,
                collateralMedianShare: Stats.median(accumulator.collateralShares)
            ))
        case .ordinary:
            let isFixture = key.category == ScalarString(Categories.projectSource)
            return .ordinary(OrdinaryCell(
                items: accumulator.items,
                alteredItems: accumulator.alteredItems,
                units: isFixture ? nil : flags.count,
                unitsWithAltered: isFixture ? nil : flags.filter { $0 }.count
            ))
        case .policy:
            return .policy(PolicyCell(
                items: accumulator.items,
                alteredItems: accumulator.alteredItems,
                units: flags.count,
                unitsWithAltered: flags.filter { $0 }.count,
                policySpans: accumulator.spans,
                byTag: accumulator.byTag
            ))
        }
    }
}
