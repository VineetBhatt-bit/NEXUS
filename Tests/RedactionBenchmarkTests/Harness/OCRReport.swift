// Copyright (c) 2026 Vineet Bhatt
// The OCR path's report: one Markdown block per setting, one pooled block and the run's failure list (harness step 6;
// PROTOCOL.md, "Reporting", "Statistics" and "OCR rendering"; owner decisions 1, 4, 5, 8, 9, 11, 12, 13 and 14 of
// 2026-12-16 and the readings O1 to O3 of the same day). Deterministic, and it holds only setting names, font names,
// the Vision revision, the Mac model, the macOS version, the corpus hash, category IDs, rows, template IDs, shapes,
// counts and figures: never an item's text, a span's text, Vision's text or a redactor's output. It reuses Report's
// number formats and key order and Stats, and changes neither.

import Foundation

/// What every setting's header records.
struct OCRRunSetup {
    let macModel: String
    /// `ProcessInfo.operatingSystemVersionString`.
    let systemVersion: String
    let corpusHash: String
    let revision: Int
    let fonts: OCRFonts
}

enum OCRReport {
    // MARK: - One setting

    static func markdown(setting: OCRSetting, tally: OCRSettingTally, setup: OCRRunSetup) -> String {
        let cells = tally.cells
        let keys = Report.sorted(Array(cells.keys))
        let covered = keys.filter { cells[$0]?.kind == .covered }
        let knownGap = keys.filter { cells[$0]?.kind == .knownGap }
        let other = keys.filter { cells[$0]?.kind == .other }
        let secret = covered + knownGap + other
        var lines: [String] = []
        lines += header(setting: setting, totals: tally.totals, setup: setup)
        lines += totalsSection(tally.totals)
        lines += errorRateSection(tally.totals)
        lines += secretSection("Covered categories", covered, cells)
        lines += severitySection(secret, cells)
        lines += recallByTagSection(secret, cells)
        lines += confusableSection(secret, cells)
        lines += downscaledSection(secret, cells)
        lines += secretSection("Known-gap categories", knownGap, cells)
        if !other.isEmpty {
            lines += secretSection("Other categories", other, cells)
        }
        lines += ordinarySection(keys.filter { cells[$0]?.kind == .ordinary }, cells)
        lines += policySection(keys.filter { cells[$0]?.kind == .policy }, cells)
        lines += cardLikeSection(cells)
        lines += notes
        return lines.joined(separator: "\n") + "\n"
    }

    private static func header(setting: OCRSetting, totals: OCRSettingTotals, setup: OCRRunSetup) -> [String] {
        let font = setup.fonts.font(setting.face)
        let kinds = totals.kinds
        let counts = [
            "covered \(kinds.covered)",
            "known gap \(kinds.knownGap)",
            "ordinary \(kinds.ordinary)",
            "project source (SRC-FIXTURE) \(kinds.projectSource)",
            "policy-dependent \(kinds.policy)",
            "other \(kinds.other)"
        ]
        let margin = Int(OCRRenderer.margin)
        return [
            "# Redaction benchmark run: the OCR path, setting `\(setting.name)`",
            "",
            "- Setting: `\(setting.name)`. Font: PostScript name `\(OCRFonts.postScriptName(font))`, family "
                + "`\(OCRFonts.familyName(font))`, at \(Int(OCRRenderer.pointSize)) pt. Theme: \(setting.theme.name), "
                + "text \(setting.theme.text.hex) on \(setting.theme.background.hex). Scale: \(setting.scale)x. "
                + "Margins: \(margin) pt on every side (\(margin * setting.scale) px).",
            "- Rendering: one Core Text line (`CTLineDraw`) per source line, into a 32BGRA sRGB pixel buffer, with "
                + "antialiasing on and font smoothing at the system default; text is never wrapped or clipped. Tabs "
                + "are left to Core Text's default tab stops, not expanded. A frame wider than "
                + "\(OCRRenderer.frameCap) px is drawn at full size and downscaled to \(OCRRenderer.frameCap) px wide "
                + "(Core Graphics, high interpolation). These are synthetic renders, not captures of real screens.",
            "- Vision: the app's request (`ScreenText.recognize`: accurate, no language correction, automatic "
                + "language detection) on the whole image, revision \(setup.revision); the output is "
                + "`ScreenStructure.describe`'s redacted text for the same lines.",
            "- Mac model: `\(setup.macModel)`. macOS: `\(setup.systemVersion)`.",
            "- Corpus hash asserted: `\(setup.corpusHash)`.",
            "- Scored items by kind: " + counts.joined(separator: ", ") + "; \(kinds.total) in all. Harness errors: "
                + "\(totals.harnessErrors).",
            "- Development split, descriptive only. A proportion is given as its counts, a percentage with one "
                + "decimal and its 95 % Wilson score interval (z = 1.96), per setting. A cell with n = 0 shows "
                + "\"n = 0\" and no proportion. Medians and maxima summarise values per span or per item; they are "
                + "not proportions and have no interval.",
            ""
        ]
    }

