// Copyright (c) 2026 Vineet Bhatt
// The OCR path's tally of one setting's scored items into category and row cells, its setting totals and the pooled
// counts over the settings (harness step 6; PROTOCOL.md, "Metrics", its OCR paragraphs, and "Statistics"; owner
// decisions 1, 8, 9, 11 and 12 of 2026-12-16 and the reading O2 of the same day). Cells are keyed as Tally keys them,
// `CellKey.of(category:templateRow:)`, and a tagged span is counted in its own category's cell and adds no template.
// Nothing here holds a text: only IDs, categories, flags, counts and figures.

/// Span counts by tag.
struct OCRTagCounts: Equatable {
    var exact = 0
    var split = 0
    var spacingOnly = 0
    var misread = 0
    var notRead = 0

    var total: Int {
        exact + split + spacingOnly + misread + notRead
    }

    /// Exact and spacing-only: the spans the headline recall scores (decision 8a).
    var scored: Int {
        exact + spacingOnly
    }

    mutating func add(_ tag: OCRTag) {
        switch tag {
        case .exact:
            exact += 1
        case .split:
            split += 1
        case .spacingOnly:
            spacingOnly += 1
        case .misread:
            misread += 1
        case .notRead:
            notRead += 1
        }
    }

    static func + (left: OCRTagCounts, right: OCRTagCounts) -> OCRTagCounts {
        OCRTagCounts(
            exact: left.exact + right.exact,
            split: left.split + right.split,
            spacingOnly: left.spacingOnly + right.spacingOnly,
            misread: left.misread + right.misread,
            notRead: left.notRead + right.notRead
        )
    }
}

extension OutcomeCounts {
    /// The two counts added, outcome by outcome.
    func adding(_ other: OutcomeCounts) -> OutcomeCounts {
        var sum = self
        sum.masked += other.masked
        sum.partlyExposed += other.partlyExposed
        sum.exposed += other.exposed
        return sum
    }
}

/// A covered, known-gap or other category's OCR figures in one setting, or summed over settings.
struct OCRSecretCell: Equatable {
    var kind: CellKind = .covered
    var tags = OCRTagCounts()
    /// Output outcomes of the spans tagged exact or spacing-only.
    var scored = OutcomeCounts()
    /// Severities of the scored partly exposed spans; empty in a pooled cell.
    var severities: [Severity] = []
    /// Output outcomes by tag; `scored` is the sum of the first two.
    var exact = OutcomeCounts()
    var spacingOnly = OutcomeCounts()
    var split = OutcomeCounts()
    var misread = OutcomeCounts()
    /// Folded outcomes of every span, whatever its tag (O3).
    var folded = OutcomeCounts()
    var exposedOnlyWhenFolded = 0
    /// Spans in downscaled images, those of them scored, and those of them scored and masked.
    var downscaledSpans = 0
    var downscaledScored = 0
    var downscaledMasked = 0
    /// Template units with a scoreable own-category span, those all masked, and those with none (decision 8b, 11).
    var scoredUnits = 0
    var unitsAllMasked = 0
    var unitsWithNoScoreableSpan = 0

    var spans: Int {
        tags.total
    }

    var severity: SeveritySummary? {
        SeveritySummary(severities)
    }

    /// O2: low n on the scored spans and scored templates.
    var isLowN: Bool {
        scored.total < 30 || scoredUnits < 5
    }

    static func + (left: OCRSecretCell, right: OCRSecretCell) -> OCRSecretCell {
        var sum = OCRSecretCell()
        sum.kind = left.kind
        sum.tags = left.tags + right.tags
        sum.scored = left.scored.adding(right.scored)
        sum.exact = left.exact.adding(right.exact)
        sum.spacingOnly = left.spacingOnly.adding(right.spacingOnly)
        sum.split = left.split.adding(right.split)
        sum.misread = left.misread.adding(right.misread)
        sum.folded = left.folded.adding(right.folded)
        sum.exposedOnlyWhenFolded = left.exposedOnlyWhenFolded + right.exposedOnlyWhenFolded
        sum.downscaledSpans = left.downscaledSpans + right.downscaledSpans
        sum.downscaledScored = left.downscaledScored + right.downscaledScored
        sum.downscaledMasked = left.downscaledMasked + right.downscaledMasked
        sum.scoredUnits = left.scoredUnits + right.scoredUnits
        sum.unitsAllMasked = left.unitsAllMasked + right.unitsAllMasked
        sum.unitsWithNoScoreableSpan = left.unitsWithNoScoreableSpan + right.unitsWithNoScoreableSpan
        return sum
    }
}

