// Copyright (c) 2026 Vineet Bhatt
//
// Default-run growth guards for the hot paths that run on every request or reply (M10): prompt
// redaction, the rubric decoder, the evidence grounding check, the token estimate, the difficulty
// classifier and transcript clipping. Each guard times the real function on synthetic text written by
// the test and fails only when 4 times the input takes more than 8 times as long (GrowthGuard), so it
// catches accidental quadratic behaviour without asserting any machine-specific time. Each path also
// checks that its measured input runs the whole path, so the opt-in timings (HotPathPerformanceTests)
// measure real work. The rubric reply is written by the test, standing in for a model's output
// (mocked input); the decoder itself runs for real. No model, network or Keychain is used.
import Foundation
import XCTest
@testable import NexusIntelligence

final class HotPathGrowthTests: XCTestCase {
    private let criteria = Rubric.criteria(for: RubricFamily.technical)

    // MARK: Prompt redaction

    func testRedactionOfAPromptDoesNotGrowQuadratically() {
        let small = HotPathInputs.prompt(bytes: 12_000)
        let large = HotPathInputs.prompt(bytes: 48_000)
        assertNoPathologicalGrowth("Prompt.redact, prompt", small: {
            Prompt.redact(small).utf8.count
        }, large: {
            Prompt.redact(large).utf8.count
        })
    }

    func testRedactionOfARunWithoutAnAtSignDoesNotGrowQuadratically() {
        let small = HotPathInputs.addressRun(bytes: 12_000)
        let large = HotPathInputs.addressRun(bytes: 48_000)
        XCTAssertEqual(Prompt.redact(small), small, "Control: nothing in the run is masked")
        assertNoPathologicalGrowth("Prompt.redact, address characters without @", small: {
            Prompt.redact(small).utf8.count
        }, large: {
            Prompt.redact(large).utf8.count
        })
    }

    func testTheMeasuredPromptHasSecretsToMaskAndCodeToKeep() {
        let prompt = HotPathInputs.prompt(bytes: 48_000)
        let masked = Prompt.redact(prompt)
        for secret in HotPathInputs.plantedSecrets {
            XCTAssertTrue(prompt.contains(secret), "Control: the prompt holds \(secret)")
            XCTAssertFalse(masked.contains(secret), "Redaction left \(secret)")
        }
        // One placeholder for each planted secret line, more than 70 of them in 48,000 bytes.
        let planted = ["password=", "sk-", "AKIA", "@", "Bearer "].map { marker in
            prompt.components(separatedBy: marker).count - 1
        }
        XCTAssertEqual(masked.components(separatedBy: "[redacted]").count - 1, planted.reduce(0, +))
        XCTAssertGreaterThan(planted.reduce(0, +), 70)
        XCTAssertTrue(masked.contains("fetchUserProfile"), "Code must survive redaction")
        XCTAssertTrue(masked.contains("merge_sorted"), "Code must survive redaction")
        XCTAssertTrue(masked.contains("缓存一致性很重要"), "Non-ASCII text must survive redaction")
    }

    // MARK: Rubric decoder

    func testDecodingAReplyDoesNotGrowQuadratically() {
        // The whole decoder. Most of its time is the fixed checks of each criterion and the 4,096-byte
        // answer, so this catches only gross growth; the reader's own growth is guarded below.
        let answer = HotPathInputs.prose(bytes: 4_096, seed: 2)
        let small = HotPathInputs.rubricReply(bytes: 4_096, criteria: criteria, answer: answer)
        let large = HotPathInputs.rubricReply(bytes: 16_384, criteria: criteria, answer: answer)
        assertNoPathologicalGrowth("RubricDecoder.decode, reply", small: {
            scoredCount(RubricDecoder.decode(small, criteria: criteria, answer: answer))
        }, large: {
            scoredCount(RubricDecoder.decode(large, criteria: criteria, answer: answer))
        })
    }