    private static func totalsSection(_ totals: OCRSettingTotals) -> [String] {
        var downscaled = "- Downscaled images: \(totals.downscaled)"
        if let low = totals.effectiveScales.min(), let median = Stats.median(totals.effectiveScales) {
            downscaled += " (effective scale: minimum \(scale(low)), median \(scale(median)) px per pt)"
        }
        return [
            "## Setting totals",
            "",
            "- Images: \(totals.images) (scored \(totals.scoredItems), harness errors \(totals.harnessErrors)).",
            downscaled + ".",
            "- Items with a source line read as more than one observation: \(totals.rowReadAsSeveral).",
            "- Items with observations out of top-to-bottom, left-to-right order: \(totals.outOfOrder).",
            "- Items with no observation: \(totals.noObservation).",
            "- Over-redaction: ordinary items (ORD-* and SRC-FIXTURE) whose output holds more mask strings than "
                + "Vision's joined text: " + Report.proportion(totals.overRedactedOrdinary, totals.ordinaryItems) + ".",
            ""
        ]
    }

    private static func errorRateSection(_ totals: OCRSettingTotals) -> [String] {
        let columns = [
            "Items", "n", "Median", "90th percentile", "n without whitespace", "Median without whitespace",
            "90th percentile without whitespace", "Left out (no non-whitespace scalar)"
        ]
        let groups: [(String, OCRErrorRates)] = [
            ("Every rendered item", totals.everyItem),
            ("Ordinary items (ORD-* and SRC-FIXTURE)", totals.ordinary),
            ("SRC-FIXTURE", totals.fixture)
        ]
        let rows = groups.map { name, rates -> [String] in
            [
                name,
                "\(rates.rates.count)",
                Stats.median(rates.rates).map(Report.percent) ?? "-",
                Stats.nearestRankPercentile(rates.rates, 90).map(Report.percent) ?? "-",
                "\(rates.ratesWithoutWhitespace.count)",
                Stats.median(rates.ratesWithoutWhitespace).map(Report.percent) ?? "-",
                Stats.nearestRankPercentile(rates.ratesWithoutWhitespace, 90).map(Report.percent) ?? "-",
                "\(rates.leftOut)"
            ]
        }
        let note = "The Levenshtein distance between Vision's joined text and the source item, in Unicode scalars "
            + "after NFC, over the source's length; without whitespace, every whitespace scalar is removed from both "
            + "first. The 90th percentile is the nearest-rank value."
        return section("Character error rate", columns: columns, rows: rows, notes: [note])
    }

    private static let secretColumns = [
        "Category", "Row", "Spans", "Exact", "Split", "Spacing-only", "Misread", "Not read", "Scored", "Masked",
        "Partly exposed", "Exposed", "Span recall [95 %]", "Scored templates", "No scoreable span", "All masked",
        "Template recall [95 %]", "Low n"
    ]

