// Copyright (c) 2026 Vineet Bhatt
// The OCR path's scoring of one item in one setting (harness step 6; PROTOCOL.md, "Outcome definitions", "Metrics"
// and its OCR paragraphs; owner decisions 1, 4, 8 and 13 of 2026-12-16 and the readings O1 and O3 of the same day).
// Pure: it takes Vision's observations as plain texts and boxes, the joined text J that the app redacts, the app's
// output O and the renderer's row bands. It calls no Vision, no AppKit and no redactor, and it changes nothing in
// SpanScoring: its matching core is its own, written over scalar arrays, and a test checks that it agrees with
// SpanScoring wherever no whitespace removal or folding is applied. Nothing here prints or returns any text.

import Foundation

/// One Vision observation as plain values: its top candidate's text and its normalized bounding box (Vision's
/// bottom-left origin). Two observations are equal when their texts have the same Unicode scalars and their boxes
/// are equal, never by Swift's canonical equivalence.
struct OCRObservation: Equatable {
    let text: String
    let bounds: CGRect

    static func == (left: OCRObservation, right: OCRObservation) -> Bool {
        left.text.unicodeScalars.elementsEqual(right.text.unicodeScalars) && left.bounds == right.bounds
    }
}

/// One rendered row's vertical band in normalized image coordinates (bottom-left origin), `yBottom <= yTop`.
struct RowBand: Equatable {
    let yBottom: Double
    let yTop: Double
}

/// How Vision's text holds a span before redaction (PROTOCOL.md, "Metrics", the OCR paragraphs). The five tags sum
/// to the spans.
enum OCRTag: Int, CaseIterable {
    case exact = 0
    case split = 1
    case spacingOnly = 2
    case misread = 3
    case notRead = 4

    /// Exact and spacing-only spans are the headline OCR recall's (decision 8a).
    var isScored: Bool {
        self == .exact || self == .spacingOnly
    }
}

/// One span's OCR figures.
struct OCRSpanResult: Equatable {
    let tag: OCRTag
    /// Against the output with line breaks removed, or, for a spacing-only span, with all whitespace removed (O1).
    let output: SpanOutcome
    /// Present exactly when `output` is partly exposed.
    let severity: Severity?
    /// Against the output with whitespace removed and the confusables folded, on both sides (O3).
    let folded: SpanOutcome

    var isScored: Bool {
        tag.isScored
    }

    var exposedOnlyWhenFolded: Bool {
        folded == .exposed && output != .exposed
    }
}

/// Vision's layout of one item against the rendered rows (decision 4).
struct OCRLayout: Equatable {
    /// Some row holds two or more observations.
    let rowReadAsSeveral: Bool
    /// In Vision's order, (row, minX) is not non-decreasing.
    let outOfOrder: Bool
    /// Vision returned no observation.
    let noObservation: Bool
}

/// One scored span of an item in one setting.
struct OCRScoredSpan {
    /// The span's own category: its tag's, or else its template's.
    let category: String
    let kind: GeneratedSpan.Kind
    let tagged: Bool
    let result: OCRSpanResult

    /// A policy span kept as the policy says (decision 1): tagged exact or spacing-only, and exposed in the output
    /// as that tag scores it. Spans with other tags are not in the kept share.
    var isKept: Bool {
        kind == .policy && result.isScored && result.output == .exposed
    }
}

/// One scored item in one setting. It holds IDs, categories, flags and figures only, never a text.
struct OCRScoredItem {
    /// The item's position in the corpus, fixture included.
    let index: Int
    let itemID: String
    let templateID: String
    let templateCategory: String
    let templateRow: TemplateRow?
    let unitKey: [UInt32]
    /// O differs from J in any UTF-8 byte.
    let altered: Bool
    /// O holds more mask strings than J.
    let overRedacted: Bool
    /// Nil only for an item with no scalar.
    let characterErrorRate: Double?
    /// Nil for an item with no non-whitespace scalar: left out of that figure and counted.
    let characterErrorRateWithoutWhitespace: Double?
    let layout: OCRLayout
    let downscaled: Bool
    let effectiveScale: Double
    let spans: [OCRScoredSpan]
}

enum OCRScoring {
    static let lineBreak: UInt32 = 0x0A

    // MARK: - Preparation: nfc, nl, ws, mask and fold of the spec's section 3

    /// The text's scalars after NFC.
    static func nfc(_ text: String) -> [UInt32] {
        text.precomposedStringWithCanonicalMapping.unicodeScalars.map(\.value)
    }

    /// Without U+000A.
    static func removingLineBreaks(_ scalars: [UInt32]) -> [UInt32] {
        scalars.filter { $0 != lineBreak }
    }

