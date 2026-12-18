// Copyright (c) 2026 Vineet Bhatt
// What a held-out run prints (harness step 7, spec §3; PROTOCOL.md, "Statistics" with "Primary results" and "Gap and
// claim status, fixed now", "Categories" for OTHER, and "Reporting"): the claim-status wording, the OTHER groups and
// the documents. Counts per category only: the documents hold category IDs, OTHER-* IDs, fixed words and numbers,
// and HeldOutPrivacy checks them before anything is printed.

// MARK: - Claim status

/// The claim-status wording of PROTOCOL.md, "Gap and claim status, fixed now". It is decided by counts of templates on
/// the text path. A covered row "fails its documented claim" when the upper 95 % bound of its template recall is below
/// 1, "which means at least one template was missed"; that is decided by the counts, because Stats.wilson's upper bound
/// at k = n is 0.9999999999999999 in Double for some n (6, for one), not 1.
enum HeldOutClaims {
    /// A split written to show a gap closed needs at least this many templates for that gap.
    static let gapTemplatesNeeded = 10

    /// The status of a covered category and row with `n` templates, `allMasked` of them all masked.
    static func covered(templates n: Int, allMasked: Int) -> String {
        precondition(allMasked >= 0 && allMasked <= n, "all-masked templates outside 0...n")
        guard n > 0 else {
            return "n = 0"
        }
        if allMasked < n {
            return "fails its documented claim: at least one of \(n) templates missed; list it in docs/CAPTURE.md as a "
                + "gap in the same change as these results"
        }
        return "no template missed in \(n) templates"
    }

    /// The status of a known-gap category with `n` templates, `allMasked` of them all masked.
    static func knownGap(templates n: Int, allMasked: Int) -> String {
        precondition(allMasked >= 0 && allMasked <= n, "all-masked templates outside 0...n")
        guard n > 0 else {
            return "n = 0"
        }
        let notAllMasked = n - allMasked
        if notAllMasked > 0 {
            return "still open: \(notAllMasked) of \(n) templates not all masked"
        }
        if n < gapTemplatesNeeded {
            return "no miss observed in \(n) templates"
        }
        return "every one of \(n) templates masked; closed only if this split was written after the fix "
            + "(PROTOCOL.md, \"Gap and claim status\")"
    }

    /// The upper limit of the 95 % Wilson interval on the miss rate, the share of templates not all masked; with no
    /// misses that is z²/(n + z²). Nil for n = 0.
    static func missRateUpperLimit(templates n: Int, allMasked: Int) -> Double? {
        Stats.wilson(successes: n - allMasked, trials: n)?.high
    }

    /// The line a re-used run carries (PROTOCOL.md, "Run log").
    static func reusedLine(run number: Int) -> String {
        "Re-used runs do not count as held-out evidence: this is run \(number) of the split, and only its first run "
            + "counts as held-out (PROTOCOL.md, \"Run log\")."
    }

    /// The prefix of every claim status of a re-used run (run 2 or later).
    static func reusedPrefix(run number: Int) -> String {
        "re-used run \(number), not held-out evidence: "
    }

    /// A claim status as run `number` prints it: as it is for run 1, and after `reusedPrefix` for a re-used run, so
    /// that no claim-status line of a re-used run can be quoted without its label.
    static func status(_ status: String, run number: Int) -> String {
        number > 1 ? reusedPrefix(run: number) + status : status
    }
}

// MARK: - OTHER

/// OTHER templates grouped by the OTHER-* ID of Appendix A that their `shape` starts with, while the split is live
/// (PROTOCOL.md, "Categories" and Appendix A, "OTHER"). The shape itself is never printed. The ID is the shape's first
/// word, which ends at the first scalar no ID can hold, as the template reader reads it.
enum HeldOutOther {
    static let noListedID = "OTHER (no listed ID)"

    /// Appendix A's OTHER-* IDs in its order, then the group of shapes that start with none of them.
    static var groups: [String] {
        Categories.otherShapes + [noListedID]
    }

    static func group(ofShape shape: String?) -> String {
        guard let shape else {
            return noListedID
        }
        let isIDScalar: (Unicode.Scalar) -> Bool = { scalar in
            ("A"..."Z").contains(scalar) || ("0"..."9").contains(scalar) || scalar == "-"
        }
        let word = Array(shape.unicodeScalars.prefix(while: isIDScalar))
        for id in Categories.otherShapes where Array(id.unicodeScalars) == word {
            return id
        }
        return noListedID
    }

