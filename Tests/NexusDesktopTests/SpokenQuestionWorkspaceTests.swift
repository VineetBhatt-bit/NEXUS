// Copyright (c) 2026 Vineet Bhatt
//
// Spoken-question wiring tests (DESK-R1 step 5). Mocked: a fake answer engine and a temporary
// vault stand in for Ollama and the real vault, and speech is fed straight to the capture
// controller, so no microphone, recognizer, model or network is involved.
import Foundation
import XCTest
@testable import NexusCapture
@testable import NexusDesktop
import NexusIntelligence

@MainActor
final class SpokenQuestionWorkspaceTests: WorkspaceTestCase {
    private func hear(_ workspace: Workspace, _ text: String, from source: String = TranscriptLine.systemAudio) {
        let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: true)
        workspace.capture.receive(update, source: source)
    }

    private func authorizedWorkspace(engine: any AnswerEngine = FakeEngine()) -> Workspace {
        let workspace = makeWorkspace(engine: engine)
        workspace.authorized = true
        return workspace
    }

    func testReviewingSendsNothingAndNeedsConsent() async {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        hear(workspace, "What is a heap?")
        workspace.reviewSpokenQuestion()
        XCTAssertNil(workspace.spokenReview, "No review without consent")
        XCTAssertEqual(workspace.message, "Confirm that live assistance is authorized.")

        workspace.authorized = true
        workspace.reviewSpokenQuestion()
        XCTAssertEqual(workspace.spokenReview?.question, "What is a heap?")
        await finish(workspace)
        let requests = await engine.requests
        XCTAssertTrue(requests.isEmpty, "Reviewing sends nothing")

        let silent = authorizedWorkspace()
        silent.reviewSpokenQuestion()
        XCTAssertNil(silent.spokenReview)
        XCTAssertEqual(silent.message, "Nothing has been heard yet.")
    }

    func testAnsweringSendsExactlyTheReviewedQuestionAndExcerpt() async throws {
        let engine = FakeEngine()
        let workspace = authorizedWorkspace(engine: engine)
        hear(workspace, "We use Postgres.")
        hear(workspace, "Why is the query slow?")
        hear(workspace, "I would add an index.", from: TranscriptLine.microphone)
        workspace.reviewSpokenQuestion()
        let review = try XCTUnwrap(workspace.spokenReview)
        workspace.answerSpokenQuestion()
        await finish(workspace)

        let sent = await engine.requests

        let request = try XCTUnwrap(sent.last)
        XCTAssertEqual(request.question, Workspace.spokenPrompt, "The app's own text, never speech (INT-3)")
        XCTAssertEqual(request.spokenQuestion, review.sentQuestion)
        XCTAssertEqual(request.transcript, review.excerpt)
        XCTAssertEqual(request.transcript, "System audio: We use Postgres.\nSystem audio: Why is the query slow?",
                       "The candidate's own microphone line was not ticked, so it is not sent")
        XCTAssertNotNil(workspace.spokenReview, "The review stays, so it can be sent again")
    }

    func testSpeechAfterTheFreezeIsNotSent() async throws {
        let engine = FakeEngine()
        let workspace = authorizedWorkspace(engine: engine)
        hear(workspace, "What is a trie?")
        workspace.reviewSpokenQuestion()
        hear(workspace, "Also, what is a heap?")
        XCTAssertEqual(workspace.spokenReview?.newerSpeech(in: workspace.capture.lines), 1)
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let sent = await engine.requests
        let request = try XCTUnwrap(sent.last)
        XCTAssertFalse(request.transcript.contains("heap"))
        XCTAssertEqual(request.spokenQuestion, "What is a trie?")
    }

    func testTheReviewedImageTravelsWithTheSpokenQuestion() async throws {
        // DESK-R3: "Answer spoken question" used to drop a frozen image the user had switched on.
        let engine = FakeEngine()
        let workspace = authorizedWorkspace(engine: engine)
        let jpeg = Data([0xff, 0xd8, 0xff, 0xe0])
        workspace.capture.frozenJPEG = jpeg
        hear(workspace, "What does this diagram show?")
        workspace.reviewSpokenQuestion()
        workspace.useImage = true
        workspace.answerSpokenQuestion()
        await finish(workspace)
        workspace.useImage = false
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let requests = await engine.requests
        XCTAssertEqual(requests.map(\.image), [jpeg, nil], "Sent when switched on, and only then")
    }

    func testHistoryKeepsTheReviewedQuestion() async throws {
        let engine = FakeEngine()
        let workspace = authorizedWorkspace(engine: engine)
        let key = "sk-" + "abcdefghijklmnop"
        hear(workspace, "Explain how " + key + " is rotated?")
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)
        workspace.ask("Shorter, please.", as: workspace.mode, page: .live)
        await finish(workspace)

        let asked = "Explain how [redacted] is rotated?"
        XCTAssertEqual(workspace.answers.current.map(\.question), [asked, "Shorter, please."],
                       "History keeps the reviewed, redacted question, not the app's request text")
        let sent = await engine.requests
        let followUp = try XCTUnwrap(sent.last)
        XCTAssertEqual(followUp.history.map(\.question), [asked])
        XCTAssertEqual(followUp.history.map(\.sources), [[.transcript]], "Withheld without transcript sharing")
    }

    func testConsentOffAndEndDiscardTheReview() {
        let workspace = authorizedWorkspace()
        hear(workspace, "What is a heap?")
        workspace.reviewSpokenQuestion()
        XCTAssertNotNil(workspace.spokenReview)
        workspace.authorized = false
        XCTAssertNil(workspace.spokenReview, "Withdrawing consent discards the review")

        workspace.authorized = true
        workspace.reviewSpokenQuestion()
        workspace.end()
        XCTAssertNil(workspace.spokenReview, "Ending the session discards it")

        workspace.authorized = true
        hear(workspace, "What is a trie?")
        workspace.reviewSpokenQuestion()
        workspace.discardSpokenReview()
        XCTAssertNil(workspace.spokenReview)

        // end() clears a review even when consent was already off.
        let unauthorized = makeWorkspace()
        hear(unauthorized, "What is a heap?")
        unauthorized.spokenReview = SpokenQuestionReview(lines: unauthorized.capture.lines)
        unauthorized.end()
        XCTAssertNil(unauthorized.spokenReview)
    }

    func testAPendingReviewIsSessionWork() {
        let workspace = authorizedWorkspace()
        hear(workspace, "What is a heap?")
        workspace.reviewSpokenQuestion()
        workspace.capture.clearTranscript()
        XCTAssertTrue(workspace.hasSessionWork, "Closing or quitting asks first while a review is open (DESK-24)")
        workspace.discardSpokenReview()
        XCTAssertFalse(workspace.hasSessionWork)
    }

    func testNothingIsSentWithoutConsentOrWhileAnAnswerIsRunning() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        hear(workspace, "What is a heap?")
        workspace.spokenReview = SpokenQuestionReview(lines: workspace.capture.lines)
        workspace.mode = .technical
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let unauthorized = await engine.requests
        XCTAssertTrue(unauthorized.isEmpty, "Consent is needed in every interview mode")
        XCTAssertEqual(workspace.message, "Confirm that live assistance is authorized.")

        workspace.authorized = true
        workspace.reviewSpokenQuestion()
        workspace.spokenReview?.question = "   "
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let blank = await engine.requests
        XCTAssertTrue(blank.isEmpty, "A blank question is not sent")

        let held = makeHeldEngine()
        let busy = authorizedWorkspace(engine: held)
        hear(busy, "What is a trie?")
        busy.reviewSpokenQuestion()
        busy.ask("A typed question", as: .technical, page: .live)
        try await waitUntil { await held.isHolding(0) }
        busy.answerSpokenQuestion()
        XCTAssertEqual(busy.answers.requests, 1, "A second answer does not start while one is running")
        await held.release(0)
        await finish(busy)
        XCTAssertEqual(busy.answers.current.map(\.question), ["A typed question"])
        XCTAssertNotNil(busy.spokenReview, "The review is still there to send")
    }

    func testAnEditedQuestionIsSentAndSavedRedacted() async throws {
        let engine = FakeEngine()
        let workspace = authorizedWorkspace(engine: engine)
        workspace.consentToSave = true
        hear(workspace, "What is a heep?")
        workspace.reviewSpokenQuestion()
        workspace.spokenReview?.question = "What is a heap? I rotate " + "sk-" + "abcdefghijklmnop" + " weekly."
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let asked = "What is a heap? I rotate [redacted] weekly."
        let sent = await engine.requests
        XCTAssertEqual(sent.last?.spokenQuestion, asked, "The edit is what is sent, redacted")
        XCTAssertEqual(workspace.answers.current.last?.question, asked)
        XCTAssertEqual(workspace.history.map(\.question), [asked], "The vault keeps the redacted question")
    }

    func testAnExplicitAnchorAndTheInterviewModeAreUsed() async throws {
        let engine = FakeEngine()
        let workspace = authorizedWorkspace(engine: engine)
        hear(workspace, "What is a trie?")
        hear(workspace, "What is a heap?")
        let first = try XCTUnwrap(workspace.capture.lines.first?.id)
        workspace.mode = .systemDesign
        workspace.reviewSpokenQuestion(anchor: first)
        XCTAssertEqual(workspace.spokenReview?.question, "What is a trie?")
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let sent = await engine.requests
        XCTAssertEqual(sent.last?.spokenQuestion, "What is a trie?")
        XCTAssertEqual(sent.last?.mode, .systemDesign)
        XCTAssertEqual(workspace.answers.current.last?.mode, InterviewMode.systemDesign.rawValue)

        hear(workspace, "What is a graph?")
        workspace.reviewSpokenQuestion()
        XCTAssertEqual(workspace.spokenReview?.question, "What is a graph?", "Reviewing again replaces the review")
    }

    func testTheProfileSwitchAppliesAndAFollowUpCarriesNoSpeech() async throws {
        let engine = FakeEngine()
        let workspace = authorizedWorkspace(engine: engine)
        workspace.saved.sessionProfile = "PROFILE-MARKER"
        workspace.useProfile = true
        hear(workspace, "Tell me about your last project.")
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)
        workspace.ask("Shorter, please.", as: workspace.mode, page: .live)
        await finish(workspace)
        let sent = await engine.requests
        XCTAssertEqual(sent.first?.resume, "PROFILE-MARKER", "The Live switches apply to a spoken question")
        XCTAssertEqual(sent.last?.spokenQuestion, "", "A typed follow-up carries no spoken question")
        XCTAssertEqual(sent.last?.transcript, "", "Nor the excerpt")
    }

    func testAFailedAnswerCanBeSentAgain() async throws {
        let engine = FakeEngine()
        await engine.set(failure: InferenceFailure.invalid("Local inference is unavailable."))
        let workspace = authorizedWorkspace(engine: engine)
        hear(workspace, "What is a heap?")
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)
        XCTAssertNotNil(workspace.spokenReview, "The review survives a failure")
        XCTAssertTrue(workspace.answers.current.isEmpty)
        await engine.set(failure: nil)
        workspace.answerSpokenQuestion()
        await finish(workspace)
        let sent = await engine.requests
        XCTAssertEqual(sent.count, 2)
        XCTAssertEqual(workspace.answers.current.map(\.question), ["What is a heap?"])
    }

    func testAnAnswerMarksTheReviewAndHandsBackTheShortcut() async throws {
        let engine = FakeEngine()
        let workspace = authorizedWorkspace(engine: engine)
        XCTAssertFalse(workspace.returnAnswersSpokenReview, "With no review, ⌘↩ answers the typed question")
        hear(workspace, "What is a heap?")
        workspace.reviewSpokenQuestion()
        XCTAssertNil(try XCTUnwrap(workspace.spokenReview).answeredAt)
        XCTAssertTrue(workspace.returnAnswersSpokenReview, "An unanswered review takes ⌘↩")
        workspace.answerSpokenQuestion()
        await finish(workspace)
        XCTAssertNotNil(try XCTUnwrap(workspace.spokenReview).answeredAt)
        XCTAssertFalse(workspace.returnAnswersSpokenReview, "Once answered, ⌘↩ goes back to the typed question")
        workspace.spokenReview?.question = "What is a min-heap?"
        XCTAssertTrue(workspace.returnAnswersSpokenReview, "An edited review is unanswered again")

        // A refused or failed request leaves the review unanswered.
        let failing = FakeEngine()
        await failing.set(failure: InferenceFailure.cloudDisabled)
        let refused = authorizedWorkspace(engine: failing)
        hear(refused, "What is a trie?")
        refused.reviewSpokenQuestion()
        refused.answerSpokenQuestion()
        await finish(refused)
        XCTAssertNil(try XCTUnwrap(refused.spokenReview).answeredAt)
        XCTAssertTrue(refused.returnAnswersSpokenReview)

        // An answer that arrives after the review was replaced is not credited to the new one.
        let held = makeHeldEngine()
        let replaced = authorizedWorkspace(engine: held)
        hear(replaced, "What is a graph?")
        replaced.reviewSpokenQuestion()
        replaced.answerSpokenQuestion()
        try await waitUntil { await held.isHolding(0) }
        hear(replaced, "What is a tree?")
        replaced.reviewSpokenQuestion()
        await held.release(0)
        await finish(replaced)
        XCTAssertNil(try XCTUnwrap(replaced.spokenReview).answeredAt, "The new review was never answered")
    }

    func testAnEditWhileTheAnswerRunsLeavesTheReviewUnanswered() async throws {
        // Each case edits the review while the answer to what was sent is held, then lets it finish.
        let edits: [(String, (Workspace, [TranscriptLine.ID]) -> Void)] = [
            ("no edit (control)", { _, _ in }),
            ("corrected question", { workspace, _ in workspace.spokenReview?.question = "What is a heap?" }),
            ("unticked line", { workspace, ids in workspace.spokenReview?.setSelected(ids[0], false) }),
            ("other question line", { workspace, ids in workspace.spokenReview?.useAsQuestion(ids[0]) }),
        ]
        for (name, edit) in edits {
            let held = makeHeldEngine()
            let workspace = authorizedWorkspace(engine: held)
            hear(workspace, "Our client is Acme Bank.")
            hear(workspace, "What is a heep?")
            workspace.reviewSpokenQuestion()
            let ids = try XCTUnwrap(workspace.spokenReview).lines.map(\.id)
            workspace.answerSpokenQuestion()
            try await waitUntil { await held.isHolding(0) }
            edit(workspace, ids)
            await held.release(0)
            await finish(workspace)

            let review = try XCTUnwrap(workspace.spokenReview, name)
            XCTAssertEqual(workspace.answers.current.map(\.question), ["What is a heep?"], name)
            if name.hasPrefix("no edit") {
                XCTAssertNotNil(review.answeredAt, name)
                XCTAssertFalse(workspace.returnAnswersSpokenReview, name)
            } else {
                XCTAssertNil(review.answeredAt, name + ": what the card shows was never sent")
                XCTAssertTrue(workspace.returnAnswersSpokenReview, name + ": ⌘↩ still answers the review")
            }
        }
    }

    func testSharingWarningsNameEveryMissingSwitch() async throws {
        let workspace = authorizedWorkspace()
        hear(workspace, "What is a heap?")
        workspace.reviewSpokenQuestion()
        XCTAssertEqual(workspace.spokenSharingWarnings, [], "Local inference needs no sharing")

        var cloud = workspace.config
        cloud.mode = .cloud
        cloud.cloudConsent = false
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["The cloud will refuse it: cloud processing is off for this session."])
        cloud.mode = .hybrid
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["Hybrid inference will not fall back to the cloud: cloud processing is off for this session."])

        cloud.mode = .cloud
        cloud.cloudConsent = true
        cloud.cloudContext = []
        workspace.config = cloud
        let needs = { (label: String) in "The cloud needs \u{201C}Allow " + label + " in cloud requests\u{201D}." }
        XCTAssertEqual(workspace.spokenSharingWarnings, [needs("reviewed transcript")])

        // Present but switched off, or blank: not attached, so not named. The review attaches the
        // screen text frozen with it (OCR-NOT-FROZEN), so each change of the text is frozen again.
        workspace.capture.frozenJPEG = Data([0xff, 0xd8])
        workspace.saved.sessionProfile = "Profile"
        workspace.capture.isScreenActive = true
        workspace.capture.screenText = "  \n "
        workspace.reviewSpokenQuestion()
        workspace.useOCR = true
        XCTAssertEqual(workspace.spokenSharingWarnings, [needs("reviewed transcript")])

        workspace.useImage = true
        workspace.useProfile = true
        workspace.capture.screenText = "OCR line"
        workspace.reviewSpokenQuestion()
        XCTAssertEqual(workspace.spokenSharingWarnings, [needs("reviewed transcript"), needs("reviewed image"),
                                                         needs("attached OCR text"), needs("confirmed profile")])

        cloud.cloudContext = [.transcript, .image, .screen, .resume]
        cloud.mode = .hybrid
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenSharingWarnings, [], "Every attachment is shared")
        cloud.cloudContext = [.image, .screen, .resume]
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["If this falls back to the cloud, it needs \u{201C}Allow reviewed transcript in cloud "
                        + "requests\u{201D}."])
    }

    func testWarningsAndTheCardNameEarlierTurnsTheCloudLeavesOut() async throws {
        let workspace = authorizedWorkspace()
        workspace.saved.sessionProfile = "Profile"
        workspace.useProfile = false
        workspace.ask("What is a queue?", as: .technical, page: .live)
        await finish(workspace)
        workspace.useProfile = true
        workspace.ask("What is a stack?", as: .technical, page: .live)
        await finish(workspace)
        workspace.useProfile = false
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 2, "Locally both earlier turns are sent")

        var cloud = workspace.config
        cloud.mode = .cloud
        cloud.cloudConsent = true
        cloud.cloudContext = [.transcript]
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 0)
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["Earlier Live turns are left out of cloud requests: \u{201C}Allow earlier turns in cloud "
                        + "requests\u{201D} is off."])

        cloud.cloudContext = [.transcript, .history]
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 1, "The turn that used the profile is withheld (DATA-7)")
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["1 earlier Live turn is left out of cloud requests: it needs \u{201C}Allow confirmed profile "
                        + "in cloud requests\u{201D}."])

        // A later turn carried the profile turn as history, so it is derived from the profile too.
        cloud.mode = .local
        workspace.config = cloud
        workspace.ask("What is a deque?", as: .technical, page: .live)
        await finish(workspace)
        cloud.mode = .cloud
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 1, "Only the turn before the profile is sent")
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["2 earlier Live turns are left out of cloud requests: they need \u{201C}Allow confirmed "
                        + "profile in cloud requests\u{201D}."])
    }

    func testTheEarlierTurnCountFollowsTheRouteAndTheEngineWindows() async throws {
        // Three plain turns, one with the profile, then five derived from it: nine in all.
        let workspace = authorizedWorkspace()
        workspace.saved.sessionProfile = "Profile"
        for index in 1...9 {
            workspace.useProfile = index == 4
            workspace.ask("Question \(index)?", as: .technical, page: .live)
            await finish(workspace)
        }
        workspace.useProfile = false
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 4, "Locally the prompt sends at most four")

        var config = workspace.config
        config.mode = .hybrid
        config.cloudConsent = true
        config.cloudContext = [.transcript]
        workspace.config = config
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 4, "Hybrid starts locally, so the same four")

        config.mode = .cloud
        config.cloudContext = [.transcript, .history]
        workspace.config = config
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 0,
                       "The request carries the newest six, all derived from the profile; the plain three are older")
    }

    func testWarningsNameOnlyWhatIsAttachedAndEverySwitchAnEarlierTurnNeeds() async throws {
        // An earlier spoken answer that carried OCR text and the profile.
        let workspace = authorizedWorkspace()
        workspace.saved.sessionProfile = "Profile"
        workspace.useProfile = true
        workspace.useOCR = true
        // The page shows screen text only while analysis runs (OCR-NOT-FROZEN).
        workspace.capture.isScreenActive = true
        workspace.capture.screenText = "OCR line"
        hear(workspace, "What is a heap?")
        workspace.reviewSpokenQuestion()
        workspace.answerSpokenQuestion()
        await finish(workspace)
        XCTAssertEqual(workspace.answers.turns(for: .live).last?.sources, [.transcript, .screen, .resume])
        // Now nothing that needs a switch is attached: OCR is off, the profile is empty though
        // "Use profile" is on, and "Attach reviewed image" is on with no frozen image.
        workspace.useOCR = false
        workspace.saved.sessionProfile = ""
        workspace.useImage = true
        XCTAssertNil(workspace.capture.frozenJPEG)

        var config = workspace.config
        config.mode = .cloud
        config.cloudConsent = true
        config.cloudContext = [.transcript, .history]
        workspace.config = config
        let needs = "it needs \u{201C}Allow confirmed profile in cloud requests\u{201D} and \u{201C}Allow attached "
            + "OCR text in cloud requests\u{201D}."
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["1 earlier Live turn is left out of cloud requests: " + needs],
                       "Both switches the turn needs, and not the transcript switch, which is on")

        config.mode = .hybrid
        workspace.config = config
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["If this falls back to the cloud, 1 earlier Live turn is left out of cloud requests: " + needs])
        config.cloudContext = [.transcript]
        workspace.config = config
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["If this falls back to the cloud, earlier Live turns are left out of cloud requests: "
                        + "\u{201C}Allow earlier turns in cloud requests\u{201D} is off."])
    }

    func testTheWithheldTurnWarningCountsOnlyTurnsTheEngineCouldSend() async throws {
        // Six turns all carry the profile (the first used it; the rest were derived from it). The
        // engine sends at most the newest four, so sharing the profile would restore four, not six.
        let workspace = authorizedWorkspace()
        workspace.saved.sessionProfile = "Profile"
        for index in 1...6 {
            workspace.useProfile = index == 1
            workspace.ask("Question \(index)?", as: .technical, page: .live)
            await finish(workspace)
        }
        XCTAssertEqual(workspace.answers.turns(for: .live).count, 6, "Control: six earlier turns")
        var cloud = workspace.config
        cloud.mode = .cloud
        cloud.cloudConsent = true
        cloud.cloudContext = [.transcript, .history]
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 0)
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["4 earlier Live turns are left out of cloud requests: they need \u{201C}Allow confirmed "
                        + "profile in cloud requests\u{201D}."])
        cloud.cloudContext = [.transcript, .history, .resume]
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenEarlierTurnsSent, 4, "With the profile shared, the newest four go")
        XCTAssertEqual(workspace.spokenSharingWarnings, [], "And no turn the engine could send is left out")
    }

    func testClosingOrQuittingWithOnlyAReviewAsksFirst() {
        let answers = ExitAnswers(false)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        workspace.authorized = true
        hear(workspace, "What is a heap?")
        workspace.reviewSpokenQuestion()
        workspace.capture.clearTranscript()
        XCTAssertFalse(workspace.mayEndSession(.quit), "Cancel keeps the review")
        XCTAssertEqual(answers.asked, [.quit])
        XCTAssertNotNil(workspace.spokenReview)
    }
}