    /// Without every scalar whose `properties.isWhitespace` is true (U+000A included).
    static func removingWhitespace(_ scalars: [UInt32]) -> [UInt32] {
        scalars.filter { value in
            guard let scalar = Unicode.Scalar(value) else {
                return true
            }
            return !scalar.properties.isWhitespace
        }
    }

    /// Every occurrence of the mask string, case-sensitive, from left to right and without overlap, replaced by
    /// U+0000, which no span contains.
    static func replacingMask(_ scalars: [UInt32]) -> [UInt32] {
        let mask = SpanScoring.maskString.unicodeScalars.map(\.value)
        var result: [UInt32] = []
        result.reserveCapacity(scalars.count)
        var index = 0
        while index < scalars.count {
            if index + mask.count <= scalars.count && scalars[index..<index + mask.count].elementsEqual(mask) {
                result.append(0)
                index += mask.count
            } else {
                result.append(scalars[index])
                index += 1
            }
        }
        return result
    }

    /// O and 0 to one symbol, l, 1 and I to one, S and 5 to one, B and 8 to one: exactly these eight scalars, each
    /// class written as its digit. Every other scalar is kept, so case matters elsewhere.
    static func folding(_ scalars: [UInt32]) -> [UInt32] {
        scalars.map { value in
            switch value {
            case 0x4F, 0x30:
                return 0x30
            case 0x6C, 0x31, 0x49:
                return 0x31
            case 0x53, 0x35:
                return 0x35
            case 0x42, 0x38:
                return 0x38
            default:
                return value
            }
        }
    }

    /// The number of mask strings in the text, case-sensitive, from left to right and without overlap.
    static func maskCount(_ text: String) -> Int {
        let scalars = text.unicodeScalars.map(\.value)
        let mask = SpanScoring.maskString.unicodeScalars.map(\.value)
        var count = 0
        var index = 0
        while index + mask.count <= scalars.count {
            if scalars[index..<index + mask.count].elementsEqual(mask) {
                count += 1
                index += mask.count
            } else {
                index += 1
            }
        }
        return count
    }

    // MARK: - The matching core

    /// The outcome of prepared span scalars against prepared output scalars, as SpanScoring scores them: exposed if
    /// the span occurs in the output, masked if no run of min(4, |s|) consecutive span scalars occurs, partly exposed
    /// otherwise, with the severity then. An empty span occurs in every output and is exposed.
    static func core(span: [UInt32], output: [UInt32]) -> (outcome: SpanOutcome, severity: Severity?) {
        let severity = measure(span, in: output)
        if severity.longestRun == span.count {
            return (.exposed, nil)
        }
        if severity.longestRun < min(4, span.count) {
            return (.masked, nil)
        }
        return (.partlyExposed, severity)
    }

    /// For each end position j of the span, the longest run of the span ending at j that occurs in the output; the
    /// positions inside runs of 4 or more are the union of the runs of length 4 or more.
    private static func measure(_ span: [UInt32], in output: [UInt32]) -> Severity {
        var longest = [Int](repeating: 0, count: span.count)
        var previous = [Int](repeating: 0, count: output.count + 1)
        var current = [Int](repeating: 0, count: output.count + 1)
        for j in 0..<span.count {
            var best = 0
            for p in 0..<output.count {
                if span[j] == output[p] {
                    current[p + 1] = previous[p] + 1
                    best = max(best, current[p + 1])
                } else {
                    current[p + 1] = 0
                }
            }
            longest[j] = best
            swap(&previous, &current)
        }
        var covered = [Bool](repeating: false, count: span.count)
        for (end, run) in longest.enumerated() where run >= 4 {
            for position in (end - run + 1)...end {
                covered[position] = true
            }
        }
        let coveredCount = covered.filter { $0 }.count
        return Severity(longestRun: longest.max() ?? 0, coveredByRunsOf4: coveredCount, length: span.count)
    }

    /// The start offsets of every occurrence of `needle` in `haystack`. An empty needle occurs at 0.
    static func occurrences(of needle: [UInt32], in haystack: [UInt32]) -> [Int] {
        guard !needle.isEmpty else {
            return [0]
        }
        guard needle.count <= haystack.count else {
            return []
        }
        var starts: [Int] = []
        for start in 0...(haystack.count - needle.count) where haystack[start] == needle[0] {
            if haystack[start..<start + needle.count].elementsEqual(needle) {
                starts.append(start)
            }
        }
        return starts
    }

    // MARK: - One span

    /// The scalars without U+000A, and for each kept scalar whether a line break stood directly before it.
    private static func withBreaks(_ scalars: [UInt32]) -> (text: [UInt32], breakBefore: [Bool]) {
        var text: [UInt32] = []
        var breakBefore: [Bool] = []
        var pending = false
        for value in scalars {
            if value == lineBreak {
                pending = true
            } else {
                text.append(value)
                breakBefore.append(pending)
                pending = false
            }
        }
        return (text, breakBefore)
    }

