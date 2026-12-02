// Copyright (c) 2026 Vineet Bhatt
//
// Spoken-question review model tests (DESK-R1 step 4). Unit tests of a pure value: no capture,
// model, network or UI is involved. Fake secrets are assembled by string concatenation.
import Foundation
import XCTest
import NexusCapture
@testable import NexusDesktop
@testable import NexusIntelligence

final class SpokenQuestionReviewTests: XCTestCase {
    private func line(_ source: String, _ text: String, final: Bool = true) -> TranscriptLine {
        TranscriptLine(source: source, text: text, isFinal: final)
    }

    private func system(_ text: String) -> TranscriptLine {
        line("System audio", text)
    }

    private func microphone(_ text: String) -> TranscriptLine {
        line("Microphone", text)
    }

    func testTheAnchorIsTheNewestQuestionPreferringSystemAudio() throws {
        let heap = system("What is a heap?")
        let lines = [system("Tell me about yourself."), microphone("I build storage engines."), heap,
                     microphone("What do you mean by heap?")]
        let review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        XCTAssertEqual(review.anchor, heap.id, "The interviewer's newest question, not the candidate's")
        XCTAssertEqual(review.question, "What is a heap?")

        let microphoneOnly = [microphone("Let me think."), microphone("How would I shard it?"), microphone("Okay.")]
        let fallback = try XCTUnwrap(SpokenQuestionReview(lines: microphoneOnly))
        XCTAssertEqual(fallback.anchor, microphoneOnly[1].id, "Without system audio, the newest question")
        let statements = [system("Thanks for joining."), system("We have forty minutes.")]
        XCTAssertEqual(SpokenQuestionReview(lines: statements)?.anchor, statements[1].id, "Else the newest line")
    }

    func testAnsweringIsRecordedAndAnyEditClearsIt() throws {
        let lines = [system("We use Postgres."), system("What is a heap?")]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        XCTAssertNil(review.answeredAt)
        let when = Date(timeIntervalSince1970: 1_800_000_000)
        func answer(_ review: inout SpokenQuestionReview) {
            review.markAnswered(sentQuestion: review.sentQuestion, excerpt: review.excerpt, at: when)
        }
        answer(&review)
        XCTAssertEqual(review.answeredAt, when)
        review.question = "What is a min-heap?"
        XCTAssertNil(review.answeredAt, "An edited question has not been answered")
        answer(&review)
        review.setSelected(lines[0].id, false)
        XCTAssertNil(review.answeredAt, "Nor has a changed selection")
        answer(&review)
        review.useAsQuestion(lines[0].id)
        XCTAssertNil(review.answeredAt, "Nor a different question line")
    }

    func testAnAnswerToWhatWasSentBeforeAnEditDoesNotCount() throws {
        let lines = [system("Our client is Acme Bank."), system("What is a heep?")]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        let sentQuestion = review.sentQuestion
        let excerpt = review.excerpt
        let when = Date(timeIntervalSince1970: 1_800_000_000)

        review.question = "What is a heap?"
        review.markAnswered(sentQuestion: sentQuestion, excerpt: excerpt, at: when)
        XCTAssertNil(review.answeredAt, "The corrected question was never sent")

        review.question = "What is a heep?"
        review.setSelected(lines[0].id, false)
        review.markAnswered(sentQuestion: sentQuestion, excerpt: excerpt, at: when)
        XCTAssertNil(review.answeredAt, "The unticked line was sent, so the shorter excerpt was not")

        review.setSelected(lines[0].id, true)
        review.markAnswered(sentQuestion: sentQuestion, excerpt: excerpt, at: when)
        XCTAssertEqual(review.answeredAt, when, "Edited back to exactly what was sent, it was answered")
    }

    func testTheQuestionLineIsSentAsTranscribedUnlessAnotherLineTakesItsPlace() throws {
        // What the card tells the user: editing the question does not change the question line, which
        // cannot be unticked; making another line the question lets the user untick it.
        let lines = [system("We keep customer records in Postgres."),
                     system("What is the account number for Priya, four five seven two?")]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        let excerpt = review.excerpt
        review.question = "What is the account number?"
        XCTAssertEqual(review.excerpt, excerpt, "Editing the question leaves the excerpt as it was")
        XCTAssertTrue(review.excerpt.contains("Priya"))
        review.setSelected(lines[1].id, false)
        XCTAssertTrue(review.excerpt.contains("Priya"), "The question line cannot be unticked")

        review.useAsQuestion(lines[0].id)
        review.setSelected(lines[1].id, false)
        XCTAssertFalse(review.excerpt.contains("Priya"), "Once another line is the question, it can be")
        XCTAssertEqual(review.excerpt, "System audio: We keep customer records in Postgres.")
    }

