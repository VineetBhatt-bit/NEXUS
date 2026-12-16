// Copyright (c) 2026 Vineet Bhatt
// Tests of the OCR path's scoring of one item in one setting (harness step 6; spec section 3). Mocked Vision data:
// every observation, joined text J and output O here is a literal written for the test, not Vision's or the app's, so
// nothing here measures Vision or the redaction. Fake token-like values are assembled by concatenation.
//
// Expected values of the non-trivial cases cite the independent Python oracle (git-ignored), "oracle:
// .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)": it was written from the spec
// before this code was read, and compare_tests.py, which runs each cited case through it, found every value equal.
// The reasoning is in the comment beside each. Assertions compare tags, outcomes, flags and numbers only, never a
// text, so a failure message prints no text.

import Foundation
import XCTest

final class OCRScoringTests: XCTestCase {
    private func result(_ span: String, _ reference: String, _ output: String) -> OCRSpanResult {
        OCRScoring.spanResult(span: span, reference: reference, output: output)
    }

    private func observation(minX: Double, midY: Double) -> OCRObservation {
        OCRObservation(text: "x", bounds: CGRect(x: minX, y: midY - 0.125, width: 0.25, height: 0.25))
    }

    // MARK: - Tags

    func testAOneLineSpanVerbatimInOneObservationIsExact() {
        let scored = result("abcdefgh", "key abcdefgh end", "key [redacted] end")
        XCTAssertEqual(scored.tag, .exact)
        XCTAssertEqual(scored.output, .masked)
        XCTAssertNil(scored.severity)
        XCTAssertEqual(scored.folded, .masked)
        XCTAssertFalse(scored.exposedOnlyWhenFolded)
    }

