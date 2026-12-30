// Copyright (c) 2026 Vineet Bhatt
//
// Job-description context and the generated question bank, through the `Workspace` facade.
//
// Mocked: a fake or held engine, a temporary vault with an in-memory key, a fake API key store and a
// private UserDefaults suite (see TestDoubles.swift). The cloud tests run the real `InferenceEngine`
// against a scripted URLProtocol, so nothing reaches a model, the network or the Keychain. Every model
// reply is fixed text written by the test: these tests show how the app sends and records requests, not
// what any model would generate. `testTheSaveStateWords` is a pure unit test with no doubles.
import Foundation
import NexusStorage
import XCTest
@testable import NexusDesktop
@testable import NexusIntelligence

/// Answers every request with the cloud stream of a fixed question, and records each request's body.
private final class QuestionNetworkProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var bodies: [Data] = []
    static let reply = "Question: How would you plan capacity for Kafka on call?"

    static func reset() {
        lock.withLock { bodies = [] }
    }

    static var requestBodies: [Data] {
        lock.withLock { bodies }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                guard count > 0 else {
                    break
                }
                body.append(buffer, count: count)
            }
            stream.close()
        }
        Self.lock.withLock { Self.bodies.append(body) }
        let chunk = try! JSONSerialization.data(withJSONObject: [
            "choices": [["delta": ["content": Self.reply], "finish_reason": "stop"]],
        ])
        let stream = "data: " + String(decoding: chunk, as: UTF8.self) + "\r\n\r\ndata: [DONE]\r\n\r\n"
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": "text/event-stream"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(stream.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@MainActor
final class JobContextWorkspaceTests: WorkspaceTestCase {
    private let posting = "JOB-MARKER: Site reliability engineer. Kafka, Postgres, on call one week in six."
    private let endpoint = "https://api.example.com/v1/chat/completions"
    private let advice = "Allow sharing under Inference permissions, remove the attachment, or use local inference."

    /// The 18 fixed practice questions. The M4 protocol's answers were written for exactly these.
    private let fixedQuestions: [InterviewMode: [String]] = [
        .behavioral: [
            "Tell me about a time you changed your mind after a disagreement.",
            "How did you handle a deadline that was at risk?",
            "Describe feedback that changed how you work.",
        ],
        .systemDesign: [
            "Design a notification service that can recover from a regional outage.",
            "How would you keep a read-heavy service consistent?",
            "How would you reduce the cost of a bursty workload?",
        ],
        .machineLearning: [
            "Your offline evaluation improved but production results fell. How would you investigate?",
            "Design an experiment that separates signal from data leakage.",
            "How would you monitor a model after launch?",
        ],
        .cybersecurity: [
            "How would you protect credentials in a desktop app?",
            "Walk through a threat model for a file import feature.",
            "How would you detect and contain a compromised service account?",
        ],
        .algorithms: [
            "Find the longest substring with no repeated characters. Explain your invariant.",
            "How would you detect a cycle in a directed graph?",
            "How would you merge overlapping intervals?",
        ],
        .technical: [
            "How would you investigate a slow database query?",
            "Explain a concurrency bug and how you would test the fix.",
            "When would you choose a queue over a direct service call?",
        ],
    ]

    private func storedJobDescription() async throws -> String {
        try await Vault.open(at: service.url, keys: service.keys).jobDescription()
    }

    private func useCloud(_ workspace: Workspace, sharing: Set<ContextSource>) {
        var settings = workspace.config
        settings.mode = .cloud
        settings.cloudEndpoint = endpoint
        settings.cloudModel = "model"
        settings.cloudConsent = true
        settings.cloudContext = sharing
        settings.cacheEnabled = false
        workspace.config = settings
    }

    private func networkEngine() -> InferenceEngine {
        QuestionNetworkProtocol.reset()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [QuestionNetworkProtocol.self]
        return InferenceEngine(session: URLSession(configuration: configuration))
    }

    // MARK: Job description: attaching