    func testASelectionOfExactlyTheLimitIsSentWhole() throws {
        // The filler and the question render to exactly 8,000 bytes once joined: nothing is left out.
        let question = system("What is a heap?")
        let room = TranscriptExcerpt.byteLimit - question.rendered.utf8.count - 1 - "System audio: ".utf8.count
        let filler = { (count: Int) in self.system(String(repeating: "x", count: count)) }
        let exact = try XCTUnwrap(SpokenQuestionReview(lines: [filler(room), question]))
        XCTAssertEqual(exact.excerpt.utf8.count, TranscriptExcerpt.byteLimit)
        XCTAssertEqual(exact.leftOutToFit, [])
        let over = try XCTUnwrap(SpokenQuestionReview(lines: [filler(room + 1), question]))
        XCTAssertEqual(over.excerpt, question.rendered, "Control: one byte more and the filler is left out")
        XCTAssertEqual(over.leftOutToFit.count, 1)
    }

    func testAnExplicitAnchorOnABlankLineFallsBackToTheDetectedQuestion() throws {
        let heap = system("What is a heap?")
        let blank = system("   ")
        let review = try XCTUnwrap(SpokenQuestionReview(lines: [heap, blank], anchor: blank.id))
        XCTAssertEqual(review.anchor, heap.id)
        XCTAssertEqual(review.question, "What is a heap?")
        XCTAssertEqual(review.lines.map(\.id), [heap.id], "A line without text is not part of the review")
    }

    func testThePromptKnowsTheTranscriptSpeakerLabels() {
        // Prompt.redact leaves a transcript line's speaker label alone after a keyword. It lists the
        // labels itself, because NexusIntelligence does not import NexusCapture.
        XCTAssertEqual(Set(Prompt.speakerLabels), [TranscriptLine.microphone, TranscriptLine.systemAudio])
        let rendered = [line(TranscriptLine.systemAudio, "Type the sec" + "ret:").rendered,
                        line(TranscriptLine.microphone, "okay").rendered].joined(separator: "\n")
        XCTAssertEqual(Prompt.redact(rendered), rendered, "A rendered label is never taken as a value")
    }

    func testWithoutAQuestionLineTheQuestionIsNeverBlank() throws {
        let review = try XCTUnwrap(SpokenQuestionReview(lines: [microphone("Sure, I can do that.")]))
        XCTAssertEqual(review.question, "Sure, I can do that.")
        XCTAssertTrue(review.canSend)
        XCTAssertNil(SpokenQuestionReview(lines: [microphone("  "), system("")]), "Nothing heard, nothing to review")
        var blank = review
        blank.question = "   "
        XCTAssertFalse(blank.canSend, "A blank question cannot be sent")
    }

    func testDefaultSelectionStaysWithinTheAnchorsSource() throws {
        let lines = [system("We use Postgres."), microphone("Okay."), system("Our tables are large."),
                     system("Reads are slow."), system("How would you index this?"), system("Take your time."),
                     microphone("Sure.")]
        let review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        XCTAssertEqual(review.anchor, lines[4].id)
        XCTAssertEqual(review.selected, Set([lines[2].id, lines[3].id, lines[4].id, lines[5].id]),
                       "Two lines before and one after, all from system audio")
        let run = [system("One."), system("Two."), system("Three."), system("Why is it slow?")]
        let capped = try XCTUnwrap(SpokenQuestionReview(lines: run))
        XCTAssertEqual(capped.selected, Set([run[1].id, run[2].id, run[3].id]), "At most two lines before")
        let interrupted = [system("Background."), microphone("Hmm."), system("Why is it slow?")]
        let short = try XCTUnwrap(SpokenQuestionReview(lines: interrupted))
        XCTAssertEqual(short.selected, [interrupted[2].id], "Stops at a line from another source")
    }