/// An ordinary category's figures, or the project-source fixture's.
struct OCROrdinaryCell: Equatable {
    var items = 0
    var alteredItems = 0
    /// Nil for SRC-FIXTURE, which has no templates.
    var units: Int?
    var unitsWithAltered: Int?
    var overRedactedItems = 0

    var isLowN: Bool {
        items < 30
    }

    static func + (left: OCROrdinaryCell, right: OCROrdinaryCell) -> OCROrdinaryCell {
        func add(_ first: Int?, _ second: Int?) -> Int? {
            guard let first, let second else {
                return first ?? second
            }
            return first + second
        }
        return OCROrdinaryCell(
            items: left.items + right.items,
            alteredItems: left.alteredItems + right.alteredItems,
            units: add(left.units, right.units),
            unitsWithAltered: add(left.unitsWithAltered, right.unitsWithAltered),
            overRedactedItems: left.overRedactedItems + right.overRedactedItems
        )
    }
}

/// A policy-dependent category's figures.
struct OCRPolicyCell: Equatable {
    var items = 0
    var alteredItems = 0
    var units = 0
    var unitsWithAltered = 0
    /// Every policy span of the category's templates, by tag.
    var tags = OCRTagCounts()
    /// Output outcomes of the policy spans tagged exact or spacing-only; kept is `scored.exposed` (decision 1).
    var scored = OutcomeCounts()
    /// Template units with at least one policy span tagged exact or spacing-only.
    var scoredUnits = 0

    var kept: Int {
        scored.exposed
    }

    /// Decision 9 on the scored figures (O2): fewer than 30 policy spans tagged exact or spacing-only, or fewer than
    /// 5 template units with at least one such span.
    var isLowN: Bool {
        scored.total < 30 || scoredUnits < 5
    }

    static func + (left: OCRPolicyCell, right: OCRPolicyCell) -> OCRPolicyCell {
        OCRPolicyCell(
            items: left.items + right.items,
            alteredItems: left.alteredItems + right.alteredItems,
            units: left.units + right.units,
            unitsWithAltered: left.unitsWithAltered + right.unitsWithAltered,
            tags: left.tags + right.tags,
            scored: left.scored.adding(right.scored),
            scoredUnits: left.scoredUnits + right.scoredUnits
        )
    }
}

enum OCRCell: Equatable {
    case secret(OCRSecretCell)
    case ordinary(OCROrdinaryCell)
    case policy(OCRPolicyCell)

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

    var secret: OCRSecretCell? {
        if case .secret(let cell) = self {
            return cell
        }
        return nil
    }

    var ordinary: OCROrdinaryCell? {
        if case .ordinary(let cell) = self {
            return cell
        }
        return nil
    }

    var policy: OCRPolicyCell? {
        if case .policy(let cell) = self {
            return cell
        }
        return nil
    }

    /// The two cells summed; both must be of one kind.
    static func + (left: OCRCell, right: OCRCell) -> OCRCell {
        switch (left, right) {
        case (.secret(let first), .secret(let second)):
            return .secret(first + second)
        case (.ordinary(let first), .ordinary(let second)):
            return .ordinary(first + second)
        case (.policy(let first), .policy(let second)):
            return .policy(first + second)
        default:
            preconditionFailure("cells of different kinds are never summed")
        }
    }
}

/// Character error rates of one group of items.
struct OCRErrorRates: Equatable {
    var rates: [Double] = []
    var ratesWithoutWhitespace: [Double] = []
    /// Items with no non-whitespace scalar, left out of the figure without whitespace.
    var leftOut = 0

    mutating func add(_ item: OCRScoredItem) {
        if let rate = item.characterErrorRate {
            rates.append(rate)
        }
        if let rate = item.characterErrorRateWithoutWhitespace {
            ratesWithoutWhitespace.append(rate)
        } else {
            leftOut += 1
        }
    }
}

/// Scored items by the kind of their template, SRC-FIXTURE apart, as the step-4 report's header counts them.
struct OCRItemKinds: Equatable {
    var covered = 0
    var knownGap = 0
    var ordinary = 0
    var projectSource = 0
    var policy = 0
    var other = 0

    var total: Int {
        covered + knownGap + ordinary + projectSource + policy + other
    }