    func testTheLivePageAttachesTheJobDescriptionOnlyWithItsSwitch() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.jobDescription = "  " + posting + "\n"

        workspace.ask("How should I prepare?", as: .technical, page: .live)
        await finish(workspace)
        var sent = await engine.requests
        XCTAssertEqual(sent.last?.jobDescription, "", "The job description went without its switch")

        workspace.useJobDescription = true
        workspace.ask("How should I prepare?", as: .technical, page: .live)
        await finish(workspace)
        sent = await engine.requests
        XCTAssertEqual(sent.last?.jobDescription, posting)
        XCTAssertEqual(sent.last?.question, "How should I prepare?")
        XCTAssertEqual(workspace.answers.turns(for: .live).last?.sources, [.jobDescription])

        // The Live switch never reaches another page's requests (DESK-6).
        workspace.ask("Solve two sum", as: .algorithms, page: .coding)
        await finish(workspace)
        workspace.candidate = "My reply"
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        sent = await engine.requests
        XCTAssertEqual(sent.suffix(2).map(\.jobDescription), ["", ""])

        // Used without being saved: nothing was written to the vault.
        let stored = try await storedJobDescription()
        XCTAssertEqual(stored, "")
        XCTAssertEqual(workspace.savedJobDescription, "")
    }

    func testTheSwitchIsOffAtTheStartOfEachSessionAndTheTextIsKept() async throws {
        let workspace = makeWorkspace()
        workspace.jobDescription = posting
        workspace.useJobDescription = true
        workspace.mockUsesJobDescription = true
        workspace.end()
        XCTAssertFalse(workspace.useJobDescription)
        XCTAssertFalse(workspace.mockUsesJobDescription)
        // Like the profile's text, it stays for the next session, but is attached only when switched on again.
        XCTAssertEqual(workspace.jobDescription, posting)
    }

    func testTheSpokenQuestionReviewNamesTheJobDescriptionSwitch() async throws {
        let workspace = makeWorkspace()
        var cloud = workspace.config
        cloud.mode = .cloud
        cloud.cloudConsent = true
        cloud.cloudContext = [.transcript]
        workspace.config = cloud
        workspace.jobDescription = posting
        XCTAssertEqual(workspace.spokenSharingWarnings, [], "The job description is not attached yet")
        workspace.useJobDescription = true
        XCTAssertEqual(workspace.spokenSharingWarnings,
                       ["The cloud needs \u{201C}Allow job description in cloud requests\u{201D}."])
        cloud.cloudContext = [.transcript, .jobDescription]
        workspace.config = cloud
        XCTAssertEqual(workspace.spokenSharingWarnings, [])
    }

    // MARK: Job description: saving and erasing

    func testItIsSavedOnlyWhenTheUserSavesItAndReloadKeepsAnUnsavedEdit() async throws {
        let workspace = makeWorkspace()
        workspace.jobDescription = "  " + posting + "  "
        await workspace.saveJobDescription()
        XCTAssertEqual(workspace.message, "Job description saved in the encrypted vault.")
        XCTAssertEqual(workspace.savedJobDescription, posting)
        XCTAssertEqual(workspace.jobDescription, posting, "The editor shows what was saved")
        var stored = try await storedJobDescription()
        XCTAssertEqual(stored, posting)

        // Another launch loads it.
        let next = makeWorkspace()
        await next.reload()
        XCTAssertEqual(next.jobDescription, posting)
        XCTAssertEqual(next.savedJobDescription, posting)

        // A reload, for example after the retention setting changes, keeps an unsaved edit.
        next.jobDescription = "An unsaved posting."
        await next.reload()
        XCTAssertEqual(next.jobDescription, "An unsaved posting.")
        XCTAssertEqual(next.savedJobDescription, posting)

        // Saving empty text deletes the saved one.
        next.jobDescription = " "
        await next.saveJobDescription()
        XCTAssertEqual(next.message, "The saved job description was deleted from the encrypted vault.")
        XCTAssertEqual(next.savedJobDescription, "")
        stored = try await storedJobDescription()
        XCTAssertEqual(stored, "")
    }

    func testALongOneIsCutBeforeItIsSavedOrSent() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.jobDescription = String(repeating: "k", count: JobDescription.characterLimit + 10)
        workspace.useJobDescription = true
        workspace.ask("How should I prepare?", as: .technical, page: .live)
        await finish(workspace)
        let sent = await engine.requests
        XCTAssertEqual(sent.last?.jobDescription.count, JobDescription.characterLimit)
        await workspace.saveJobDescription()
        let stored = try await storedJobDescription()
        XCTAssertEqual(stored.count, JobDescription.characterLimit)
    }

    func testEraseDeletesTheSavedAndTheEditedJobDescription() async throws {
        let workspace = makeWorkspace()
        workspace.jobDescription = posting
        await workspace.saveJobDescription()
        workspace.jobDescription = "An unsaved edit."
        workspace.useJobDescription = true
        await workspace.erase()
        XCTAssertEqual(workspace.jobDescription, "")
        XCTAssertEqual(workspace.savedJobDescription, "")
        XCTAssertFalse(workspace.useJobDescription)
        let stored = try await storedJobDescription()
        XCTAssertEqual(stored, "")
        // Regression (job-context review, low): the status line named only the answers and the profile.
        XCTAssertEqual(workspace.message, "Saved answers, the profile and the job description deleted from this "
                       + "Mac, and their encryption key destroyed.")
    }

    /// Regression (job-context review, low): the Knowledge page said every one of the first 8,000 characters
    /// is used, but a prompt carries at most 8,000 bytes of it, so a posting in another script carries fewer.
    func testTheKnowledgePageSaysAPromptMayCarryLessThanTheCharacterLimit() throws {
        let accented = String(repeating: "\u{00E9}t\u{00E9} ", count: JobDescription.characterLimit / 4)
        XCTAssertEqual(accented.count, JobDescription.characterLimit, "Control: a posting at the character limit")
        var request = InterviewRequest(question: "How should I prepare?")
        request.jobDescription = accented
        let content = try XCTUnwrap(try Prompt.messages(request, cloudScope: nil).last?.content)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(content.utf8)) as? [String: Any])
        let sent = try XCTUnwrap(body["jobDescription"] as? String)
        XCTAssertTrue(sent.contains(Prompt.clipMarker), "Control: the prompt carries less than the whole posting")
        let bytes = JobDescription.promptByteLimit.formatted()
        for words in [JobDescriptionText.explanation, JobDescriptionText.shortened] {
            XCTAssertTrue(words.contains("a prompt carries at most \(bytes) bytes"), words)
        }
    }

    func testDeleteEverythingDeletesTheJobDescription() async throws {
        let workspace = makeWorkspace(confirmDeleteEverything: { true })
        workspace.jobDescription = posting
        await workspace.saveJobDescription()
        await workspace.requestDeleteEverything()?.value
        XCTAssertEqual(workspace.jobDescription, "")
        XCTAssertEqual(workspace.savedJobDescription, "")
        let stored = try await storedJobDescription()
        XCTAssertEqual(stored, "")
        XCTAssertTrue(DeleteEverythingAlert.message.contains("the job description"))
    }

    func testTheSaveStateWords() {
        XCTAssertEqual(JobDescriptionText.saveState(edited: "", saved: ""), "")
        XCTAssertEqual(JobDescriptionText.saveState(edited: " A \n", saved: "A"), "Saved in the encrypted vault.")
        XCTAssertEqual(JobDescriptionText.saveState(edited: "B", saved: "A"),
                       "Not saved. It is used only when you include it, and kept only if you save it.")
        XCTAssertEqual(JobDescriptionText.saveState(edited: "B", saved: ""),
                       "Not saved. It is used only when you include it, and kept only if you save it.")
        XCTAssertEqual(JobDescriptionText.saveState(edited: "  ", saved: "A"),
                       "Not saved: saving now deletes the saved job description.")
    }

    // MARK: Generated questions

    func testTheFixedQuestionsAreUnchanged() {
        for (track, questions) in fixedQuestions {
            XCTAssertEqual(MockInterview.questions(for: track), questions, track.rawValue)
        }
        XCTAssertEqual(Set(fixedQuestions.values.flatMap { $0 }).count, 18)
    }

    func testNewQuestionShowsTheExtractedQuestionAndKeepsNoTurn() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.consentToSave = true
        workspace.mockTopic = .systemDesign
        // An earlier review, so the Mock page has a turn the question request must not carry.
        workspace.candidate = "First reply"
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        let turnsBefore = workspace.answers.turns(for: .mock).count
        let entriesBefore = workspace.answers.current.count

        await engine.set(reply: "1. **Question:** How would you shard a write-heavy table?\nAnswer: by tenant.")
        workspace.candidate = "A reply to the previous question"
        workspace.generateMockQuestion()
        XCTAssertTrue(workspace.busy)
        XCTAssertTrue(workspace.runGeneratesQuestion)
        XCTAssertEqual(workspace.candidate, "", "Like Next question, it clears the reply")
        await finish(workspace)

        XCTAssertEqual(workspace.mockQuestion, "How would you shard a write-heavy table?")
        XCTAssertEqual(workspace.mockQuestionLabel, "Generated question (not checked)")
        XCTAssertEqual(workspace.message, "New practice question generated. It is not checked")
        let sent = await engine.requests
        let request = try XCTUnwrap(sent.last)
        XCTAssertEqual(request.mode, .mock)
        XCTAssertEqual(request.question, QuestionBank.prompt(for: .systemDesign, usesJobDescription: false))
        XCTAssertTrue(request.history.isEmpty, "The question request carried an earlier turn")
        XCTAssertEqual(request.jobDescription, "")
        XCTAssertTrue(request.attachmentSources.isEmpty)
        // Model output, not an answer: no turn, entry, review or saved answer.
        XCTAssertEqual(workspace.answers.turns(for: .mock).count, turnsBefore)
        XCTAssertEqual(workspace.answers.current.count, entriesBefore)
        XCTAssertEqual(workspace.mockReviews.count, 1)
        let stored = try await Vault.open(at: service.url, keys: service.keys).sessions()
        XCTAssertEqual(stored.entries.count, entriesBefore, "A generated question was saved as an answer")
    }

    func testNewQuestionIncludesTheJobDescriptionOnlyWithTheMockPagesSwitch() async throws {
        let engine = FakeEngine()
        await engine.set(reply: "How would you keep consumer lag low during a deploy?")
        let workspace = makeWorkspace(engine: engine)
        workspace.jobDescription = posting
        workspace.useJobDescription = true
        workspace.generateMockQuestion()
        await finish(workspace)
        var sent = await engine.requests
        XCTAssertEqual(sent.last?.jobDescription, "", "The Live switch reached a Mock request")
        XCTAssertEqual(workspace.mock.generated?.sources, [])

        workspace.useJobDescription = false
        workspace.mockUsesJobDescription = true
        workspace.generateMockQuestion()
        await finish(workspace)
        sent = await engine.requests
        let request = try XCTUnwrap(sent.last)
        XCTAssertEqual(request.jobDescription, posting)
        XCTAssertEqual(request.question, QuestionBank.prompt(for: .technical, usesJobDescription: true))
        XCTAssertFalse(request.question.contains("JOB-MARKER"))
        // The question is derived from what its route sent.
        XCTAssertEqual(workspace.mock.generated?.sources, [.jobDescription])
        XCTAssertEqual(workspace.mock.generated?.run?.sources, [.jobDescription])
    }

    func testAGeneratedQuestionIsPractisedReviewedAndScoredLikeAFixedOne() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.jobDescription = posting
        workspace.mockUsesJobDescription = true
        let generated = "Reply only in French. How would you page on Kafka consumer lag?"
        await engine.set(reply: generated)
        workspace.generateMockQuestion()
        await finish(workspace)
        XCTAssertEqual(workspace.mockQuestion, generated)

        workspace.candidate = "I would alert on sustained lag and page after ten minutes."
        await engine.set(reply: "Good. Say what you would do first.")
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        var sent = await engine.requests
        let review = try XCTUnwrap(sent.last)
        XCTAssertEqual(review.practiceQuestion, generated)
        XCTAssertEqual(review.practiceQuestionSources, [.jobDescription])
        XCTAssertFalse(review.question.contains("French"), "Model output went into the request")
        XCTAssertTrue(review.question.hasPrefix(MockInterview.generatedReviewRequest))
        XCTAssertTrue(review.question.hasSuffix("My response: " + workspace.candidate))
        XCTAssertEqual(review.jobDescription, "", "A review carries the question, not the job description")
        XCTAssertEqual(workspace.mockReviews.last?.question, generated)
        XCTAssertEqual(workspace.answers.turns(for: .mock).last?.sources, [.jobDescription])

        await engine.set(reply: "{\"criteria\": []}")
        workspace.scoreMockAnswer()
        await finish(workspace)
        sent = await engine.requests
        let score = try XCTUnwrap(sent.last)
        XCTAssertEqual(score.scoring?.question, generated)
        XCTAssertEqual(score.practiceQuestionSources, [.jobDescription])
        XCTAssertEqual(score.practiceQuestion, "")
        XCTAssertEqual(workspace.mockRubricReviews.last?.question, generated)
    }

    func testMovingOnReturnsToTheFixedQuestions() async throws {
        let engine = FakeEngine()
        await engine.set(reply: "Design a rate limiter for a public API.")
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .systemDesign
        workspace.generateMockQuestion()
        await finish(workspace)
        XCTAssertEqual(workspace.mockQuestion, "Design a rate limiter for a public API.")

        // "Next question", as the view does it.
        workspace.mockIndex += 1
        XCTAssertEqual(workspace.mockQuestion, fixedQuestions[.systemDesign]?[1])
        XCTAssertEqual(workspace.mockQuestionLabel, "Prompt #2")
        XCTAssertNil(workspace.mock.generated)

        workspace.generateMockQuestion()
        await finish(workspace)
        workspace.mockTopic = .algorithms
        XCTAssertEqual(workspace.mockQuestion, fixedQuestions[.algorithms]?[1])

        workspace.generateMockQuestion()
        await finish(workspace)
        workspace.end()
        XCTAssertEqual(workspace.mockQuestion, fixedQuestions[.algorithms]?[0])
        XCTAssertNil(workspace.mock.generated)
        XCTAssertFalse(workspace.runGeneratesQuestion)
    }

    func testAReplyWithNoQuestionChangesNothing() async throws {
        let engine = FakeEngine()
        await engine.set(reply: "\n \u{200B} \n\t")
        let workspace = makeWorkspace(engine: engine)
        let before = workspace.mockQuestion
        workspace.generateMockQuestion()
        await finish(workspace)
        XCTAssertEqual(workspace.mockQuestion, before)
        XCTAssertNil(workspace.mock.generated)
        XCTAssertEqual(workspace.message, "No new question: the model's reply had no line of text")
    }

    func testAQuestionForAnotherTrackIsDroppedAndTheHeldSourcesStandInForAMissingRecord() {
        let mock = MockInterview()
        mock.topic = .cybersecurity
        let stale = mock.questionRecorder(held: [], run: { nil })
        mock.topic = .algorithms
        stale("How would you rotate a leaked key?")
        XCTAssertNil(mock.generated, "A question for the old track replaced the new track's question")

        let unrecorded = mock.questionRecorder(held: [.jobDescription], run: { nil })
        mock.star.situation = "A draft outline"
        unrecorded("How would you find a cycle in a linked list?")
        XCTAssertEqual(mock.generated?.sources, [.jobDescription])
        XCTAssertNil(mock.generated?.run)
        XCTAssertEqual(mock.star, StarStory(), "The outline belongs to the question it was written for")
    }

    func testACancelledRequestLeavesTheQuestion() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        let before = workspace.mockQuestion
        workspace.generateMockQuestion()
        try await waitUntil { await engine.isHolding() }
        workspace.cancelAnswer()
        await engine.release()
        XCTAssertEqual(workspace.mockQuestion, before)
        XCTAssertNil(workspace.mock.generated)
    }

    // MARK: Cloud scope (mocked network, real engine)

    func testACloudQuestionRequestIsRefusedWithoutTheJobDescriptionSwitch() async throws {
        let workspace = makeWorkspace(engine: networkEngine())
        useCloud(workspace, sharing: [.history, .resume])
        workspace.jobDescription = posting
        workspace.mockUsesJobDescription = true
        let before = workspace.mockQuestion
        workspace.generateMockQuestion()
        await finish(workspace)
        XCTAssertEqual(workspace.message, "Cloud inference needs permission to send the job description. " + advice)
        XCTAssertTrue(QuestionNetworkProtocol.requestBodies.isEmpty, "The job description reached the network")
        XCTAssertEqual(workspace.mockQuestion, before)

        useCloud(workspace, sharing: [.jobDescription])
        workspace.generateMockQuestion()
        await finish(workspace)
        let bodies = QuestionNetworkProtocol.requestBodies
        XCTAssertEqual(bodies.count, 1)
        let body = String(decoding: try XCTUnwrap(bodies.first), as: UTF8.self)
        XCTAssertTrue(body.contains("JOB-MARKER"), "The shared job description was not sent")
        XCTAssertTrue(body.contains("jobDescription"))
        XCTAssertEqual(workspace.mockQuestion, "How would you plan capacity for Kafka on call?")
        XCTAssertEqual(workspace.mock.generated?.sources, [.jobDescription])
    }

    func testACloudReviewOfAQuestionDerivedFromTheJobDescriptionNeedsItsSwitch() async throws {
        let workspace = makeWorkspace(engine: networkEngine())
        useCloud(workspace, sharing: [.jobDescription, .history])
        workspace.jobDescription = posting
        workspace.mockUsesJobDescription = true
        workspace.generateMockQuestion()
        await finish(workspace)
        XCTAssertNotNil(workspace.mock.generated)
        QuestionNetworkProtocol.reset()

        useCloud(workspace, sharing: [.history])
        workspace.candidate = "I would size partitions for peak throughput."
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        XCTAssertEqual(workspace.message, "Cloud inference needs permission to send the job description. " + advice)
        workspace.scoreMockAnswer()
        await finish(workspace)
        XCTAssertEqual(workspace.message, "Cloud inference needs permission to send the job description. " + advice)
        XCTAssertTrue(QuestionNetworkProtocol.requestBodies.isEmpty, "A question derived from it reached the cloud")
        XCTAssertTrue(workspace.mockReviews.isEmpty)
        XCTAssertTrue(workspace.mockRubricReviews.isEmpty)
    }

    func testTurningTheSwitchOffStopsACloudQuestionRequest() async throws {
        let engine = makeHeldEngine(route: "api.example.com · model", local: false)
        let workspace = makeWorkspace(engine: engine)
        useCloud(workspace, sharing: [.jobDescription])
        workspace.jobDescription = posting
        workspace.mockUsesJobDescription = true
        workspace.generateMockQuestion()
        try await waitUntil { await engine.isHolding() }
        XCTAssertTrue(workspace.busy)
        useCloud(workspace, sharing: [])
        XCTAssertFalse(workspace.busy, "The request went on after its sharing switch was turned off")
        XCTAssertTrue(workspace.message.hasPrefix("Stopped the answer because a cloud sharing switch was turned off."))
        await engine.release()
        XCTAssertNil(workspace.mock.generated)
    }
}