    struct Row {
        let group: String
        /// The group's cell, scored like any secret template; nil when the group has no OTHER item.
        let cell: SecretCell?
    }

    /// One row per group, in `groups` order, from the scored items of one path.
    static func rows(_ items: [ScoredItem], templates: [Template]) -> [Row] {
        var groupByTemplate: [ScalarString: String] = [:]
        for template in templates where ScalarString(template.category) == ScalarString(Categories.other) {
            groupByTemplate[ScalarString(template.id)] = group(ofShape: template.shape)
        }
        let otherItems = items.filter { ScalarString($0.templateCategory) == ScalarString(Categories.other) }
        let key = CellKey(category: Categories.other, row: nil)
        return groups.map { group in
            let members = otherItems.filter { item in
                let itemGroup = groupByTemplate[ScalarString(item.templateID)] ?? noListedID
                return ScalarString(itemGroup) == ScalarString(group)
            }
            return Row(group: group, cell: Tally.make(members)[key]?.secret)
        }
    }
}

// MARK: - The documents

/// What a held-out run prints (step 7 spec, §3): counts per category only, primary results first, the claim status,
/// OTHER in its own table, then the step-4 report of each path with the label added to every heading. No failure list
/// is printed while the split is live (PROTOCOL.md, "Reporting"). Report.markdown prints category IDs, rows, counts,
/// figures and the corpus hash, and no template ID, and leaves OTHER cells out.
enum HeldOutReport {
    static let beginMarker = "BENCHMARK-HELDOUT-BEGIN"
    static let endMarker = "BENCHMARK-HELDOUT-END"

    struct Input {
        let run: HeldOutLog.Run
        let corpus: HeldOutLog.Corpus
        let pathRuns: [HeldOutPathRun]
        /// The held-out file's templates, for the OTHER groups.
        let templates: [Template]
        let cardLike: Report.CardLikeFigures
    }

    /// `BENCHMARK-HELDOUT-BEGIN run k (label)` and the like.
    static func marker(_ word: String, run: HeldOutLog.Run) -> String {
        "\(word) run \(run.number) (\(run.label))"
    }

    /// The main document, then one document per path in `pathRuns` order. The text path must be among them.
    static func documents(_ input: Input) -> [String] {
        guard let text = input.pathRuns.first(where: { $0.path == .text }) else {
            preconditionFailure("a held-out run scores the text path")
        }
        let label = " (" + input.run.label + ")"
        var documents = [main(input, textItems: text.items, label: label)]
        for pathRun in input.pathRuns {
            let report = Report.markdown(
                path: pathRun.path,
                items: pathRun.items,
                corpusHash: input.corpus.hash,
                cardLike: input.cardLike
            )
            documents.append(labelled(report, label))
        }
        return documents
    }