    func testTheQuestionLineIsNeverUncheckedOrLeftOutToFit() throws {
        let long = String(repeating: "This part of the setup is long. ", count: 100)
        let anchor = system("First, how would you design it? " + long)
        let lines = [anchor, system("Second detail. " + long), system("Third detail. " + long)]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines, anchor: anchor.id))
        review.setSelected(lines[1].id, true)
        review.setSelected(lines[2].id, true)
        review.setSelected(anchor.id, false)
        XCTAssertTrue(review.selected.contains(anchor.id), "The question line cannot be unticked")
        XCTAssertFalse(review.leftOutToFit.contains(anchor.id), "Nor left out to fit, though it is the oldest")
        XCTAssertEqual(review.leftOutToFit, [lines[1].id], "The oldest other line goes first")
        XCTAssertLessThanOrEqual(review.excerpt.utf8.count, TranscriptExcerpt.byteLimit)
        XCTAssertTrue(review.excerpt.hasPrefix("System audio: First, how would you design it?"))
    }

    func testUseAsQuestionAndMaskingFollowTheKeptText() throws {
        let key = "sk-" + "abcdefghijklmnop"
        let lines = [system("My key was " + key), system("What is a trie?"), system("What is a heap?")]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        XCTAssertEqual(review.anchor, lines[2].id)
        XCTAssertTrue(review.hasMaskedText)
        XCTAssertFalse(review.excerpt.contains(key))

        review.setSelected(lines[0].id, false)
        XCTAssertFalse(review.hasMaskedText, "Masking is reported for the lines that are sent")
        review.useAsQuestion(lines[1].id)
        XCTAssertEqual(review.anchor, lines[1].id)
        XCTAssertEqual(review.question, "What is a trie?")
        XCTAssertTrue(review.selected.contains(lines[1].id))
        review.question = "What is a trie? My key was " + key
        XCTAssertEqual(review.sentQuestion, "What is a trie? My key was [redacted]")
        review.useAsQuestion(lines[0].id)
        XCTAssertEqual(review.question, "My key was [redacted]", "The editor never shows the secret")

        let chosen = try XCTUnwrap(SpokenQuestionReview(lines: lines, anchor: lines[1].id))
        XCTAssertEqual(chosen.anchor, lines[1].id, "A given anchor wins over the detected one")
        let unknown = try XCTUnwrap(SpokenQuestionReview(lines: lines, anchor: UUID()))
        XCTAssertEqual(unknown.anchor, lines[2].id, "An unknown anchor falls back to the detected one")
    }

    func testSpeechAfterFreezingIsCountedNotAdded() throws {
        let partial = line("System audio", "What is a", final: false)
        let hello = system("Hello.")
        let review = try XCTUnwrap(SpokenQuestionReview(lines: [hello, partial]))
        let finished = TranscriptLine(id: partial.id, source: "System audio", text: "What is a heap?", isFinal: true)
        let later = [hello, finished, microphone("A tree."), microphone("  ")]
        XCTAssertEqual(review.newerSpeech(in: later), 2, "One changed line and one new line; blanks ignored")
        XCTAssertEqual(review.lines.count, 2, "The frozen copy never changes")
        XCTAssertEqual(review.newerSpeech(in: review.lines), 0)
    }

    func testTheSuggestedQuestionNeverShowsASecret() throws {
        let key = "sk-" + "abcdefghijklmnop"
        let review = try XCTUnwrap(SpokenQuestionReview(lines: [system("What does " + key + " unlock?")]))
        XCTAssertEqual(review.question, "What does [redacted] unlock?")
        XCTAssertEqual(review.sentQuestion, "What does [redacted] unlock?")
        XCTAssertFalse(review.excerpt.contains(key))
    }

    func testMoreSelectionCases() throws {
        let statements = [system("Thanks for joining."), system("We have forty minutes."), microphone("Why forty?")]
        XCTAssertEqual(SpokenQuestionReview(lines: statements)?.anchor, statements[1].id,
                       "The newest system-audio line wins over a newer microphone question")
        let around = [system("Why is it slow?"), microphone("Hmm."), system("Later.")]
        XCTAssertEqual(SpokenQuestionReview(lines: around)?.selected, [around[0].id],
                       "A microphone line just after the question is not ticked")
        let after = [system("Why is it slow?"), system("Take your time."), system("No rush.")]
        XCTAssertEqual(SpokenQuestionReview(lines: after)?.selected, Set([after[0].id, after[1].id]),
                       "At most one line after")

        let lines = [system("What is a trie?"), system("Unrelated."), system("Unrelated too."), system("Why?")]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        XCTAssertFalse(review.selected.contains(lines[0].id), "Control: the first line starts unticked")
        review.useAsQuestion(lines[0].id)
        XCTAssertTrue(review.selected.contains(lines[0].id))
        XCTAssertFalse(review.leftOutToFit.contains(lines[0].id))
        XCTAssertTrue(review.excerpt.contains("System audio: What is a trie?"))
    }

    func testAnOverlongQuestionLineIsClippedAndSentExactly() throws {
        let detail = String(repeating: "More detail about the system. ", count: 400)
        let long = system("How would you design this? " + detail)
        let lines = [system("Earlier context."), long]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        review.setSelected(lines[0].id, true)
        XCTAssertEqual(review.leftOutToFit, [lines[0].id], "Every other line is left out")
        XCTAssertLessThanOrEqual(review.excerpt.utf8.count, TranscriptExcerpt.byteLimit)
        XCTAssertEqual(TranscriptExcerpt.prepare(review.excerpt), review.excerpt, "Stable under the prompt's prepare")
        let request = InterviewRequest(question: "Answer it.", transcript: review.excerpt)
        let content = try XCTUnwrap(Prompt.messages(request, cloudScope: [.transcript]).last?.content)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(content.utf8)) as? [String: Any])
        XCTAssertEqual(json["transcriptEvidence"] as? String, review.excerpt)
    }

    func testAMaskedLineLeftOutToFitIsNotReportedAsMasked() throws {
        let key = "sk-" + "abcdefghijklmnop"
        let filler = String(repeating: "Context that takes room. ", count: 170)
        let lines = [system("Old key " + key), system("Middle. " + filler), system("Why? " + filler)]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        review.setSelected(lines[0].id, true)
        review.setSelected(lines[1].id, true)
        XCTAssertTrue(review.leftOutToFit.contains(lines[0].id), "Control: the masked line is left out")
        XCTAssertFalse(review.hasMaskedText)
    }

    func testFittingKeepsWhatDroppingTheOldestOneByOneWouldKeep() throws {
        // A reference: drop the oldest non-anchor line until the redacted text fits.
        let sizes = [700, 2_500, 90, 1_800, 3_100, 40, 1_200, 2_200, 600, 1_500]
        let lines = sizes.enumerated().map { index, size in
            system("Line \(index) " + String(repeating: "x", count: size))
        } + [system("What is the question?")]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        for line in lines {
            review.setSelected(line.id, true)
        }
        var kept = lines
        while TranscriptExcerpt.redacted(kept.map(\.rendered).joined(separator: "\n")).utf8.count
                > TranscriptExcerpt.byteLimit {
            kept.removeFirst()
        }
        XCTAssertEqual(review.leftOutToFit, Set(lines.prefix(lines.count - kept.count).map(\.id)))
        XCTAssertEqual(review.excerpt, TranscriptExcerpt.prepare(kept.map(\.rendered).joined(separator: "\n")))
    }

    func testNewerSpeechIgnoresFinalityAndRepeatedIDs() throws {
        let partial = line("System audio", "What is a heap?", final: false)
        let review = try XCTUnwrap(SpokenQuestionReview(lines: [partial, partial]))
        XCTAssertEqual(review.lines.count, 1, "A repeated line ID keeps its first line")
        let final = TranscriptLine(id: partial.id, source: "System audio", text: "What is a heap?", isFinal: true)
        XCTAssertEqual(review.newerSpeech(in: [final, final]), 0, "Only becoming final is not newer speech")
    }

    func testTheExcerptIsExactlyWhatThePromptSends() throws {
        let lines = (0..<200).map { system("Line \($0) about queues and stacks.") } + [system("What is a heap?")]
        var review = try XCTUnwrap(SpokenQuestionReview(lines: lines))
        review.setSelected(lines[0].id, true)
        let request = InterviewRequest(question: "Answer the spoken question.", transcript: review.excerpt,
                                       spokenQuestion: review.sentQuestion)
        let content = try XCTUnwrap(Prompt.messages(request, cloudScope: [.transcript]).last?.content)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(content.utf8)) as? [String: Any])
        XCTAssertEqual(json["transcriptEvidence"] as? String, review.excerpt)
        XCTAssertEqual(json["spokenQuestion"] as? String, review.sentQuestion)
    }
}