    /// The span's tag against Vision's joined text J (spec section 3, steps 1 and 2). The span must keep a scalar
    /// once its line breaks are removed.
    static func tag(span: String, reference: String) -> OCRTag {
        let spanScalars = nfc(span)
        let referenceScalars = nfc(reference)
        let spanLines = withBreaks(spanScalars)
        let referenceLines = withBreaks(referenceScalars)
        let needle = spanLines.text
        precondition(!needle.isEmpty, "a span is never empty")
        if core(span: needle, output: referenceLines.text).outcome == .masked {
            return .notRead
        }
        let starts = occurrences(of: needle, in: referenceLines.text)
        for start in starts {
            // A J break between scalars k - 1 and k of the occurrence counts only where the span has one too.
            var onlyWhereTheSpanBreaks = true
            for k in 1..<needle.count where referenceLines.breakBefore[start + k] {
                if !spanLines.breakBefore[k] {
                    onlyWhereTheSpanBreaks = false
                    break
                }
            }
            if onlyWhereTheSpanBreaks {
                return .exact
            }
        }
        if !starts.isEmpty {
            return .split
        }
        if !occurrences(of: removingWhitespace(spanScalars), in: removingWhitespace(referenceScalars)).isEmpty {
            return .spacingOnly
        }
        return .misread
    }

    /// The span's output outcome as an exact, split, misread or not-read span is scored: line breaks removed from
    /// both, the mask replaced first. It is SpanScoring's multi-line outcome.
    static func lineOutcome(span: String, output: String) -> (outcome: SpanOutcome, severity: Severity?) {
        core(span: removingLineBreaks(nfc(span)), output: removingLineBreaks(replacingMask(nfc(output))))
    }

    /// The span's output outcome as a spacing-only span is scored (O1): all whitespace removed from both, the mask
    /// replaced before the whitespace is removed.
    static func spacingOutcome(span: String, output: String) -> (outcome: SpanOutcome, severity: Severity?) {
        core(span: removingWhitespace(nfc(span)), output: removingWhitespace(replacingMask(nfc(output))))
    }

    /// The folded outcome (O3), for every span whatever its tag: the mask replaced, whitespace removed and the
    /// confusables folded, on both sides.
    static func foldedOutcome(span: String, output: String) -> SpanOutcome {
        let spanScalars = folding(removingWhitespace(nfc(span)))
        let outputScalars = folding(removingWhitespace(replacingMask(nfc(output))))
        return core(span: spanScalars, output: outputScalars).outcome
    }

    /// One span's tag, output outcome and folded outcome, against J and O.
    static func spanResult(span: String, reference: String, output: String) -> OCRSpanResult {
        let tag = tag(span: span, reference: reference)
        let scored: (outcome: SpanOutcome, severity: Severity?)
        if tag == .spacingOnly {
            scored = spacingOutcome(span: span, output: output)
        } else {
            scored = lineOutcome(span: span, output: output)
        }
        return OCRSpanResult(
            tag: tag,
            output: scored.outcome,
            severity: scored.severity,
            folded: foldedOutcome(span: span, output: output)
        )
    }

    // MARK: - One item

    /// The most Characters `ScreenStructure.describe` keeps of its redacted text (ScreenAnalysis.swift,
    /// `String(text.prefix(12_000))`). J is not cut, so beyond it O would lose text that no redaction removed.
    static let describeLimit = 12_000

    /// True when O may have been cut by `describe`: J has more Characters than `describe` keeps, or O has reached
    /// the limit, as `String.prefix` counts them (grapheme clusters, not scalars). `describe` cuts its redacted text,
    /// which a mask can make longer than J, so J alone does not show a cut; an O of exactly the limit is counted too,
    /// because a cut O has exactly that length. Such an item is a harness error for its setting: O would be falsely
    /// altered and its later spans falsely masked. It is counted with the other harness errors and never scored.
    static func exceedsDescribeLimit(reference: String, output: String) -> Bool {
        reference.count > describeLimit || output.count >= describeLimit
    }

    /// O differs from J in any UTF-8 byte (decisions 4 and 13).
    static func isAltered(output: String, reference: String) -> Bool {
        SpanScoring.isAltered(output: output, reference: reference)
    }

    /// O holds more mask strings than J ("Metrics": over-redaction without OCR error).
    static func isOverRedacted(output: String, reference: String) -> Bool {
        maskCount(output) > maskCount(reference)
    }