    func testReadingAReplyDoesNotGrowQuadratically() {
        // The reading alone, without the grounding check and the improvement checks, whose fixed
        // cost per criterion would hide the reader's growth in the whole decoder's time.
        let answer = HotPathInputs.prose(bytes: 4_096, seed: 2)
        let small = HotPathInputs.rubricReply(bytes: 4_096, criteria: criteria, answer: answer)
        let large = HotPathInputs.rubricReply(bytes: 16_384, criteria: criteria, answer: answer)
        assertNoPathologicalGrowth("RubricDecoder.readEntries, reply", small: {
            (try? RubricDecoder.readEntries(small, criteria: criteria).count) ?? 0
        }, large: {
            (try? RubricDecoder.readEntries(large, criteria: criteria).count) ?? 0
        })
    }

    func testReadingAPlainReplyDoesNotGrowQuadratically() {
        // Plain text in every string and no escape: the reader's other path, which the escaped reply
        // above barely uses.
        let small = HotPathInputs.plainReply(bytes: 4_096, criteria: criteria)
        let large = HotPathInputs.plainReply(bytes: 16_384, criteria: criteria)
        XCTAssertEqual((try? RubricDecoder.readEntries(large, criteria: criteria))?.count, criteria.count,
                       "Control: the reader reads every item of the plain reply")
        assertNoPathologicalGrowth("RubricDecoder.readEntries, plain reply", small: {
            (try? RubricDecoder.readEntries(small, criteria: criteria).count) ?? 0
        }, large: {
            (try? RubricDecoder.readEntries(large, criteria: criteria).count) ?? 0
        })
    }

    func testTheMeasuredReplyIsAtTheLimitAndScoresEveryCriterion() {
        let answer = HotPathInputs.prose(bytes: 4_096, seed: 2)
        for bytes in [4_096, RubricDecoder.maximumOutputBytes] {
            let reply = HotPathInputs.rubricReply(bytes: bytes, criteria: criteria, answer: answer)
            XCTAssertEqual(reply.utf8.count, bytes)
            XCTAssertEqual(scoredCount(RubricDecoder.decode(reply, criteria: criteria, answer: answer)),
                           criteria.count, "Every criterion is scored, so the whole decoder runs")
        }
        let longest = HotPathInputs.rubricReply(bytes: RubricDecoder.maximumOutputBytes, criteria: criteria,
                                                answer: answer)
        guard case .scored(let rows) = RubricDecoder.decode(longest, criteria: criteria, answer: answer) else {
            return XCTFail("The reply was rejected as a whole")
        }
        for row in rows {
            guard case .scored(let score) = row.outcome else {
                return XCTFail("\(row.criterion.id) was not scored")
            }
            XCTAssertGreaterThan(score.evidence.count, EvidenceGrounding.maximumCharacters - 20,
                                 "The evidence is near its longest")
        }
        XCTAssertEqual(RubricDecoder.decode(longest + " ", criteria: criteria, answer: answer),
                       .notScored(.tooLarge), "Control: one more byte is over the limit")
    }

    // MARK: Evidence grounding

    func testGroundingAQuoteDoesNotGrowQuadraticallyWithTheAnswer() {
        let small = HotPathInputs.prose(bytes: 12_000, seed: 2)
        let large = HotPathInputs.prose(bytes: 48_000, seed: 2)
        let smallQuote = HotPathInputs.quote(in: small, from: 0.95, characters: 200)
        let largeQuote = HotPathInputs.quote(in: large, from: 0.95, characters: 200)
        assertNoPathologicalGrowth("EvidenceGrounding.isGrounded, answer", small: {
            EvidenceGrounding.isGrounded(smallQuote, in: small) ? 1 : 2
        }, large: {
            EvidenceGrounding.isGrounded(largeQuote, in: large) ? 1 : 2
        })
    }

    func testSearchingARepetitiveAnswerDoesNotGrowQuadratically() {
        // Every "t" starts a partial match of almost the whole quote, which is not in the answer.
        let small = String(repeating: "the cache ", count: 1_200)
        let large = String(repeating: "the cache ", count: 4_800)
        let quote = String(repeating: "the cache ", count: 19) + "the cold miss"
        XCTAssertFalse(EvidenceGrounding.isGrounded(quote, in: large), "Control: the quote is not in the answer")
        assertNoPathologicalGrowth("EvidenceGrounding.isGrounded, repetitive answer", small: {
            EvidenceGrounding.isGrounded(quote, in: small) ? 1 : 2
        }, large: {
            EvidenceGrounding.isGrounded(quote, in: large) ? 1 : 2
        })
    }