    mutating func add(_ category: String) {
        if ScalarString(category) == ScalarString(Categories.projectSource) {
            projectSource += 1
            return
        }
        switch CellKind(category: category) {
        case .covered:
            covered += 1
        case .knownGap:
            knownGap += 1
        case .ordinary:
            ordinary += 1
        case .policy:
            policy += 1
        case .other:
            other += 1
        }
    }
}

/// One setting's totals.
struct OCRSettingTotals: Equatable {
    /// Items attempted: scored items and harness errors.
    var images = 0
    var harnessErrors = 0
    var scoredItems = 0
    var downscaled = 0
    /// Effective scales of the downscaled images.
    var effectiveScales: [Double] = []
    var rowReadAsSeveral = 0
    var outOfOrder = 0
    var noObservation = 0
    /// Ordinary items (ORD-* and SRC-FIXTURE) and those over-redacted.
    var ordinaryItems = 0
    var overRedactedOrdinary = 0
    /// (a) every rendered item, (b) ordinary items, SRC-FIXTURE included, (c) SRC-FIXTURE alone (decision 8d).
    var everyItem = OCRErrorRates()
    var ordinary = OCRErrorRates()
    var fixture = OCRErrorRates()
    var kinds = OCRItemKinds()
}

/// One setting's cells and totals.
struct OCRSettingTally {
    let cells: [CellKey: OCRCell]
    let totals: OCRSettingTotals
}

enum OCRTally {
    /// A secret unit's state while its members are read: whether any own-category span is scoreable, and whether
    /// every scoreable one so far is masked.
    private struct SecretUnit {
        var scoreable = false
        var allMasked = true
    }

    /// Running sums for one cell.
    private struct Accumulator {
        var secret = OCRSecretCell()
        var items = 0
        var alteredItems = 0
        var overRedactedItems = 0
        var policy = OCRPolicyCell()
        var secretUnits: [[UInt32]: SecretUnit] = [:]
        /// For an ordinary or policy cell: per skeleton, whether any member item is altered.
        var alteredUnits: [[UInt32]: Bool] = [:]
        /// For a policy cell: the skeletons with a policy span tagged exact or spacing-only.
        var policyScoredUnits = Set<[UInt32]>()
    }

    /// The cells and totals of one setting from its scored items; `harnessErrors` items were not scored.
    static func make(_ items: [OCRScoredItem], harnessErrors: Int) -> OCRSettingTally {
        var cells: [CellKey: Accumulator] = [:]
        var totals = OCRSettingTotals()
        totals.harnessErrors = harnessErrors
        totals.images = items.count + harnessErrors
        totals.scoredItems = items.count
        for item in items {
            addTotals(item, to: &totals)
            let templateKey = CellKey.of(category: item.templateCategory, templateRow: item.templateRow)
            var template = cells[templateKey] ?? Accumulator()
            template.items += 1
            if item.altered {
                template.alteredItems += 1
            }
            if item.overRedacted {
                template.overRedactedItems += 1
            }
            switch CellKind(category: item.templateCategory) {
            case .covered, .knownGap, .other:
                addSecretTemplateItem(item, to: &template)
            case .ordinary:
                precondition(item.spans.isEmpty, "an ordinary item holds no span")
                template.alteredUnits[item.unitKey] = (template.alteredUnits[item.unitKey] ?? false) || item.altered
            case .policy:
                template.alteredUnits[item.unitKey] = (template.alteredUnits[item.unitKey] ?? false) || item.altered
                for span in item.spans {
                    precondition(span.kind == .policy, "a policy template holds policy spans only")
                    template.policy.tags.add(span.result.tag)
                    if span.result.isScored {
                        template.policy.scored.add(span.result.output)
                        template.policyScoredUnits.insert(item.unitKey)
                    }
                }
            }
            cells[templateKey] = template
            for span in item.spans where span.kind == .secret {
                precondition(CellKind(category: span.category).isSecret, "a secret span has a secret category")
                let spanKey = CellKey.of(category: span.category, templateRow: item.templateRow)
                var cell = cells[spanKey] ?? Accumulator()
                addSecretSpan(span.result, downscaled: item.downscaled, to: &cell.secret)
                cells[spanKey] = cell
            }
        }
        var result: [CellKey: OCRCell] = [:]
        for (key, accumulator) in cells {
            result[key] = finish(key, accumulator)
        }
        return OCRSettingTally(cells: result, totals: totals)
    }

