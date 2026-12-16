// Copyright (c) 2026 Vineet Bhatt
// Span outcomes, exposure severity, alteration and collateral for the redaction benchmark (PROTOCOL.md, "Outcome
// definitions" and "Metrics"; owner decisions 4, 10 and 13 of 2026-12-16). Written from the protocol alone, never
// from the redaction code: it scores outputs it is given and calls no redactor. Every comparison runs over Unicode
// scalars or UTF-8 bytes, never Swift's canonically equivalent String equality.

import Foundation

/// A secret span's outcome, ordered from best to worst: masked < partly exposed < exposed.
enum SpanOutcome: Int, Comparable, CaseIterable {
    case masked = 0
    case partlyExposed = 1
    case exposed = 2

    static func < (left: SpanOutcome, right: SpanOutcome) -> Bool {
        left.rawValue < right.rawValue
    }
}

/// How much of a partly exposed span survives in an output (PROTOCOL.md, "Metrics", Exposure severity).
struct Severity: Equatable {
    /// The largest L such that some L consecutive scalars of the span occur contiguously in the output.
    let longestRun: Int
    /// The number of span positions inside some run of 4 or more consecutive span scalars found in the output.
    let coveredByRunsOf4: Int
    /// The span's length in scalars, after the NFC step and, for a multi-line item, after newline removal.
    let length: Int

    /// The share of the span covered by surviving runs of 4 or more scalars.
    var coveredShare: Double {
        Double(coveredByRunsOf4) / Double(length)
    }

    /// The longest surviving run as a share of the span's length.
    var longestShare: Double {
        Double(longestRun) / Double(length)
    }
}

enum SpanScoring {
    /// The mask string the redaction writes, compared case-sensitively as a scalar sequence.
    static let maskString = "[redacted]"

    /// The span's outcome against one output (PROTOCOL.md, "Outcome definitions"). A span is never empty.
    static func outcome(span: String, output: String, multiLine: Bool) -> SpanOutcome {
        scored(span: span, output: output, multiLine: multiLine).outcome
    }

    /// The exposure severity after the same steps as `outcome`. It is defined for any span, and reported only for a
    /// partly exposed one.
    static func severity(span: String, output: String, multiLine: Bool) -> Severity {
        let prepared = prepare(span: span, output: output, multiLine: multiLine)
        return measure(prepared.span, in: prepared.output)
    }

    /// The outcome, with the severity when the span is partly exposed and nil otherwise.
    static func scored(span: String, output: String, multiLine: Bool) -> (outcome: SpanOutcome, severity: Severity?) {
        let prepared = prepare(span: span, output: output, multiLine: multiLine)
        let severity = measure(prepared.span, in: prepared.output)
        let length = prepared.span.count
        // s occurs in o exactly when its longest surviving run is all of s. No run of k = min(4, |s|) scalars of s
        // occurs in o exactly when the longest surviving run is shorter than k.
        if severity.longestRun == length {
            return (.exposed, nil)
        }
        if severity.longestRun < min(4, length) {
            return (.masked, nil)
        }
        return (.partlyExposed, severity)
    }

    /// True when the output differs in any byte from the reference text (PROTOCOL.md, "Reference text"). An NFD
    /// output against an NFC reference is altered.
    static func isAltered(output: String, reference: String) -> Bool {
        !output.utf8.elementsEqual(reference.utf8)
    }

    /// Collateral on a secret item (PROTOCOL.md, "Metrics"; decision 10): the non-span text is the item's scalars
    /// with every span's scalars removed, the remaining pieces joined in order. `total` is its length, and `lost` is
    /// `total` minus the length of its longest common subsequence with the output's scalars, after every mask string
    /// in the output is replaced by U+0000, so the mask's letters never stand in for lost text (owner decision,
    /// 2026-12-16). There is no NFC step. `spanRanges` are scalar offsets into the item, the end exclusive.
    static func collateral(item: String, spanRanges: [Range<Int>], output: String) -> (lost: Int, total: Int) {
        let itemScalars = item.unicodeScalars.map(\.value)
        var inSpan = [Bool](repeating: false, count: itemScalars.count)
        for range in spanRanges {
            precondition(range.lowerBound >= 0 && range.upperBound <= itemScalars.count, "span outside the item")
            for index in range {
                inSpan[index] = true
            }
        }
        var nonSpan: [UInt32] = []
        for (index, scalar) in itemScalars.enumerated() where !inSpan[index] {
            nonSpan.append(scalar)
        }
        if nonSpan.isEmpty {
            return (0, 0)
        }
        let kept = longestCommonSubsequence(nonSpan, replacingMask(in: output.unicodeScalars.map(\.value)))
        return (nonSpan.count - kept, nonSpan.count)
    }