    func testTheMeasuredQuoteIsGroundedNearTheEndOfTheAnswer() {
        let answer = HotPathInputs.prose(bytes: 48_000, seed: 2)
        let quote = HotPathInputs.quote(in: answer, from: 0.95, characters: 200)
        XCTAssertTrue(EvidenceGrounding.isGrounded(quote, in: answer))
        XCTAssertTrue((EvidenceGrounding.minimumCharacters...200).contains(quote.count))
        guard let range = answer.range(of: quote) else {
            return XCTFail("The quote is not in the answer")
        }
        let offset = answer.distance(from: answer.startIndex, to: range.lowerBound)
        XCTAssertGreaterThan(offset, answer.count * 9 / 10, "The quote's first occurrence is near the end")
    }

    // MARK: Token estimate

    func testEstimatingTokensDoesNotGrowQuadratically() {
        let small = HotPathInputs.mixedText(bytes: 16_384)
        let large = HotPathInputs.mixedText(bytes: 65_536)
        assertNoPathologicalGrowth("TokenEstimate.tokens, mixed text", small: {
            TokenEstimate.tokens(in: small)
        }, large: {
            TokenEstimate.tokens(in: large)
        })
    }

    func testEstimatingOneUnbrokenLetterRunDoesNotGrowQuadratically() {
        // Longer than the measured text, so that quadratic work as cheap as copying the run on every
        // letter still dominates the large run (a mutation check missed it at 16 and 64 KiB).
        let small = HotPathInputs.letterRun(bytes: 262_144)
        let large = HotPathInputs.letterRun(bytes: 1_048_576)
        XCTAssertEqual(TokenEstimate.tokens(in: large), 1_048_576,
                       "Control: a long mixed-case run costs a token a letter")
        assertNoPathologicalGrowth("TokenEstimate.tokens, one letter run", small: {
            TokenEstimate.tokens(in: small)
        }, large: {
            TokenEstimate.tokens(in: large)
        })
    }

    func testTheMeasuredTextCostsBetweenAQuarterAndOneTokenPerByte() {
        let text = HotPathInputs.mixedText(bytes: 65_536)
        let tokens = TokenEstimate.tokens(in: text)
        XCTAssertGreaterThan(tokens, 65_536 / 4)
        XCTAssertLessThanOrEqual(tokens, 65_536, "No rule costs more than a token per byte")
        for script in ["🚀", "Привет", "مرحبا", "缓存", "fetchUserProfile", "1500"] {
            XCTAssertTrue(text.contains(script), "Control: the text holds \(script)")
        }
    }

    // MARK: Difficulty classifier

    func testClassifyingAQuestionDoesNotGrowQuadratically() {
        // Longer than a prompt field may be, so that quadratic work as cheap as building the input by
        // concatenation still dominates the large run (a mutation check missed it at 12 and 48 KB).
        let small = InterviewRequest(question: HotPathInputs.prose(bytes: 96_000, seed: 3))
        let large = InterviewRequest(question: HotPathInputs.prose(bytes: 384_000, seed: 3))
        assertNoPathologicalGrowth("Difficulty.classify, typed question", small: {
            code(Difficulty.classify(small))
        }, large: {
            code(Difficulty.classify(large))
        })
    }

    func testClassifyingASpokenQuestionDoesNotGrowQuadratically() {
        let small = InterviewRequest(question: "Answer the spoken question.",
                                     spokenQuestion: HotPathInputs.prose(bytes: 96_000, seed: 3))
        let large = InterviewRequest(question: "Answer the spoken question.",
                                     spokenQuestion: HotPathInputs.prose(bytes: 384_000, seed: 3))
        assertNoPathologicalGrowth("Difficulty.classify, spoken question", small: {
            code(Difficulty.classify(small))
        }, large: {
            code(Difficulty.classify(large))
        })
    }