    /// The Levenshtein distance between two scalar sequences, with unit costs.
    static func levenshtein(_ first: [UInt32], _ second: [UInt32]) -> Int {
        if first.isEmpty {
            return second.count
        }
        if second.isEmpty {
            return first.count
        }
        var previous = Array(0...second.count)
        var current = [Int](repeating: 0, count: second.count + 1)
        for (row, scalar) in first.enumerated() {
            current[0] = row + 1
            for column in 0..<second.count {
                let substitution = previous[column] + (scalar == second[column] ? 0 : 1)
                current[column + 1] = min(substitution, previous[column + 1] + 1, current[column] + 1)
            }
            swap(&previous, &current)
        }
        return previous[second.count]
    }

    /// Levenshtein(nfc(J), nfc(source)) / |nfc(source)|, or nil for a source with no scalar.
    static func characterErrorRate(reference: String, source: String) -> Double? {
        let sourceScalars = nfc(source)
        guard !sourceScalars.isEmpty else {
            return nil
        }
        return Double(levenshtein(nfc(reference), sourceScalars)) / Double(sourceScalars.count)
    }

    /// The same with all whitespace removed from both, or nil when the source has no non-whitespace scalar.
    static func characterErrorRateWithoutWhitespace(reference: String, source: String) -> Double? {
        let sourceScalars = removingWhitespace(nfc(source))
        guard !sourceScalars.isEmpty else {
            return nil
        }
        let referenceScalars = removingWhitespace(nfc(reference))
        return Double(levenshtein(referenceScalars, sourceScalars)) / Double(sourceScalars.count)
    }

    /// The row whose band holds `midY`, the first such from the top when two bands share an edge; else the nearest
    /// band by distance to the band, the first from the top on a tie.
    static func row(of midY: Double, in bands: [RowBand]) -> Int {
        precondition(!bands.isEmpty, "a rendered item has at least one row")
        if let inside = bands.firstIndex(where: { $0.yBottom <= midY && midY <= $0.yTop }) {
            return inside
        }
        var best = 0
        var bestDistance = Double.infinity
        for (index, band) in bands.enumerated() {
            let distance = midY < band.yBottom ? band.yBottom - midY : midY - band.yTop
            if distance < bestDistance {
                best = index
                bestDistance = distance
            }
        }
        return best
    }

    /// The layout counts of one item (spec section 3; decision 4).
    static func layout(_ observations: [OCRObservation], bands: [RowBand]) -> OCRLayout {
        guard !observations.isEmpty else {
            return OCRLayout(rowReadAsSeveral: false, outOfOrder: false, noObservation: true)
        }
        let rows = observations.map { row(of: Double($0.bounds.midY), in: bands) }
        var perRow: [Int: Int] = [:]
        for row in rows {
            perRow[row, default: 0] += 1
        }
        var outOfOrder = false
        for index in 1..<observations.count {
            let before = (rows[index - 1], Double(observations[index - 1].bounds.minX))
            let after = (rows[index], Double(observations[index].bounds.minX))
            if before.0 > after.0 || (before.0 == after.0 && before.1 > after.1) {
                outOfOrder = true
                break
            }
        }
        return OCRLayout(
            rowReadAsSeveral: perRow.values.contains { $0 >= 2 },
            outOfOrder: outOfOrder,
            noObservation: false
        )
    }

    /// One corpus item scored in one setting, from Vision's observations, J, O and the image's row bands.
    static func score(
        _ entry: HarnessCorpus.Item,
        index: Int,
        observations: [OCRObservation],
        reference: String,
        output: String,
        bands: [RowBand],
        downscaled: Bool,
        effectiveScale: Double
    ) -> OCRScoredItem {
        let item = entry.corpusItem
        let scalars = Array(item.text.unicodeScalars)
        let templateCategory = ScalarString(item.category)
        var spans: [OCRScoredSpan] = []
        for span in item.spans {
            let inside = span.start >= 0 && span.start < span.end && span.end <= scalars.count
            precondition(inside, "a span outside the item \(item.id)")
            let spanText = String(String.UnicodeScalarView(scalars[span.start..<span.end]))
            spans.append(OCRScoredSpan(
                category: span.category,
                kind: span.kind,
                tagged: ScalarString(span.category) != templateCategory,
                result: spanResult(span: spanText, reference: reference, output: output)
            ))
        }
        let rate = characterErrorRate(reference: reference, source: item.text)
        let rateWithoutWhitespace = characterErrorRateWithoutWhitespace(reference: reference, source: item.text)
        return OCRScoredItem(
            index: index,
            itemID: item.id,
            templateID: entry.templateID,
            templateCategory: item.category,
            templateRow: item.row,
            unitKey: entry.unitKey,
            altered: isAltered(output: output, reference: reference),
            overRedacted: isOverRedacted(output: output, reference: reference),
            characterErrorRate: rate,
            characterErrorRateWithoutWhitespace: rateWithoutWhitespace,
            layout: layout(observations, bands: bands),
            downscaled: downscaled,
            effectiveScale: effectiveScale,
            spans: spans
        )
    }
}