    // MARK: - Steps 1 to 3 of "Outcome definitions"

    /// NFC on both, the mask string in the output replaced by U+0000, then for a multi-line item every U+000A
    /// removed from both.
    private static func prepare(span: String, output: String, multiLine: Bool) -> (span: [UInt32], output: [UInt32]) {
        var spanScalars = span.precomposedStringWithCanonicalMapping.unicodeScalars.map(\.value)
        var outputScalars = replacingMask(in: output.precomposedStringWithCanonicalMapping.unicodeScalars.map(\.value))
        if multiLine {
            spanScalars.removeAll { $0 == 0x0A }
            outputScalars.removeAll { $0 == 0x0A }
        }
        precondition(!spanScalars.isEmpty, "a span is never empty")
        return (spanScalars, outputScalars)
    }

    /// Every occurrence of the mask string, from left to right, replaced by U+0000, which no span contains.
    private static func replacingMask(in scalars: [UInt32]) -> [UInt32] {
        let mask = maskString.unicodeScalars.map(\.value)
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

    // MARK: - Runs and subsequences

    /// The surviving runs of s in o. For each end position j of s, `longest[j]` is the length of the longest run of
    /// s ending at j that occurs contiguously in o. Any run that occurs in o and ends at j is a suffix of that one,
    /// so the positions inside runs of 4 or more are the union of the runs of length `longest[j] >= 4`.
    private static func measure(_ span: [UInt32], in output: [UInt32]) -> Severity {
        var longest = [Int](repeating: 0, count: span.count)
        // previous[p + 1]: the common suffix length of s up to j - 1 and o up to p.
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

    /// The length of the longest common subsequence of two scalar sequences.
    private static func longestCommonSubsequence(_ first: [UInt32], _ second: [UInt32]) -> Int {
        var previous = [Int](repeating: 0, count: second.count + 1)
        var current = [Int](repeating: 0, count: second.count + 1)
        for scalar in first {
            for index in 0..<second.count {
                if scalar == second[index] {
                    current[index + 1] = previous[index] + 1
                } else {
                    current[index + 1] = max(previous[index + 1], current[index])
                }
            }
            swap(&previous, &current)
        }
        return previous[second.count]
    }
}

/// A scored path whose reference text follows from its input (PROTOCOL.md, "Reference text"; decision 13). The OCR
/// path's reference, Vision's joined text, is supplied by its caller in a later step.
enum ScoredPath: CaseIterable {
    /// `ScreenPrivacy.redact`.
    case text
    /// `Prompt.redact`.
    case promptRedact
    /// `TranscriptExcerpt.redacted`, which trims leading and trailing whitespace.
    case transcriptExcerpt
    /// `Prompt.redact(ScreenPrivacy.redact(x))`.
    case screenToPrompt

    /// The text an ordinary or policy-dependent item's output is compared with.
    func reference(for input: String) -> String {
        switch self {
        case .text, .promptRedact, .screenToPrompt:
            return input
        case .transcriptExcerpt:
            return input.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// The item and span offsets collateral is measured on (decision 10). On the TranscriptExcerpt.redacted row the
    /// item is trimmed as that row's reference is, and the span offsets are shifted by the leading trim and clipped
    /// to the trimmed item (owner decision, 2026-12-16). Every other path takes the item as written.
    func collateralInput(item: String, spanRanges: [Range<Int>]) -> (item: String, spanRanges: [Range<Int>]) {
        guard self == .transcriptExcerpt else {
            return (item, spanRanges)
        }
        let scalars = Array(item.unicodeScalars)
        var start = 0
        var end = scalars.count
        while start < end && CharacterSet.whitespacesAndNewlines.contains(scalars[start]) {
            start += 1
        }
        while end > start && CharacterSet.whitespacesAndNewlines.contains(scalars[end - 1]) {
            end -= 1
        }
        var trimmed = String.UnicodeScalarView()
        trimmed.append(contentsOf: scalars[start..<end])
        let shifted = spanRanges.compactMap { range -> Range<Int>? in
            let lower = max(range.lowerBound, start) - start
            let upper = min(range.upperBound, end) - start
            return upper > lower ? lower..<upper : nil
        }
        return (String(trimmed), shifted)
    }
}