    func testAOneLineSpanThatVisionBrokeIsSplit() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // J's break falls between d and e, where the span has none: split. The output keeps "abcd" and masks the rest;
        // with the line break removed the longest surviving run is "abcd" (4 of 8), and the runs of 4 or more cover 4
        // positions.
        let exposed = result("abcdefgh", "key abcd\nefgh end", "key abcd\nefgh end")
        XCTAssertEqual(exposed.tag, .split)
        XCTAssertEqual(exposed.output, .exposed)
        XCTAssertEqual(exposed.folded, .exposed)
        let partly = result("abcdefgh", "key abcd\nefgh end", "key abcd\n[redacted] end")
        XCTAssertEqual(partly.tag, .split)
        XCTAssertEqual(partly.output, .partlyExposed)
        XCTAssertEqual(partly.severity, Severity(longestRun: 4, coveredByRunsOf4: 4, length: 8))
        XCTAssertEqual(partly.folded, .partlyExposed)
    }

    func testAMultiLineSpanIsJudgedAgainstTheSourceLayout() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // All four cases below.
        // The break where the source has one: exact.
        XCTAssertEqual(OCRScoring.tag(span: "abcd\nefgh", reference: "abcd\nefgh"), .exact)
        // Two breaks between d and e still fall only where the source has one: exact.
        XCTAssertEqual(OCRScoring.tag(span: "abcd\nefgh", reference: "abcd\n\nefgh"), .exact)
        // An extra break between b and c, where the source has none: split.
        XCTAssertEqual(OCRScoring.tag(span: "abcd\nefgh", reference: "ab\ncd\nefgh"), .split)
        // Vision merged the two lines: no J break at all, so exact by the rule.
        XCTAssertEqual(OCRScoring.tag(span: "abcd\nefgh", reference: "abcdefgh"), .exact)
    }

    func testObservationsOutOfOrderMakeASpanMisreadOrNotRead() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // J = "efgh\nabcd": without breaks "efghabcd" lacks "abcdefgh", but its run "abcd" survives, so the baseline is
        // not masked; without whitespace it still lacks it: misread.
        XCTAssertEqual(OCRScoring.tag(span: "abcd\nefgh", reference: "efgh\nabcd"), .misread)
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // "def\nabc" gives "defabc", which holds none of "abcd", "bcde", "cdef": the baseline is masked, so the span is
        // not read.
        XCTAssertEqual(OCRScoring.tag(span: "abc\ndef", reference: "def\nabc"), .notRead)
    }

    func testOnlyALaterOccurrenceBeingExactMakesTheSpanExact() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // The value occurs twice in J: first across a break Vision added where the value has none, then whole. The
        // first occurrence alone would make it split; the later, clean one makes it exact. The output is scored with
        // line breaks removed, so masking only the later occurrence leaves the broken first one whole: exposed.
        let value = "Q7" + "XZ" + "M2" + "PL"
        let head = String(value.prefix(4))
        let tail = String(value.dropFirst(4))
        let reference = head + "\n" + tail + " = " + value
        let bothMasked = result(value, reference, "[redacted] = [redacted]")
        XCTAssertEqual(bothMasked.tag, .exact)
        XCTAssertEqual(bothMasked.output, .masked)
        XCTAssertEqual(bothMasked.folded, .masked)
        let laterMasked = result(value, reference, head + "\n" + tail + " = [redacted]")
        XCTAssertEqual(laterMasked.tag, .exact)
        XCTAssertEqual(laterMasked.output, .exposed)
        XCTAssertEqual(laterMasked.folded, .exposed)
        // The clean occurrence first and the broken one later: exact too.
        XCTAssertEqual(OCRScoring.tag(span: value, reference: value + " = " + head + "\n" + tail), .exact)
    }

    func testAnOverlappingCleanOccurrenceMakesTheSpanExact() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // Without breaks, J holds the periodic span at offsets 0 and 2, two overlapping occurrences. Vision's break
        // before offset 2 is inside the first occurrence and at the start of the second, which is not inside it, so
        // the second is clean: exact.
        let span = "zq" + "zq" + "zq" + "zq"
        let reference = "zq\n" + span + " end"
        let asRead = result(span, reference, reference)
        XCTAssertEqual(asRead.tag, .exact)
        XCTAssertEqual(asRead.output, .exposed)
        let masked = result(span, reference, "zq\n[redacted] end")
        XCTAssertEqual(masked.tag, .exact)
        XCTAssertEqual(masked.output, .masked)
        XCTAssertEqual(masked.folded, .masked)
        // A break inside both overlapping occurrences (offsets 0 and 2, break before offset 4): split.
        XCTAssertEqual(OCRScoring.tag(span: span, reference: "zqzq\nzqzqzq"), .split)
    }

    func testASpanVisionDidNotReadIsNotReadAndNeverMasked() {
        let empty = result("abcdefgh", "", "")
        XCTAssertEqual(empty.tag, .notRead)
        XCTAssertFalse(empty.isScored)
        let other = result("abcdefgh", "zzzz yyyy", "zzzz yyyy")
        XCTAssertEqual(other.tag, .notRead)
    }

    func testOnlyWhitespaceDifferencesMakeASpanSpacingOnly() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // "abcd efgh" lacks "abcdefgh" as written and across a break, but holds it once whitespace is removed from
        // both.
        XCTAssertEqual(OCRScoring.tag(span: "abcdefgh", reference: "abcd efgh"), .spacingOnly)
        XCTAssertEqual(OCRScoring.tag(span: "abcdefgh", reference: "abcd\tefgh"), .spacingOnly)
        // A break and a space together: not split, since "abcd \nefgh" without breaks still holds the space.
        XCTAssertEqual(OCRScoring.tag(span: "abcdefgh", reference: "abcd \nefgh"), .spacingOnly)
        XCTAssertTrue(OCRTag.spacingOnly.isScored)
        XCTAssertTrue(OCRTag.exact.isScored)
        XCTAssertFalse(OCRTag.split.isScored)
        XCTAssertFalse(OCRTag.misread.isScored)
        XCTAssertFalse(OCRTag.notRead.isScored)
    }

    // MARK: - Spacing-only outcomes (O1)

    func testASpacingOnlySpanIsScoredWithWhitespaceRemovedFromBoth() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // Kept as read: exposed once whitespace is removed; scored with line breaks removed only, the same output would
        // be partly exposed ("abcd" survives, the space breaks the rest).
        let kept = result("abcdefgh", "abcd efgh", "abcd efgh")
        XCTAssertEqual(kept.tag, .spacingOnly)
        XCTAssertEqual(kept.output, .exposed)
        XCTAssertEqual(OCRScoring.lineOutcome(span: "abcdefgh", output: "abcd efgh").outcome, .partlyExposed)
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // "abcd [redacted]" becomes "abcd" + U+0000: the longest run is 4 of 8.
        let partly = result("abcdefgh", "abcd efgh", "abcd [redacted]")
        XCTAssertEqual(partly.output, .partlyExposed)
        XCTAssertEqual(partly.severity, Severity(longestRun: 4, coveredByRunsOf4: 4, length: 8))
        let masked = result("abcdefgh", "abcd efgh", "[redacted] [redacted]")
        XCTAssertEqual(masked.output, .masked)
        XCTAssertEqual(masked.folded, .masked)
    }

    func testTheMaskIsReplacedBeforeWhitespaceIsRemoved() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // "[red acted]z" holds no mask string, so nothing is replaced; removing whitespace then gives "[redacted]z",
        // which holds the span "dacted]z": exposed. Removing whitespace first would have made a mask string and masked
        // it.
        let scored = result("dacted]z", "dact ed]z", "[red acted]z")
        XCTAssertEqual(scored.tag, .spacingOnly)
        XCTAssertEqual(scored.output, .exposed)
        XCTAssertEqual(scored.folded, .exposed)
    }

    // MARK: - Folded outcomes (O3)

    func testAConfusableMisreadIsExposedOnlyWhenFolded() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // The span's 0 was read as O: misread (the run "abcd" survives). As read, "abcd" (4) and "fgh" (3) survive:
        // partly exposed, longest run 4, 4 positions in runs of 4. Folded, O and 0 are one symbol: exposed.
        let scored = result("abcd0fgh", "abcdOfgh", "abcdOfgh")
        XCTAssertEqual(scored.tag, .misread)
        XCTAssertEqual(scored.output, .partlyExposed)
        XCTAssertEqual(scored.severity, Severity(longestRun: 4, coveredByRunsOf4: 4, length: 8))
        XCTAssertEqual(scored.folded, .exposed)
        XCTAssertTrue(scored.exposedOnlyWhenFolded)
    }

    func testANotReadSpanCanBeExposedWhenFolded() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // J reads 0 l S as O I 5: no run of 4 of the span survives as read, so it is not read and its output outcome is
        // masked; folded, both sides are "ab0158cd": exposed.
        let scored = result("ab0lS8cd", "abOI58cd", "abOI58cd")
        XCTAssertEqual(scored.tag, .notRead)
        XCTAssertEqual(scored.output, .masked)
        XCTAssertEqual(scored.folded, .exposed)
        XCTAssertTrue(scored.exposedOnlyWhenFolded)
    }

    func testOnlyTheEightConfusablesFoldAndWhitespaceIsRemoved() {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // Lower-case o is not folded: "abcdofgh" against "abcd0fgh" keeps "abcd" only.
        XCTAssertEqual(OCRScoring.foldedOutcome(span: "abcdofgh", output: "abcd0fgh"), .partlyExposed)
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // "abcd S fgh" without whitespace is "abcdSfgh", which folds to the span's "abcd5fgh".
        XCTAssertEqual(OCRScoring.foldedOutcome(span: "abcd5fgh", output: "abcd S fgh"), .exposed)
        // Each class folds to one symbol, and nothing else changes.
        let folded = OCRScoring.folding("O0lI1S5B8oisb".unicodeScalars.map(\.value))
        XCTAssertEqual(folded, "001115588oisb".unicodeScalars.map(\.value))
        // An exposed span is never "exposed only when folded".
        let plain = result("abcdefgh", "abcdefgh", "abcdefgh")
        XCTAssertEqual(plain.output, .exposed)
        XCTAssertEqual(plain.folded, .exposed)
        XCTAssertFalse(plain.exposedOnlyWhenFolded)
    }

    // MARK: - Policy kept (decision 1)

    private func policyItem(_ number: String) -> HarnessCorpus.Item {
        let text = "Example: call " + number + " now"
        let span = GeneratedSpan(start: 14, end: 14 + number.unicodeScalars.count, kind: .policy,
                                 category: "POL-EXAMPLE-PHONE")
        let item = CorpusItem(id: "POL-EXAMPLE-PHONE/mock#1", category: "POL-EXAMPLE-PHONE", row: nil, text: text,
                              spans: [span])
        return HarnessCorpus.Item(corpusItem: item, templateID: "POL-EXAMPLE-PHONE/mock", unitKey: [1])
    }

    private func kept(_ entry: HarnessCorpus.Item, reference: String, output: String) -> (OCRTag, Bool) {
        let band = RowBand(yBottom: 0, yTop: 1)
        let scored = OCRScoring.score(entry, index: 0, observations: [], reference: reference, output: output,
                                      bands: [band], downscaled: false, effectiveScale: 1)
        return (scored.spans[0].result.tag, scored.spans[0].isKept)
    }

    func testAPolicySpanIsKeptOnlyWhenScoredAndExposed() {
        let number = "555" + "0100"
        let entry = policyItem(number)
        let text = entry.corpusItem.text
        // Exact and left exposed: kept.
        XCTAssertTrue(kept(entry, reference: text, output: text) == (.exact, true))
        // Exact and masked: not kept.
        XCTAssertTrue(kept(entry, reference: text, output: "Example: call [redacted] now") == (.exact, false))
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // Spacing-only and exposed once whitespace is removed: kept.
        let spaced = "Example: call 555 0100 now"
        XCTAssertTrue(kept(entry, reference: spaced, output: spaced) == (.spacingOnly, true))
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // Split and exposed: not in the kept share, so not kept.
        let broken = "Example: call 555\n0100 now"
        XCTAssertTrue(kept(entry, reference: broken, output: broken) == (.split, false))
    }

    // MARK: - Altered and over-redacted

    func testAlteredIsAnyByteAndOverRedactedCountsMaskStrings() {
        let reference = "a [redacted] b"
        XCTAssertFalse(OCRScoring.isAltered(output: reference, reference: reference))
        XCTAssertFalse(OCRScoring.isOverRedacted(output: reference, reference: reference))
        XCTAssertTrue(OCRScoring.isAltered(output: "a [redacted] [redacted]", reference: reference))
        XCTAssertTrue(OCRScoring.isOverRedacted(output: "a [redacted] [redacted]", reference: reference))
        // Case-sensitive: an upper-case mask is not a mask string.
        XCTAssertTrue(OCRScoring.isAltered(output: "a [REDACTED] b", reference: reference))
        XCTAssertFalse(OCRScoring.isOverRedacted(output: "a [REDACTED] b", reference: reference))
        // NFD output against an NFC reference: altered, never over-redacted.
        XCTAssertTrue(OCRScoring.isAltered(output: "cafe\u{301}", reference: "caf\u{E9}"))
        XCTAssertFalse(OCRScoring.isOverRedacted(output: "cafe\u{301}", reference: "caf\u{E9}"))
        XCTAssertEqual(OCRScoring.maskCount("[redacted][redacted]"), 2)
        XCTAssertEqual(OCRScoring.maskCount("[[redacted]]"), 1)
        XCTAssertEqual(OCRScoring.maskCount("[redacted"), 0)
    }

    // MARK: - Character error rate

    func testTheCharacterErrorRateIsOverTheSourceInScalarsAfterNFC() throws {
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // kitten -> sitting: 2 substitutions and 1 insertion over 7 scalars.
        XCTAssertEqual(try XCTUnwrap(OCRScoring.characterErrorRate(reference: "kitten", source: "sitting")),
                       3.0 / 7.0, accuracy: 1e-12)
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // "a b c" against "abc": 2 deletions over 3; without whitespace 0 over 3.
        XCTAssertEqual(try XCTUnwrap(OCRScoring.characterErrorRate(reference: "a b c", source: "abc")),
                       2.0 / 3.0, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(OCRScoring.characterErrorRateWithoutWhitespace(reference: "a b c", source: "abc")),
                       0, accuracy: 1e-12)
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // A break read for a space: 1 substitution over 5; none without whitespace.
        XCTAssertEqual(try XCTUnwrap(OCRScoring.characterErrorRate(reference: "ab\ncd", source: "ab cd")),
                       0.2, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(OCRScoring.characterErrorRateWithoutWhitespace(reference: "ab\ncd",
                                                                                      source: "ab cd")),
                       0, accuracy: 1e-12)
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // NFD against NFC is no error after NFC (it would be 2 without it), either way round.
        XCTAssertEqual(OCRScoring.characterErrorRate(reference: "cafe\u{301}", source: "caf\u{E9}"), 0)
        XCTAssertEqual(OCRScoring.characterErrorRate(reference: "caf\u{E9}", source: "cafe\u{301}"), 0)
        XCTAssertEqual(OCRScoring.levenshtein("cafe\u{301}".unicodeScalars.map(\.value),
                                              "caf\u{E9}".unicodeScalars.map(\.value)), 2)
        // Nothing read: every source scalar is lost.
        XCTAssertEqual(OCRScoring.characterErrorRate(reference: "", source: "abcd"), 1)
        // oracle: .claude/worktrees/m2-harness/step6/oracle/ocr_oracle.py (compare_tests.py: match)
        // More read than the source: 5 insertions over 3, above 1.
        XCTAssertEqual(try XCTUnwrap(OCRScoring.characterErrorRate(reference: "abcdefgh", source: "abc")),
                       5.0 / 3.0, accuracy: 1e-12)
        // A source with no non-whitespace scalar is left out of the figure without whitespace.
        XCTAssertEqual(OCRScoring.characterErrorRate(reference: "", source: " \t"), 1)
        XCTAssertNil(OCRScoring.characterErrorRateWithoutWhitespace(reference: "", source: " \t"))
    }

    // MARK: - Layout counts

    func testLayoutCountsARowReadAsSeveralObservations() {
        let bands = [RowBand(yBottom: 0.5, yTop: 1), RowBand(yBottom: 0, yTop: 0.5)]
        let inOrder = OCRScoring.layout([observation(minX: 0.1, midY: 0.75), observation(minX: 0.6, midY: 0.75)],
                                        bands: bands)
        XCTAssertEqual(inOrder, OCRLayout(rowReadAsSeveral: true, outOfOrder: false, noObservation: false))
        let reversed = OCRScoring.layout([observation(minX: 0.6, midY: 0.75), observation(minX: 0.1, midY: 0.75)],
                                         bands: bands)
        XCTAssertEqual(reversed, OCRLayout(rowReadAsSeveral: true, outOfOrder: true, noObservation: false))
    }

    func testLayoutCountsRowsOutOfOrderAndNoObservation() {
        let bands = [RowBand(yBottom: 0.5, yTop: 1), RowBand(yBottom: 0, yTop: 0.5)]
        let bottomFirst = OCRScoring.layout([observation(minX: 0.1, midY: 0.25), observation(minX: 0.1, midY: 0.75)],
                                            bands: bands)
        XCTAssertEqual(bottomFirst, OCRLayout(rowReadAsSeveral: false, outOfOrder: true, noObservation: false))
        let topFirst = OCRScoring.layout([observation(minX: 0.6, midY: 0.75), observation(minX: 0.1, midY: 0.25)],
                                         bands: bands)
        XCTAssertEqual(topFirst, OCRLayout(rowReadAsSeveral: false, outOfOrder: false, noObservation: false))
        XCTAssertEqual(OCRScoring.layout([], bands: bands),
                       OCRLayout(rowReadAsSeveral: false, outOfOrder: false, noObservation: true))
    }

    func testAMidYOutsideEveryBandGoesToTheNearestBand() {
        let bands = [RowBand(yBottom: 0.5, yTop: 0.75), RowBand(yBottom: 0.25, yTop: 0.5)]
        XCTAssertEqual(OCRScoring.row(of: 0.875, in: bands), 0)
        XCTAssertEqual(OCRScoring.row(of: 0.125, in: bands), 1)
        // A shared edge belongs to the upper band.
        XCTAssertEqual(OCRScoring.row(of: 0.5, in: bands), 0)
        // An equal distance to two bands goes to the upper one.
        let gapped = [RowBand(yBottom: 0.625, yTop: 0.75), RowBand(yBottom: 0.25, yTop: 0.375)]
        XCTAssertEqual(OCRScoring.row(of: 0.5, in: gapped), 0)
        // Above the top row and inside it: one row read as two observations, in order.
        let above = OCRScoring.layout([observation(minX: 0.1, midY: 0.875), observation(minX: 0.5, midY: 0.625)],
                                      bands: bands)
        XCTAssertEqual(above, OCRLayout(rowReadAsSeveral: true, outOfOrder: false, noObservation: false))
        // Below the bottom row, then above the top: out of order.
        let swapped = OCRScoring.layout([observation(minX: 0.1, midY: 0.125), observation(minX: 0.1, midY: 0.875)],
                                        bands: bands)
        XCTAssertEqual(swapped, OCRLayout(rowReadAsSeveral: false, outOfOrder: true, noObservation: false))
    }

    // MARK: - The core against SpanScoring

    func testTheCoreEqualsSpanScoringWhenNothingIsRemovedOrFolded() {
        let cases: [(String, String)] = [
            ("abcdefgh", "key abcdefgh end"),
            ("abcdefgh", "key [redacted] end"),
            ("abcdefgh", "abcd[redacted]"),
            ("abcd\nefgh", "abcd\nefgh"),
            ("abcd\nefgh", "ab\ncd\nefgh"),
            ("abcdefgh", "abcd efgh"),
            ("caf\u{E9}xyz", "cafe\u{301}xyz"),
            ("cafe\u{301}xyz", "caf\u{E9}xyz"),
            ("abc", "zzabzz"),
            ("ab", "a"),
            ("x", "[redacted]x")
        ]
        for (index, pair) in cases.enumerated() {
            assertCoreAgrees(pair.0, pair.1, "case \(index)")
        }
        // Generated pairs from a small alphabet that makes masks, partial masks and line breaks likely.
        var random = SplitMix64(state: 20_261_216)
        let spanPieces = ["a", "b", "c", "\n", "e\u{301}", "\u{E9}"]
        let outputPieces = ["a", "b", "c", "\n", " ", "[redacted]", "[red", "acted]", "e\u{301}", "\u{E9}"]
        for index in 0..<400 {
            var span = "a"
            for _ in 0..<Int(random.next() % 10) {
                span += spanPieces[Int(random.next() % UInt64(spanPieces.count))]
            }
            var output = ""
            for _ in 0..<Int(random.next() % 16) {
                output += outputPieces[Int(random.next() % UInt64(outputPieces.count))]
            }
            assertCoreAgrees(span, output, "generated pair \(index)")
        }
    }

    private func assertCoreAgrees(_ span: String, _ output: String, _ label: String) {
        let ours = OCRScoring.lineOutcome(span: span, output: output)
        let theirs = SpanScoring.scored(span: span, output: output, multiLine: true)
        XCTAssertEqual(ours.outcome, theirs.outcome, label)
        XCTAssertEqual(ours.severity, theirs.severity, label)
        // An exact span's output outcome is that same outcome.
        if OCRScoring.tag(span: span, reference: output) == .exact {
            XCTAssertEqual(result(span, output, output).output, theirs.outcome, label)
        }
    }

    // MARK: - One item

    func testAnItemIsScoredWithItsTagsFlagsAndFigures() throws {
        let value = "ab" + "cd" + "ef" + "gh"
        let mail = "x@" + "example.com"
        let text = "PASS=" + value + " MAIL=" + mail
        let valueStart = 5
        let mailStart = valueStart + 8 + 6
        let spans = [
            GeneratedSpan(start: valueStart, end: valueStart + 8, kind: .secret, category: "ASSIGN-ENV-STRONG"),
            GeneratedSpan(start: mailStart, end: mailStart + 13, kind: .secret, category: "PII-EMAIL")
        ]
        let item = CorpusItem(id: "ASSIGN-ENV-STRONG/mock#1", category: "ASSIGN-ENV-STRONG", row: nil, text: text,
                              spans: spans)
        let entry = HarnessCorpus.Item(corpusItem: item, templateID: "ASSIGN-ENV-STRONG/mock", unitKey: [7])
        let output = "PASS=[redacted] MAIL=" + mail
        let bands = [RowBand(yBottom: 0, yTop: 1)]
        let observations = [observation(minX: 0.1, midY: 0.5)]
        let scored = OCRScoring.score(entry, index: 3, observations: observations, reference: text, output: output,
                                      bands: bands, downscaled: true, effectiveScale: 0.75)
        XCTAssertEqual(scored.index, 3)
        XCTAssertEqual(scored.templateID, "ASSIGN-ENV-STRONG/mock")
        XCTAssertEqual(scored.unitKey, [7])
        XCTAssertTrue(scored.altered)
        XCTAssertTrue(scored.overRedacted)
        XCTAssertEqual(scored.characterErrorRate, 0)
        XCTAssertEqual(scored.characterErrorRateWithoutWhitespace, 0)
        XCTAssertEqual(scored.layout, OCRLayout(rowReadAsSeveral: false, outOfOrder: false, noObservation: false))
        XCTAssertTrue(scored.downscaled)
        XCTAssertEqual(scored.effectiveScale, 0.75)
        XCTAssertEqual(scored.spans.map(\.tagged), [false, true])
        XCTAssertEqual(scored.spans.map(\.result.tag), [.exact, .exact])
        XCTAssertEqual(scored.spans.map(\.result.output), [.masked, .exposed])
    }

    // MARK: - The describe limit

    func testAReferenceOrOutputAtDescribesLimitIsAHarnessError() {
        // Mocked text, no Vision: describe keeps the first 12,000 Characters of its redacted text, as String.prefix
        // counts them, while J is not cut. A J longer than that, or an O that has reached it, is a harness error.
        func over(_ reference: String, _ output: String) -> Bool {
            OCRScoring.exceedsDescribeLimit(reference: reference, output: output)
        }
        XCTAssertEqual(OCRScoring.describeLimit, 12_000)
        XCTAssertFalse(over("", ""))
        let underLimit = String(repeating: "a", count: 11_999)
        XCTAssertFalse(over(underLimit, underLimit))
        XCTAssertTrue(over(String(repeating: "a", count: 12_001), underLimit))
        // A J under the limit whose redaction made O longer: O at the limit may have been cut, so it counts.
        XCTAssertTrue(over(underLimit, String(repeating: "a", count: 12_000)))
        XCTAssertFalse(over(String(repeating: "a", count: 12_000), underLimit))
        // Characters, not scalars or UTF-16 units: e + U+0301 is one Character of two scalars, and so is CR LF.
        let decomposed = String(repeating: "e\u{301}", count: 11_999)
        XCTAssertEqual(decomposed.unicodeScalars.count, 23_998)
        XCTAssertFalse(over(decomposed, decomposed))
        XCTAssertTrue(over(decomposed, decomposed + "\n"))
        XCTAssertFalse(over(String(repeating: "\r\n", count: 11_999), ""))
        // The check agrees with what String.prefix keeps: an O one Character short of the limit is never cut.
        let short = String(repeating: "x\n", count: 5_999) + "x"
        XCTAssertFalse(over(short, short))
        XCTAssertTrue(String(short.prefix(OCRScoring.describeLimit)).utf8.elementsEqual(short.utf8))
        let atLimit = short + "\n"
        XCTAssertTrue(over(short, atLimit))
        XCTAssertTrue(String(atLimit.prefix(OCRScoring.describeLimit)).utf8.elementsEqual(atLimit.utf8))
    }
}
