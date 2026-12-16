// Copyright (c) 2026 Vineet Bhatt
// The run report of one path (harness step 4; PROTOCOL.md, "Reporting" and "Statistics"; owner decisions 1, 3, 9, 10,
// 12 and 14 of 2026-12-16). It is Markdown, deterministic, and holds only the path, the corpus hash, category IDs,
// rows, counts and figures: never an item's text, a span's text or a redactor's output. The OCR path and OTHER cells
// are reported in later steps.

import Foundation

/// Scored items by the kind of their template, for a report's header. A secret cell counts spans and templates, not
/// items, so these counts come from the items themselves.
struct ItemKindCounts: Equatable {
    var covered = 0
    var knownGap = 0
    var ordinary = 0
    /// SRC-FIXTURE items, which are ordinary but have no template.
    var projectSource = 0
    var policy = 0
    var other = 0

    init(_ items: [ScoredItem]) {
        for item in items {
            if ScalarString(item.templateCategory) == ScalarString(Categories.projectSource) {
                projectSource += 1
                continue
            }
            switch CellKind(category: item.templateCategory) {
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

    var total: Int {
        covered + knownGap + ordinary + projectSource + policy + other
    }
}

enum Report {
    /// The card-like figures (decision 3): the corpus's card-like rows over its card rows, from
    /// `CardLike.corpusShare`, and the count of 100,000 random rows that are card-like, from
    /// `CardLike.exactShareCount`.
    typealias CardLikeFigures = (corpusShare: (cardLike: Int, rows: Int), exactCount: Int)

    /// The rows of four random groups that `CardLike.exactShareCount` counts over.
    static let randomRows = 100_000

    /// The label decision 3 gives the corpus's own card-like share.
    static let corpusShareLabel = "set by the templates written; not comparable with 3 %"

    /// The label decision 1 gives the example-line rows on the prompt and screen-to-prompt paths.
    static let maskedByDesign = "masked by design"

    /// The policy categories that carry a kept share and, on those paths, the "masked by design" label.
    static let examplePrefix = "POL-EXAMPLE-"

    /// The report of one path from its scored items: their cells and their counts by kind.
    static func markdown(
        path: HarnessPath,
        items: [ScoredItem],
        corpusHash: String,
        cardLike: CardLikeFigures?
    ) -> String {
        markdown(
            path: path,
            cells: Tally.make(items),
            itemCounts: ItemKindCounts(items),
            corpusHash: corpusHash,
            cardLike: cardLike
        )
    }

    /// The report of one path. Cells are listed by category, compared by Unicode scalars, then by row: none, bare,
    /// assigned.
    static func markdown(
        path: HarnessPath,
        cells: [CellKey: Cell],
        itemCounts: ItemKindCounts,
        corpusHash: String,
        cardLike: CardLikeFigures?
    ) -> String {
        let keys = sorted(Array(cells.keys))
        var lines: [String] = []
        lines += header(path: path, itemCounts: itemCounts, corpusHash: corpusHash)
        lines += secretSection("Covered categories", keys.filter { cells[$0]?.kind == .covered }, cells)
        lines += secretSection("Known-gap categories", keys.filter { cells[$0]?.kind == .knownGap }, cells)
        lines += ordinarySection(keys.filter { cells[$0]?.kind == .ordinary }, cells)
        lines += policySection(path: path, keys.filter { cells[$0]?.kind == .policy }, cells)
        if let cardLike {
            lines += cardLikeSection(cardLike, cells)
        }
        return lines.joined(separator: "\n") + "\n"
    }

    // MARK: - Sections

    private static func header(path: HarnessPath, itemCounts: ItemKindCounts, corpusHash: String) -> [String] {
        let counts = [
            "covered \(itemCounts.covered)",
            "known gap \(itemCounts.knownGap)",
            "ordinary \(itemCounts.ordinary)",
            "project source (SRC-FIXTURE) \(itemCounts.projectSource)",
            "policy-dependent \(itemCounts.policy)",
            "other \(itemCounts.other)"
        ]
        return [
            "# Redaction benchmark run: the \(path.name) path",
            "",
            "- Path: `\(path.name)`, scoring `\(path.functionName)`.",
            "- Corpus hash asserted: `\(corpusHash)`.",
            "- Items by kind: " + counts.joined(separator: ", ") + "; \(itemCounts.total) in all.",
            "- A proportion is given as its counts, a percentage with one decimal, and its 95 % Wilson score "
                + "interval (z = 1.96) in brackets. A cell with n = 0 shows \"n = 0\" and no proportion.",
            "- Three figures are given as counts and a percentage only, with no interval: the pooled collateral "
                + "share, because it is counted over characters, which are not independent; the corpus card-like "
                + "share, because the templates written set it; and the exact card-like share of random rows, "
                + "because it is exact. Every other proportion keeps its Wilson interval.",
            "- Medians and maxima (exposure severity, the collateral median) summarise values per span or per item; "
                + "they are not proportions and have no interval.",
            ""
        ]
    }

    private static func secretSection(_ title: String, _ keys: [CellKey], _ cells: [CellKey: Cell]) -> [String] {
        let columns = [
            "Category", "Row", "Spans", "Templates", "Masked", "Partly exposed", "Exposed", "Span recall",
            "Template recall", "Partial exposure", "Full exposure", "Longest run (median, max)",
            "Covered by runs of 4+ (median, max)", "Longest run share (median, max)", "Collateral (pooled)",
            "Collateral (median)", "Low n"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.secret else {
                continue
            }
            let spans = cell.spans
            let severity = cell.severity
            var row = [key.category.text, rowName(key.row)]
            row += ["\(spans.total)", "\(cell.units)", "\(spans.masked)", "\(spans.partlyExposed)", "\(spans.exposed)"]
            row.append(proportion(spans.masked, spans.total))
            row.append(proportion(cell.unitsAllMasked, cell.units))
            row.append(proportion(spans.partlyExposed, spans.total))
            row.append(proportion(spans.exposed, spans.total))
            row.append(severity.map { number($0.longestRun.median) + ", " + number($0.longestRun.max) } ?? "-")
            row.append(severity.map { percent($0.coveredShare.median) + ", " + percent($0.coveredShare.max) } ?? "-")
            row.append(severity.map { percent($0.longestShare.median) + ", " + percent($0.longestShare.max) } ?? "-")
            let pooled = cell.collateralShare.map { "\(cell.collateralLost)/\(cell.collateralTotal), " + percent($0) }
            row.append(pooled ?? "-")
            row.append(cell.collateralMedianShare.map(percent) ?? "-")
            row.append(lowN(cell.isLowN))
            rows.append(row)
        }
        return section(title, columns: columns, rows: rows, notes: [])
    }

    private static func ordinarySection(_ keys: [CellKey], _ cells: [CellKey: Cell]) -> [String] {
        let columns = [
            "Category", "Items", "Templates", "Altered", "False alteration rate", "Templates with an altered item",
            "Low n"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.ordinary else {
                continue
            }
            var row = [key.category.text, "\(cell.items)"]
            row.append(cell.units.map { "\($0)" } ?? "no templates")
            row.append("\(cell.alteredItems)")
            row.append(proportion(cell.alteredItems, cell.items))
            if let units = cell.units, let withAltered = cell.unitsWithAltered {
                row.append(proportion(withAltered, units))
            } else {
                row.append("-")
            }
            row.append(lowN(cell.isLowN))
            rows.append(row)
        }
        return section("Ordinary categories", columns: columns, rows: rows, notes: [])
    }

    /// The policy table. The kept share is for POL-EXAMPLE-* rows only, and on the prompt and screen-to-prompt paths
    /// only those rows are labelled "masked by design" (decision 1); POL-CARD-ROW-LIKE shows "-" for the kept share on
    /// every path and is never so labelled, its masked rate being a card-like figure (decision 3).
    private static func policySection(path: HarnessPath, _ keys: [CellKey], _ cells: [CellKey: Cell]) -> [String] {
        let byDesign = path.policyMaskedByDesign
        var columns = ["Category"]
        if byDesign {
            columns.append("Label")
        }
        columns += [
            "Items", "Altered", "Altered rate", "Policy spans (masked / partly / exposed)", "Kept share", "Low n"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.policy else {
                continue
            }
            let isExample = key.category.hasPrefix(examplePrefix)
            let spans = cell.policySpans
            var row = [key.category.text]
            if byDesign {
                row.append(isExample ? maskedByDesign : "")
            }
            row += ["\(cell.items)", "\(cell.alteredItems)"]
            row.append(proportion(cell.alteredItems, cell.items))
            row.append("\(spans.masked) / \(spans.partlyExposed) / \(spans.exposed)")
            row.append(isExample ? proportion(spans.exposed, spans.total) : "-")
            row.append(lowN(cell.isLowN))
            rows.append(row)
        }
        var notes = [
            "The kept share is given for POL-EXAMPLE-* rows only: their policy spans left exposed over all their "
                + "policy spans. POL-CARD-ROW-LIKE shows \"-\" there; its masked rate is given with the card-like "
                + "figures."
        ]
        if byDesign {
            notes.append(
                "On this path the POL-EXAMPLE-* rows are labelled \"masked by design\": their altered rate, their "
                    + "policy-span outcomes and their kept share count as neither recall nor error. POL-CARD-ROW-LIKE "
                    + "rows carry no such label."
            )
        }
        return section("Policy-dependent categories", columns: columns, rows: rows, notes: notes)
    }

    private static func cardLikeSection(_ figures: CardLikeFigures, _ cells: [CellKey: Cell]) -> [String] {
        let share = figures.corpusShare
        let corpusShare = share.rows == 0
            ? "n = 0"
            : "\(share.cardLike)/\(share.rows), " + percent(Double(share.cardLike) / Double(share.rows))
        let exact = "\(figures.exactCount)/\(randomRows), " + percent(Double(figures.exactCount) / Double(randomRows))
        let rowLike = cells[CellKey(category: "POL-CARD-ROW-LIKE", row: nil)]?.policy?.policySpans
        let masked = rowLike.map { proportion($0.masked, $0.total) } ?? "n = 0"
        return [
            "## Card-like rows",
            "",
            "- Card-like share of the card rows of the POL-CARD-ROW-LIKE and ORD-CARD-ROW items, counted per line: "
                + corpusShare + " (" + corpusShareLabel + ").",
            "- Exact card-like share of rows of four random groups from 0000 to 9999: " + exact
                + " (the figure compared with docs/CAPTURE.md's about 3 %).",
            "- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans): " + masked + ".",
            ""
        ]
    }

    private static func section(_ title: String, columns: [String], rows: [[String]], notes: [String]) -> [String] {
        var lines = ["## " + title, ""]
        for note in notes {
            lines += [note, ""]
        }
        guard !rows.isEmpty else {
            return lines + ["None.", ""]
        }
        lines.append(tableRow(columns))
        lines.append(tableRow(columns.map { _ in "---" }))
        lines += rows.map(tableRow)
        return lines + [""]
    }

    // MARK: - Formatting

    /// Keys by category scalars, then row: none, bare, assigned.
    static func sorted(_ keys: [CellKey]) -> [CellKey] {
        keys.sorted { left, right in
            let leftScalars = left.category.text.unicodeScalars.map(\.value)
            let rightScalars = right.category.text.unicodeScalars.map(\.value)
            if !leftScalars.elementsEqual(rightScalars) {
                return leftScalars.lexicographicallyPrecedes(rightScalars)
            }
            return rowRank(left.row) < rowRank(right.row)
        }
    }

    private static func rowRank(_ row: TemplateRow?) -> Int {
        switch row {
        case nil:
            return 0
        case .bare?:
            return 1
        case .assigned?:
            return 2
        }
    }

    private static func rowName(_ row: TemplateRow?) -> String {
        row?.rawValue ?? "-"
    }

    private static func lowN(_ isLowN: Bool) -> String {
        isLowN ? "low n" : ""
    }

    private static func tableRow(_ fields: [String]) -> String {
        "| " + fields.joined(separator: " | ") + " |"
    }

    /// A share as a percentage with one decimal, such as "37.5 %". A negative zero prints as 0.0.
    static func percent(_ share: Double) -> String {
        var value = share * 100
        if value == 0 {
            value = 0
        }
        return String(format: "%.1f %%", value)
    }

    /// A number with one decimal.
    static func number(_ value: Double) -> String {
        String(format: "%.1f", value == 0 ? 0 : value)
    }

    /// "x/n, p % [low %, high %]" with the 95 % Wilson interval, or "n = 0".
    static func proportion(_ successes: Int, _ trials: Int) -> String {
        guard let interval = Stats.wilson(successes: successes, trials: trials) else {
            return "n = 0"
        }
        let share = percent(Double(successes) / Double(trials))
        return "\(successes)/\(trials), \(share) [\(percent(interval.low)), \(percent(interval.high))]"
    }
}