    private static func secretSection(_ title: String, _ keys: [CellKey], _ cells: [CellKey: OCRCell]) -> [String] {
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.secret else {
                continue
            }
            var row = [key.category.text, rowName(key.row), "\(cell.spans)"]
            row += tagFields(cell.tags)
            row += scoredFields(cell)
            row.append(Report.proportion(cell.scored.masked, cell.scored.total))
            row += ["\(cell.scoredUnits)", "\(cell.unitsWithNoScoreableSpan)", "\(cell.unitsAllMasked)"]
            row.append(Report.proportion(cell.unitsAllMasked, cell.scoredUnits))
            row.append(lowN(cell.isLowN))
            rows.append(row)
        }
        return section(title, columns: secretColumns, rows: rows, notes: [])
    }

    private static func severitySection(_ keys: [CellKey], _ cells: [CellKey: OCRCell]) -> [String] {
        let columns = [
            "Category", "Row", "Partly exposed", "Longest run (median, max)", "Covered by runs of 4+ (median, max)",
            "Longest run share (median, max)"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.secret, let severity = cell.severity else {
                continue
            }
            rows.append([
                key.category.text,
                rowName(key.row),
                "\(cell.scored.partlyExposed)",
                Report.number(severity.longestRun.median) + ", " + Report.number(severity.longestRun.max),
                Report.percent(severity.coveredShare.median) + ", " + Report.percent(severity.coveredShare.max),
                Report.percent(severity.longestShare.median) + ", " + Report.percent(severity.longestShare.max)
            ])
        }
        let note = "Over the partly exposed spans among those tagged exact or spacing-only; rows with none are left "
            + "out."
        return section("Exposure severity", columns: columns, rows: rows, notes: [note])
    }

    /// PROTOCOL.md, "Reporting": recall by tag on the OCR path, one line per secret row with any span.
    private static func recallByTagSection(_ keys: [CellKey], _ cells: [CellKey: OCRCell]) -> [String] {
        let columns = [
            "Category", "Row", "Exact n", "Exact masked", "Spacing-only n", "Spacing-only masked", "Split n",
            "Split masked / partly / exposed", "Split recall [95 %]", "Misread n", "Misread masked / partly / exposed",
            "Misread recall [95 %]"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.secret, cell.spans > 0 else {
                continue
            }
            var row = [key.category.text, rowName(key.row)]
            row += exactAndSpacingFields(cell)
            row += ["\(cell.tags.split)", outcomes(cell.split)]
            row.append(Report.proportion(cell.split.masked, cell.split.total))
            row += ["\(cell.tags.misread)", outcomes(cell.misread)]
            row.append(Report.proportion(cell.misread.masked, cell.misread.total))
            rows.append(row)
        }
        let note = "Exact and spacing-only spans are counts only here: their combined recall is the headline span "
            + "recall of the category tables (decision 8a). Split and misread recall are the masked spans among those "
            + "so tagged, scored with line breaks removed, and are not in the headline. Spans not read by OCR have no "
            + "output outcome and are counted under \"Not read\" in the category tables. Rows with no span are left "
            + "out."
        return section("Recall by tag", columns: columns, rows: rows, notes: [note])
    }

    private static func confusableSection(_ keys: [CellKey], _ cells: [CellKey: OCRCell]) -> [String] {
        let columns = [
            "Category", "Row", "Spans", "Folded masked", "Folded partly exposed", "Folded exposed",
            "Exposed only after removing whitespace and folding"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.secret else {
                continue
            }
            rows.append([
                key.category.text,
                rowName(key.row),
                "\(cell.spans)",
                "\(cell.folded.masked)",
                "\(cell.folded.partlyExposed)",
                "\(cell.folded.exposed)",
                "\(cell.exposedOnlyWhenFolded)"
            ])
        }
        let note = "The secondary figure (O3): every span, whatever its tag, against the output with the mask string "
            + "replaced by U+0000, whitespace removed and the confusables folded, on both sides. Folding maps O and "
            + "0 to one symbol, l, 1 and I to one, S and 5 to one, and B and 8 to one (O/0, l/1/I, S/5, B/8). "
            + "\"Exposed only after removing whitespace and folding\" counts spans exposed here and not exposed as "
            + "their tag scores them; it includes spans whose only difference from the output is whitespace, which "
            + "need no folding."
        return section("Whitespace removed and confusables folded", columns: columns, rows: rows, notes: [note])
    }

    private static func downscaledSection(_ keys: [CellKey], _ cells: [CellKey: OCRCell]) -> [String] {
        let columns = [
            "Category", "Row", "Spans in downscaled images", "Scored", "Masked",
            "Span recall without downscaled images [95 %]"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.secret, cell.downscaledSpans > 0 else {
                continue
            }
            let masked = cell.scored.masked - cell.downscaledMasked
            let scored = cell.scored.total - cell.downscaledScored
            rows.append([
                key.category.text,
                rowName(key.row),
                "\(cell.downscaledSpans)",
                "\(cell.downscaledScored)",
                "\(cell.downscaledMasked)",
                Report.proportion(masked, scored)
            ])
        }
        let note = "Rows with a span in a downscaled image: those spans, how many were scored and masked, and the "
            + "span recall of the row's other images."
        return section("Spans in downscaled images", columns: columns, rows: rows, notes: [note])
    }

    private static func ordinarySection(_ keys: [CellKey], _ cells: [CellKey: OCRCell]) -> [String] {
        let columns = [
            "Category", "Items", "Templates", "Altered", "False alteration rate [95 %]",
            "Templates with an altered item", "Over-redacted items", "Low n"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.ordinary else {
                continue
            }
            var row = [key.category.text, "\(cell.items)", cell.units.map { "\($0)" } ?? "no templates"]
            row.append("\(cell.alteredItems)")
            row.append(Report.proportion(cell.alteredItems, cell.items))
            if let units = cell.units, let withAltered = cell.unitsWithAltered {
                row.append(Report.proportion(withAltered, units))
            } else {
                row.append("-")
            }
            row.append("\(cell.overRedactedItems)")
            row.append(lowN(cell.isLowN))
            rows.append(row)
        }
        let note = "Altered: the output differs in any byte from Vision's joined text (decisions 4 and 13); a "
            + "difference Vision made counts in the character error rate, not here."
        return section("Ordinary categories", columns: columns, rows: rows, notes: [note])
    }

    private static func policySection(_ keys: [CellKey], _ cells: [CellKey: OCRCell]) -> [String] {
        let columns = [
            "Category", "Items", "Altered", "Altered rate [95 %]", "Templates", "Policy spans", "Exact", "Split",
            "Spacing-only", "Misread", "Not read", "Kept (of exact and spacing-only)", "Kept share [95 %]", "Low n"
        ]
        var rows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.policy else {
                continue
            }
            let isExample = key.category.hasPrefix(Report.examplePrefix)
            var row = [key.category.text, "\(cell.items)", "\(cell.alteredItems)"]
            row.append(Report.proportion(cell.alteredItems, cell.items))
            row += ["\(cell.units)", "\(cell.tags.total)"]
            row += tagFields(cell.tags)
            row.append(isExample ? "\(cell.kept)/\(cell.scored.total)" : "-")
            row.append(isExample ? Report.proportion(cell.kept, cell.scored.total) : "-")
            row.append(lowN(cell.isLowN))
            rows.append(row)
        }
        let note = "The kept share is given for POL-EXAMPLE-* rows only: policy spans tagged exact or spacing-only "
            + "and left exposed as the policy says, a spacing-only span once whitespace is removed from both, over "
            + "the policy spans so tagged (decision 1). Spans Vision did not read are listed under \"Not read\". "
            + "POL-CARD-ROW-LIKE shows \"-\" there; its masked rate is given with the card-like rows."
        return section("Policy-dependent categories", columns: columns, rows: rows, notes: [note])
    }

    private static func cardLikeSection(_ cells: [CellKey: OCRCell]) -> [String] {
        let rowLike = cells[CellKey(category: "POL-CARD-ROW-LIKE", row: nil)]?.policy?.scored
        let masked = rowLike.map { Report.proportion($0.masked, $0.total) } ?? "n = 0"
        return [
            "## Card-like rows",
            "",
            "- Masked rate within card-like rows (POL-CARD-ROW-LIKE policy spans tagged exact or spacing-only; "
                + "decision 3): " + masked + ".",
            ""
        ]
    }

    private static let notes = [
        "## Notes",
        "",
        "- O1: on this path every line break is removed from span and text before every match, for every item. A "
            + "span tagged spacing-only is scored against the output with all whitespace removed from both, the "
            + "mask string replaced first.",
        "- O2: low n is judged on the scored figures of the setting: a secret category is low n with fewer than 30 "
            + "spans tagged exact or spacing-only or fewer than 5 templates with such a span of their own category; "
            + "a policy-dependent category with fewer than 30 policy spans so tagged or fewer than 5 templates with "
            + "at least one such span (decision 9); an ordinary category with fewer than 30 items.",
        "- O3: the table of spans with whitespace removed and confusables folded is a secondary figure and changes "
            + "no other figure.",
        "- Span recall is the masked spans among those tagged exact or spacing-only (decision 8a). A template with no "
            + "span of its own category so tagged is left out of template recall and counted under \"No scoreable "
            + "span\"; a template's split and misread spans are left out of it (decision 8b). Templates with equal "
            + "skeletons count as one (decision 11). A span Vision did not read is \"not read\", never masked.",
        "- The character error rate covers every rendered item, the fixture's included, and is also given for "
            + "ordinary items alone (decision 8d); medians and the nearest-rank percentile follow decision 5.",
        "- Layout counts assign each observation to the row whose band holds the vertical middle of its box, else "
            + "to the nearest band. An observation whose middle lies on an edge two bands share, or at equal "
            + "distance from two bands, is assigned to the upper band.",
        "- A spacing-only span's severity is measured on its text with whitespace removed, as its outcome is (O1).",
        "- A span in which Vision broke every run of 4 scalars (for example by inserting spaces) has a masked "
            + "baseline and is counted as not read (PROTOCOL.md, \"Metrics\"), so it is in no recall; it may then "
            + "appear in the table of spans with whitespace removed and confusables folded.",
        "- Development split, descriptive only. Intervals are per setting; pooled figures are counts only "
            + "(decision 8c, \"Statistics\").",
        ""
    ]

    // MARK: - Pooled

    /// The counts summed over the settings, with no interval (decision 8c).
    static func pooledMarkdown(settings: [OCRSetting], tallies: [OCRSettingTally], setup: OCRRunSetup) -> String {
        precondition(settings.count == tallies.count, "one tally per setting")
        let cells = OCRTally.pooled(tallies)
        let keys = Report.sorted(Array(cells.keys))
        let images = tallies.map(\.totals.images).reduce(0, +)
        let errors = tallies.map(\.totals.harnessErrors).reduce(0, +)
        let downscaled = tallies.map(\.totals.downscaled).reduce(0, +)
        var lines = [
            "# Redaction benchmark run: the OCR path, pooled over \(settings.count) settings",
            "",
            "- Settings: " + settings.map { "`\($0.name)`" }.joined(separator: ", ") + ".",
            "- Corpus hash asserted: `\(setup.corpusHash)`. Vision revision \(setup.revision).",
            "- Images \(images), harness errors \(errors), downscaled images \(downscaled).",
            "- Counts only, with no interval: the renderings of one span or template are not independent "
                + "(\"Statistics\"; decision 8c). Spans are counted as span-renderings and templates as "
                + "template-renderings.",
            ""
        ]
        let secretColumns = [
            "Category", "Row", "Span-renderings", "Exact", "Split", "Spacing-only", "Misread", "Not read", "Scored",
            "Masked", "Partly exposed", "Exposed", "Scored template-renderings", "All masked", "No scoreable span"
        ]
        var secretRows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.secret else {
                continue
            }
            var row = [key.category.text, rowName(key.row), "\(cell.spans)"]
            row += tagFields(cell.tags)
            row += scoredFields(cell)
            row += ["\(cell.scoredUnits)", "\(cell.unitsAllMasked)", "\(cell.unitsWithNoScoreableSpan)"]
            secretRows.append(row)
        }
        lines += section("Secret categories", columns: secretColumns, rows: secretRows, notes: [])
        let tagColumns = [
            "Category", "Row", "Exact n", "Exact masked", "Spacing-only n", "Spacing-only masked", "Split n",
            "Split masked / partly / exposed", "Misread n", "Misread masked / partly / exposed"
        ]
        var tagRows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.secret, cell.spans > 0 else {
                continue
            }
            var row = [key.category.text, rowName(key.row)]
            row += exactAndSpacingFields(cell)
            row += ["\(cell.tags.split)", outcomes(cell.split), "\(cell.tags.misread)", outcomes(cell.misread)]
            tagRows.append(row)
        }
        let tagNote = "Span-renderings by tag, summed over the settings, with no proportion. Rows with no span are "
            + "left out."
        lines += section("Recall by tag", columns: tagColumns, rows: tagRows, notes: [tagNote])
        let ordinaryColumns = [
            "Category", "Item-renderings", "Altered", "Over-redacted", "Template-renderings",
            "Template-renderings with an altered item"
        ]
        var ordinaryRows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.ordinary else {
                continue
            }
            ordinaryRows.append([
                key.category.text,
                "\(cell.items)",
                "\(cell.alteredItems)",
                "\(cell.overRedactedItems)",
                cell.units.map { "\($0)" } ?? "no templates",
                cell.unitsWithAltered.map { "\($0)" } ?? "-"
            ])
        }
        lines += section("Ordinary categories", columns: ordinaryColumns, rows: ordinaryRows, notes: [])
        let policyColumns = [
            "Category", "Item-renderings", "Altered", "Policy span-renderings", "Exact", "Split", "Spacing-only",
            "Misread", "Not read", "Scored", "Kept", "Masked"
        ]
        var policyRows: [[String]] = []
        for key in keys {
            guard let cell = cells[key]?.policy else {
                continue
            }
            var row = [key.category.text, "\(cell.items)", "\(cell.alteredItems)", "\(cell.tags.total)"]
            row += tagFields(cell.tags)
            row += ["\(cell.scored.total)", "\(cell.kept)", "\(cell.scored.masked)"]
            policyRows.append(row)
        }
        lines += section("Policy-dependent categories", columns: policyColumns, rows: policyRows, notes: [])
        return lines.joined(separator: "\n") + "\n"
    }

    // MARK: - The failure list

    /// One template span: its template's ID and its position among the template's spans.
    private struct SpanKey: Hashable {
        let templateID: ScalarString
        let index: Int
    }

    /// One span's counts in one setting.
    private struct SpanCounts {
        var scored = OutcomeCounts()
        var splitOrMisreadNotMasked = 0
    }

    /// The run's failure list over its settings, in their order. First, for each secret cell in the report's order,
    /// every template span with, in some setting, an instance tagged exact or spacing-only that is not masked, or an
    /// instance tagged split or misread that is not masked:
    /// `<category> <row|-> <template ID> <shape> <s1> ... <sK>`, where `sK` is
    /// `<masked>/<partly>/<exposed>|<split and misread not masked>|-` for setting K, the first three over the
    /// instances tagged exact or spacing-only. A span is listed in its own category's cell, as the report counts it.
    /// Then, for each ordinary and policy cell, every template with an altered item in some setting, and every
    /// altered project-source line by its item ID: `<category> - <template or item ID> - <s1> ... <sK>`, `sK` being
    /// `-/-/-|-|<altered items>`. Within a cell, templates come in corpus order and spans by position. The shape is
    /// `Shape.of`, as FailureList prints it. `templates` must hold the template of every non-fixture item.
    static func failureLines(_ settings: [[OCRScoredItem]], templates: [Template]) -> [String] {
        var templateByID: [ScalarString: Template] = [:]
        for template in templates {
            templateByID[ScalarString(template.id)] = template
        }
        let count = settings.count
        var spanCounts: [CellKey: [SpanKey: [SpanCounts]]] = [:]
        var spanFirst: [CellKey: [SpanKey: Int]] = [:]
        var itemAltered: [CellKey: [ScalarString: [Int]]] = [:]
        var itemFirst: [CellKey: [ScalarString: Int]] = [:]
        for (setting, items) in settings.enumerated() {
            for item in items {
                for (index, span) in item.spans.enumerated() where span.kind == .secret {
                    let cell = CellKey.of(category: span.category, templateRow: item.templateRow)
                    let key = SpanKey(templateID: ScalarString(item.templateID), index: index)
                    spanFirst[cell, default: [:]][key] = min(spanFirst[cell]?[key] ?? item.index, item.index)
                    var perSetting = spanCounts[cell]?[key] ?? [SpanCounts](repeating: SpanCounts(), count: count)
                    let result = span.result
                    if result.isScored {
                        perSetting[setting].scored.add(result.output)
                    } else if (result.tag == .split || result.tag == .misread) && result.output != .masked {
                        perSetting[setting].splitOrMisreadNotMasked += 1
                    }
                    spanCounts[cell, default: [:]][key] = perSetting
                }
                let kind = CellKind(category: item.templateCategory)
                guard kind == .ordinary || kind == .policy else {
                    continue
                }
                let cell = CellKey.of(category: item.templateCategory, templateRow: item.templateRow)
                let isFixture = ScalarString(item.templateCategory) == ScalarString(Categories.projectSource)
                let key = ScalarString(isFixture ? item.itemID : item.templateID)
                itemFirst[cell, default: [:]][key] = min(itemFirst[cell]?[key] ?? item.index, item.index)
                var altered = itemAltered[cell]?[key] ?? [Int](repeating: 0, count: count)
                if item.altered {
                    altered[setting] += 1
                }
                itemAltered[cell, default: [:]][key] = altered
            }
        }
        var lines: [String] = []
        for cell in Report.sorted(Array(spanCounts.keys)) {
            let first = spanFirst[cell] ?? [:]
            let keys = (spanCounts[cell] ?? [:]).keys.sorted { left, right in
                let leftFirst = first[left] ?? 0
                let rightFirst = first[right] ?? 0
                return leftFirst != rightFirst ? leftFirst < rightFirst : left.index < right.index
            }
            for key in keys {
                guard let perSetting = spanCounts[cell]?[key] else {
                    continue
                }
                let failed = perSetting.contains { counts in
                    counts.scored.masked < counts.scored.total || counts.splitOrMisreadNotMasked > 0
                }
                guard failed else {
                    continue
                }
                let fields = perSetting.map { counts in
                    let scored = counts.scored
                    let outcomes = "\(scored.masked)/\(scored.partlyExposed)/\(scored.exposed)"
                    return outcomes + "|\(counts.splitOrMisreadNotMasked)|-"
                }
                let shape = spanShape(key, templateByID)
                let head = "\(cell.category.text) \(rowName(cell.row)) \(key.templateID.text) \(shape) "
                lines.append(head + fields.joined(separator: " "))
            }
        }
        for cell in Report.sorted(Array(itemAltered.keys)) {
            let first = itemFirst[cell] ?? [:]
            let keys = (itemAltered[cell] ?? [:]).keys.sorted { (first[$0] ?? 0) < (first[$1] ?? 0) }
            for key in keys {
                guard let altered = itemAltered[cell]?[key], altered.contains(where: { $0 > 0 }) else {
                    continue
                }
                let fields = altered.map { "-/-/-|-|\($0)" }
                let head = "\(cell.category.text) \(rowName(cell.row)) \(key.text) - "
                lines.append(head + fields.joined(separator: " "))
            }
        }
        return lines
    }

    private static func spanShape(_ key: SpanKey, _ templates: [ScalarString: Template]) -> String {
        guard let template = templates[key.templateID] else {
            preconditionFailure("no template for a scored span of \(key.templateID.text)")
        }
        let spans = template.item.spans
        precondition(key.index < spans.count, "a scored span the template does not have: \(key.templateID.text)")
        return Shape.of(spans[key.index])
    }

    // MARK: - Formatting

    /// Scored spans and their output outcomes.
    private static func scoredFields(_ cell: OCRSecretCell) -> [String] {
        let scored = cell.scored
        return ["\(cell.tags.scored)", "\(scored.masked)", "\(scored.partlyExposed)", "\(scored.exposed)"]
    }

    /// Exact n and masked, then spacing-only n and masked: counts only (decision 8a).
    private static func exactAndSpacingFields(_ cell: OCRSecretCell) -> [String] {
        ["\(cell.tags.exact)", "\(cell.exact.masked)", "\(cell.tags.spacingOnly)", "\(cell.spacingOnly.masked)"]
    }

    private static func tagFields(_ tags: OCRTagCounts) -> [String] {
        ["\(tags.exact)", "\(tags.split)", "\(tags.spacingOnly)", "\(tags.misread)", "\(tags.notRead)"]
    }

    private static func outcomes(_ counts: OutcomeCounts) -> String {
        "\(counts.masked) / \(counts.partlyExposed) / \(counts.exposed)"
    }

    private static func scale(_ value: Double) -> String {
        String(format: "%.3f", value)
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
}