    /// The pooled cells: each key's cells summed over the settings, counts only (decision 8c).
    static func pooled(_ tallies: [OCRSettingTally]) -> [CellKey: OCRCell] {
        var pooled: [CellKey: OCRCell] = [:]
        for tally in tallies {
            for (key, cell) in tally.cells {
                pooled[key] = pooled[key].map { $0 + cell } ?? cell
            }
        }
        for (key, cell) in pooled {
            if case .secret(var secret) = cell {
                secret.severities = []
                pooled[key] = .secret(secret)
            }
        }
        return pooled
    }

    private static func addTotals(_ item: OCRScoredItem, to totals: inout OCRSettingTotals) {
        totals.kinds.add(item.templateCategory)
        if item.downscaled {
            totals.downscaled += 1
            totals.effectiveScales.append(item.effectiveScale)
        }
        if item.layout.rowReadAsSeveral {
            totals.rowReadAsSeveral += 1
        }
        if item.layout.outOfOrder {
            totals.outOfOrder += 1
        }
        if item.layout.noObservation {
            totals.noObservation += 1
        }
        totals.everyItem.add(item)
        guard CellKind(category: item.templateCategory) == .ordinary else {
            return
        }
        totals.ordinaryItems += 1
        if item.overRedacted {
            totals.overRedactedOrdinary += 1
        }
        totals.ordinary.add(item)
        if ScalarString(item.templateCategory) == ScalarString(Categories.projectSource) {
            totals.fixture.add(item)
        }
    }

    /// The template side of a secret item: its unit's state from its untagged spans tagged exact or spacing-only.
    private static func addSecretTemplateItem(_ item: OCRScoredItem, to template: inout Accumulator) {
        var unit = template.secretUnits[item.unitKey] ?? SecretUnit()
        for span in item.spans {
            precondition(span.kind == .secret, "a secret template holds secret spans only")
            guard !span.tagged else {
                continue
            }
            precondition(ScalarString(span.category) == ScalarString(item.templateCategory),
                         "an untagged span has its template's category")
            guard span.result.isScored else {
                continue
            }
            unit.scoreable = true
            if span.result.output != .masked {
                unit.allMasked = false
            }
        }
        template.secretUnits[item.unitKey] = unit
    }

    private static func addSecretSpan(_ result: OCRSpanResult, downscaled: Bool, to cell: inout OCRSecretCell) {
        cell.tags.add(result.tag)
        if result.isScored {
            cell.scored.add(result.output)
            if let severity = result.severity {
                cell.severities.append(severity)
            }
        }
        switch result.tag {
        case .exact:
            cell.exact.add(result.output)
        case .spacingOnly:
            cell.spacingOnly.add(result.output)
        case .split:
            cell.split.add(result.output)
        case .misread:
            cell.misread.add(result.output)
        case .notRead:
            break
        }
        cell.folded.add(result.folded)
        if result.exposedOnlyWhenFolded {
            cell.exposedOnlyWhenFolded += 1
        }
        guard downscaled else {
            return
        }
        cell.downscaledSpans += 1
        if result.isScored {
            cell.downscaledScored += 1
            if result.output == .masked {
                cell.downscaledMasked += 1
            }
        }
    }

    private static func finish(_ key: CellKey, _ accumulator: Accumulator) -> OCRCell {
        let kind = CellKind(category: key.category.text)
        switch kind {
        case .covered, .knownGap, .other:
            var cell = accumulator.secret
            cell.kind = kind
            let units = Array(accumulator.secretUnits.values)
            cell.scoredUnits = units.filter(\.scoreable).count
            cell.unitsAllMasked = units.filter { $0.scoreable && $0.allMasked }.count
            cell.unitsWithNoScoreableSpan = units.filter { !$0.scoreable }.count
            return .secret(cell)
        case .ordinary:
            let isFixture = key.category == ScalarString(Categories.projectSource)
            let flags = Array(accumulator.alteredUnits.values)
            return .ordinary(OCROrdinaryCell(
                items: accumulator.items,
                alteredItems: accumulator.alteredItems,
                units: isFixture ? nil : flags.count,
                unitsWithAltered: isFixture ? nil : flags.filter { $0 }.count,
                overRedactedItems: accumulator.overRedactedItems
            ))
        case .policy:
            var cell = accumulator.policy
            let flags = Array(accumulator.alteredUnits.values)
            cell.items = accumulator.items
            cell.alteredItems = accumulator.alteredItems
            cell.units = flags.count
            cell.unitsWithAltered = flags.filter { $0 }.count
            cell.scoredUnits = accumulator.policyScoredUnits.count
            return .policy(cell)
        }
    }
}