    func testTheMeasuredQuestionsReadEveryKeyword() {
        // A quick question names no keyword, so every coding and deep keyword is looked for.
        XCTAssertEqual(Difficulty.classify(InterviewRequest(question: HotPathInputs.typicalQuestion)), .quick)
        // A long question names none either: only its length makes it deep.
        let long = HotPathInputs.prose(bytes: 48_000, seed: 3)
        XCTAssertEqual(Difficulty.classify(InterviewRequest(question: long)), .deep)
        // Control: every overlapping 390-character window of it is quick, so no keyword is in it.
        let characters = Array(long)
        for start in stride(from: 0, to: characters.count, by: 360) {
            let window = String(characters[start..<min(characters.count, start + 390)])
            XCTAssertEqual(Difficulty.classify(InterviewRequest(question: window)), .quick, window)
        }
    }

    // MARK: Transcript clipping

    func testPreparingATranscriptDoesNotGrowQuadratically() {
        let small = HotPathInputs.transcript(bytes: 16_384)
        let large = HotPathInputs.transcript(bytes: 65_536)
        assertNoPathologicalGrowth("TranscriptExcerpt.prepare, transcript", small: {
            TranscriptExcerpt.prepare(small).utf8.count
        }, large: {
            TranscriptExcerpt.prepare(large).utf8.count
        })
    }

    func testClippingOneUnbrokenLineDoesNotGrowQuadratically() {
        let small = HotPathInputs.unbrokenLine(bytes: 32_000)
        let large = HotPathInputs.unbrokenLine(bytes: 128_000)
        XCTAssertEqual(TranscriptExcerpt.newest(large).utf8.count, TranscriptExcerpt.byteLimit,
                       "Control: the cut falls inside the line, at the limit")
        assertNoPathologicalGrowth("TranscriptExcerpt.newest, one unbroken line", small: {
            TranscriptExcerpt.newest(small).utf8.count
        }, large: {
            TranscriptExcerpt.newest(large).utf8.count
        })
    }

    func testClippingAReferenceDoesNotGrowQuadratically() {
        let small = HotPathInputs.prompt(bytes: 12_000)
        let large = HotPathInputs.prompt(bytes: 48_000)
        assertNoPathologicalGrowth("Prompt.clipped, reference", small: {
            Prompt.clipped(small, limit: 10_000).utf8.count
        }, large: {
            Prompt.clipped(large, limit: 10_000).utf8.count
        })
    }

    func testTheMeasuredTranscriptIsRedactedAndClipped() {
        let transcript = HotPathInputs.transcript(bytes: 65_536)
        XCTAssertTrue(transcript.contains("hunter"), "Control: the transcript holds a fake password")
        let excerpt = TranscriptExcerpt.prepare(transcript)
        XCTAssertLessThanOrEqual(excerpt.utf8.count, TranscriptExcerpt.byteLimit)
        XCTAssertTrue(excerpt.hasPrefix(TranscriptExcerpt.omissionMarker + "\n"))
        XCTAssertFalse(excerpt.contains("hunter"), "Redaction runs before the cut")
        XCTAssertTrue(excerpt.contains("[redacted]"), "The newest speech holds a masked password")
        XCTAssertEqual(TranscriptExcerpt.prepare(excerpt), excerpt, "The excerpt is stable")
        let reference = HotPathInputs.prompt(bytes: 48_000)
        let clipped = Prompt.clipped(reference, limit: 10_000)
        XCTAssertTrue(clipped.contains(Prompt.clipMarker))
        XCTAssertLessThanOrEqual(clipped.utf8.count, 10_000 + Prompt.clipMarker.utf8.count)
    }

    // MARK: Helpers

    private func scoredCount(_ result: RubricResult) -> Int {
        guard case .scored(let rows) = result else {
            return 0
        }
        return rows.filter { row in
            if case .scored = row.outcome {
                return true
            }
            return false
        }.count
    }

    private func code(_ difficulty: Difficulty) -> Int {
        switch difficulty {
        case .quick:
            return 1
        case .deep:
            return 2
        case .coding:
            return 3
        }
    }
}