    /// The text with `label` added to the end of every heading line.
    static func labelled(_ markdown: String, _ label: String) -> String {
        let lines = markdown.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            let text = String(String.UnicodeScalarView(line))
            return line.first == "#" ? text + label : text
        }
        return lines.joined(separator: "\n")
    }

    /// Every covered category of Appendix A in its order, each TOK-, WEBHOOK- and PEM- one in its bare and assigned
    /// rows.
    static var coveredKeys: [CellKey] {
        Categories.covered.flatMap { category -> [CellKey] in
            if Categories.hasTwoRows(category) {
                return [CellKey(category: category, row: .bare), CellKey(category: category, row: .assigned)]
            }
            return [CellKey(category: category, row: nil)]
        }
    }

    private static func main(_ input: Input, textItems: [ScoredItem], label: String) -> String {
        let cells = Tally.make(textItems)
        var lines = [marker(beginMarker, run: input.run)]
        lines += header(input, counts: ItemKindCounts(textItems), label: label)
        lines += primary(input.run, cells: cells, label: label)
        lines += claims(input.run, cells: cells, label: label)
        lines += other(textItems, templates: input.templates, label: label)
        lines += [
            "## Descriptive results" + label,
            "",
            "The \(input.pathRuns.count) path reports that follow use the step-4 report format, with the label added "
                + "to every heading. "
                + "All their figures are descriptive, except that the text path's covered template recall and "
                + "ordinary false alteration rate repeat the primary results. Known-gap and policy-dependent rows are "
                + "descriptive. The held-out split has no project-source fixture, so it has no SRC-FIXTURE rows. OTHER "
                + "is reported above, not in these tables.",
            ""
        ]
        return lines.joined(separator: "\n") + "\n"
    }

    private static func header(_ input: Input, counts: ItemKindCounts, label: String) -> [String] {
        let run = input.run
        let corpus = input.corpus
        let reused = run.number > 1
        let labelLine = reused
            ? "- Label: \(run.label). " + HeldOutClaims.reusedLine(run: run.number)
            : "- Label: \(run.label). This is the split's first run, the only run that counts as held-out "
                + "(PROTOCOL.md, \"Run log\")."
        let kinds = [
            "covered \(counts.covered)",
            "known gap \(counts.knownGap)",
            "ordinary \(counts.ordinary)",
            "project source (SRC-FIXTURE) \(counts.projectSource)",
            "policy-dependent \(counts.policy)",
            "other \(counts.other)"
        ]
        let paths = input.pathRuns.map { "`\($0.path.name)` (`\($0.path.functionName)`)" }
        return [
            "# Redaction benchmark, held-out split: run \(run.number)" + label,
            "",
            labelLine,
            "- Protocol version \(GateBaseline.currentProtocol). Run \(run.number) of the run log "
                + "\(HeldOutLog.relativePath); its entry was appended before any result was computed, so an aborted "
                + "run still counts.",
            "- Date: \(run.date). Commit: `\(run.commit)`; working tree clean.",
            "- Held-out corpus hash asserted: `\(corpus.hash)`, the hash recorded in the run log.",
            "- Seed: \(corpus.seed). Generator commit recorded with the hash: `\(corpus.generatorCommit)`. "
                + "Recorded: \(corpus.recorded).",
            "- Templates skipped as overlapping the development split: \(corpus.skippedForOverlap), as recorded. "
                + "Writer fixes before the hash: \(corpus.writerFixes).",
            "- Items by kind: " + kinds.joined(separator: ", ") + "; \(counts.total) in all.",
            "- Paths scored: " + paths.joined(separator: ", ") + ". The text path is the primary one; the others are "
                + "descriptive. The OCR path on the held-out split is not run by this mode.",
            "- Templates private until the split is retired: counts per category only. No template ID, shape, item, "
                + "value or output is printed, and there is no failure list while the split is live (PROTOCOL.md, "
                + "\"Reporting\").",
            "- A proportion is given as its counts, a percentage with one decimal, and its 95 % Wilson score interval "
                + "(z = 1.96) in brackets. A cell with n = 0 shows \"n = 0\" and no proportion. Low n follows "
                + "PROTOCOL.md, \"Statistics\".",
            ""
        ]
    }

    private static func primary(_ run: HeldOutLog.Run, cells: [CellKey: Cell], label: String) -> [String] {
        var lines = [
            "## Primary results" + label,
            "",
            "Only these two results may be quoted outside benchmarks/results/ (PROTOCOL.md, \"Statistics\", "
                + "\"Primary results\")."
        ]
        if run.number > 1 {
            lines.append(HeldOutClaims.reusedLine(run: run.number))
        }
        lines += [
            "",
            "### 1. Covered categories: text-path template recall" + label,
            "",
            "Templates are the unit. A template is all masked when every span of its own category, in every one of its "
                + "items, is masked on the text path; templates with equal skeletons count as one. The span counts "
                + "beside it are descriptive.",
            ""
        ]
        var coveredRows: [[String]] = []
        for key in coveredKeys {
            let cell = cells[key]?.secret
            let units = cell?.units ?? 0
            let allMasked = cell?.unitsAllMasked ?? 0
            let spans = cell?.spans ?? OutcomeCounts()
            var row = [key.category.text, key.row?.rawValue ?? "-", "\(units)", "\(allMasked)"]
            row.append(Report.proportion(allMasked, units))
            row.append("\(spans.total)")
            row.append("\(spans.masked) / \(spans.partlyExposed) / \(spans.exposed)")
            row.append((cell?.isLowN ?? true) ? "low n" : "")
            coveredRows.append(row)
        }
        let coveredColumns = [
            "Category", "Row", "Templates", "All masked", "Template recall", "Spans",
            "Masked / partly exposed / exposed", "Low n"
        ]
        lines += table(coveredColumns, coveredRows)
        lines += [
            "",
            "### 2. Ordinary categories: text-path false alteration rate" + label,
            "",
            "The rate and its interval are over items, so the interval is descriptive: items from one template are "
                + "correlated (PROTOCOL.md, \"Statistics\"). The templates, and the templates with an altered item, "
                + "are beside it.",
            ""
        ]
        var ordinaryRows: [[String]] = []
        for category in Categories.ordinary {
            let cell = cells[CellKey(category: category, row: nil)]?.ordinary
            let items = cell?.items ?? 0
            let altered = cell?.alteredItems ?? 0
            let units = cell?.units ?? 0
            let withAltered = cell?.unitsWithAltered ?? 0
            var row = [category, "\(items)", "\(altered)", Report.proportion(altered, items), "\(units)"]
            row.append(Report.proportion(withAltered, units))
            row.append((cell?.isLowN ?? true) ? "low n" : "")
            ordinaryRows.append(row)
        }
        let ordinaryColumns = [
            "Category", "Items", "Altered", "False alteration rate", "Templates", "Templates with an altered item",
            "Low n"
        ]
        lines += table(ordinaryColumns, ordinaryRows)
        return lines + [""]
    }

    private static func claims(_ run: HeldOutLog.Run, cells: [CellKey: Cell], label: String) -> [String] {
        var lines = [
            "## Claim status" + label,
            "",
            "The wording is that of PROTOCOL.md, \"Gap and claim status, fixed now\", decided on the text path by "
                + "templates."
        ]
        if run.number > 1 {
            lines.append(HeldOutClaims.reusedLine(run: run.number))
        }
        lines += [
            "",
            "### Covered categories" + label,
            "",
            "A covered category fails its documented claim when the upper 95 % bound of its template recall is below "
                + "1, which means at least one template was missed.",
            ""
        ]
        var coveredRows: [[String]] = []
        for key in coveredKeys {
            let cell = cells[key]?.secret
            let units = cell?.units ?? 0
            let allMasked = cell?.unitsAllMasked ?? 0
            let status = HeldOutClaims.covered(templates: units, allMasked: allMasked)
            let printed = HeldOutClaims.status(status, run: run.number)
            coveredRows.append([key.category.text, key.row?.rawValue ?? "-", "\(units)", printed])
        }
        lines += table(["Category", "Row", "Templates", "Status"], coveredRows)
        lines += [
            "",
            "### Known-gap categories" + label,
            "",
            "A template that is not all masked is a miss. The last figure is the upper limit of the 95 % Wilson "
                + "interval on the miss rate, which is 3.84/(n + 3.84) with no misses. A split written to show a gap "
                + "fixed needs at least \(HeldOutClaims.gapTemplatesNeeded) templates for that gap.",
            ""
        ]
        var gapRows: [[String]] = []
        for category in Categories.knownGap {
            let cell = cells[CellKey(category: category, row: nil)]?.secret
            let units = cell?.units ?? 0
            let allMasked = cell?.unitsAllMasked ?? 0
            let upper = HeldOutClaims.missRateUpperLimit(templates: units, allMasked: allMasked)
            var row = [category, "\(units)", "\(units - allMasked)", upper.map(Report.percent) ?? "n = 0"]
            let status = HeldOutClaims.knownGap(templates: units, allMasked: allMasked)
            row.append(HeldOutClaims.status(status, run: run.number))
            gapRows.append(row)
        }
        let gapColumns = ["Category", "Templates", "Not all masked", "Miss rate, upper 95 % limit", "Status"]
        lines += table(gapColumns, gapRows)
        return lines + [""]
    }

    private static func other(_ items: [ScoredItem], templates: [Template], label: String) -> [String] {
        var lines = [
            "## OTHER" + label,
            "",
            "OTHER is excluded from the covered-category claims (PROTOCOL.md, 'Categories'); shapes are printed only "
                + "after the split is retired.",
            "",
            "Each OTHER template is counted under the OTHER-* ID of Appendix A that its shape starts with, or under "
                + "\"\(HeldOutOther.noListedID)\". It is scored on the text path like any secret template, and its "
                + "figures are descriptive.",
            ""
        ]
        var rows: [[String]] = []
        for row in HeldOutOther.rows(items, templates: templates) {
            let units = row.cell?.units ?? 0
            let allMasked = row.cell?.unitsAllMasked ?? 0
            let spans = row.cell?.spans ?? OutcomeCounts()
            rows.append([
                row.group,
                "\(units)",
                "\(spans.total)",
                "\(spans.masked) / \(spans.partlyExposed) / \(spans.exposed)",
                Report.proportion(allMasked, units)
            ])
        }
        lines += table(["Group", "Templates", "Spans", "Masked / partly exposed / exposed", "Template recall"], rows)
        return lines + [""]
    }

    private static func table(_ columns: [String], _ rows: [[String]]) -> [String] {
        var lines = [tableRow(columns), tableRow(columns.map { _ in "---" })]
        lines += rows.map(tableRow)
        return lines
    }

    private static func tableRow(_ fields: [String]) -> String {
        "| " + fields.joined(separator: " | ") + " |"
    }
}
