// Copyright (c) 2026 Vineet Bhatt
//
// "Score against the rubric" on the Mock page (M5), through the `Workspace` facade. Mocked: a fake or
// held engine, a temporary vault, an in-memory API key store and a private UserDefaults suite (see
// TestDoubles.swift). The last test runs the real `InferenceEngine` against a scripted URLProtocol,
// so nothing reaches a model, the network or the Keychain. Every model reply is fixed text written by
// the test: these tests show how the app sends a score and records it, not how any model scores.
import AppKit
import Foundation
import NexusStorage
import SwiftUI
import XCTest
@testable import NexusDesktop
@testable import NexusIntelligence

/// Answers every request with the cloud stream of `reply`, and counts requests.
private final class RubricNetworkProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var reply = ""
    private static var bodies: [Data] = []

    static func run(reply: String) {
        lock.withLock {
            self.reply = reply
            bodies = []
        }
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
        let reply = Self.lock.withLock {
            Self.bodies.append(body)
            return Self.reply
        }
        let chunk = try! JSONSerialization.data(withJSONObject: [
            "choices": [["delta": ["content": reply], "finish_reason": "stop"]],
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
final class RubricScoringWorkspaceTests: WorkspaceTestCase {
    private let endpoint = "https://api.example.com/v1/chat/completions"
    private let typed = "I'd start with EXPLAIN ANALYZE on the slow query to see the plan. If it shows a sequential "
        + "scan on a large table, an index on the filter column is likely to help. I would confirm it by "
        + "comparing the plan and the timing before and after."

    private func modelReply(_ items: [[String: String]]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: ["criteria": items], options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    /// A mocked reply for `typed` on the technical track that scores three criteria and leaves one out.
    private var technicalReply: String {
        modelReply([
            ["id": "accuracy", "level": "mostly", "evidence": "an index on the filter column is likely to help",
             "improvement": "Say when an index would not help."],
            ["id": "mechanism", "level": "partial", "evidence": "If it shows a sequential scan on a large table",
             "improvement": "Explain why a sequential scan is slow here."],
            ["id": "method", "level": "concrete",
             "evidence": "I would confirm it by comparing the plan and the timing",
             "improvement": "Name the data you would compare on."],
        ])
    }

    private func levels(_ review: RubricReview) -> [String: String] {
        guard case .scored(let rows) = review.result else {
            return [:]
        }
        var levels: [String: String] = [:]
        for row in rows {
            switch row.outcome {
            case .scored(let score):
                levels[row.criterion.id] = score.level.name
            case .notScored(let problem):
                levels[row.criterion.id] = "Not scored: " + problem.explanation
            }
        }
        return levels
    }

    private func useCloud(_ workspace: Workspace, consent: Bool, sharing: Set<ContextSource> = []) {
        var settings = workspace.config
        settings.mode = .cloud
        settings.cloudEndpoint = endpoint
        settings.cloudModel = "model"
        settings.cloudConsent = consent
        settings.cloudContext = sharing
        workspace.config = settings
    }

    // MARK: Recording the rows

    func testAScoreRecordsOneRowPerCriterionAndNothingElse() async throws {
        let engine = FakeEngine()
        await engine.set(reply: technicalReply)
        let workspace = makeWorkspace(engine: engine)
        workspace.consentToSave = true
        workspace.mockTopic = .technical
        workspace.candidate = typed
        workspace.scoreMockAnswer()
        XCTAssertTrue(workspace.busy)
        XCTAssertTrue(workspace.runScoresRubric)
        await finish(workspace)

        XCTAssertEqual(workspace.mockRubricReviews.count, 1)
        let review = try XCTUnwrap(workspace.mockRubricReviews.first)
        XCTAssertEqual(review.track, .technical)
        XCTAssertEqual(review.question, workspace.mockQuestion)
        XCTAssertEqual(review.response, typed)
        // The raw reply is not kept: it names levels whose quotes did not ground (CLAUDE.md).
        for child in Mirror(reflecting: review).children {
            if let text = child.value as? String {
                XCTAssertFalse(text.contains("\"criteria\""), "\(child.label ?? "A field") keeps the raw reply")
            }
        }
        guard case .scored(let rows) = review.result else {
            return XCTFail("The mocked reply was rejected: \(review.result)")
        }
        XCTAssertEqual(rows.map(\.criterion.id), ["accuracy", "mechanism", "method", "clarity"])
        XCTAssertEqual(levels(review), [
            "accuracy": "Mostly accurate",
            "mechanism": "Partial",
            "method": "Concrete",
            "clarity": "Not scored: " + CriterionProblem.missing.explanation,
        ])
        guard case .scored(let accuracy) = rows[0].outcome else {
            return XCTFail("accuracy was not scored")
        }
        XCTAssertEqual(accuracy.evidence, "an index on the filter column is likely to help")
        XCTAssertEqual(accuracy.improvement, "Say when an index would not help.")

        // A score is not an answer: no practice review, session entry, earlier turn or saved answer.
        XCTAssertTrue(workspace.mockReviews.isEmpty)
        XCTAssertTrue(workspace.answers.current.isEmpty)
        XCTAssertTrue(workspace.answers.turns(for: .mock).isEmpty)
        XCTAssertTrue(workspace.history.isEmpty)
        let stored = try await Vault.open(at: service.url, keys: service.keys).sessions()
        XCTAssertTrue(stored.entries.isEmpty, "A score was written to the vault")
        XCTAssertEqual(workspace.message, "Scored against the rubric")
        XCTAssertTrue(workspace.hasSessionWork, "A score is work that ending the session discards")
    }

    func testMalformedRepliesAndUngroundedQuotesShowNotScored() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .technical
        workspace.candidate = typed

        await engine.set(reply: "Sure! Here is my assessment: " + technicalReply)
        workspace.scoreMockAnswer()
        await finish(workspace)
        XCTAssertEqual(workspace.mockRubricReviews.last?.result, .notScored(.notAnObject))

        await engine.set(reply: modelReply([
            // A paraphrase, and a level from another criterion.
            ["id": "accuracy", "level": "mostly", "evidence": "adding an index on the filtered column should help",
             "improvement": "x"],
            ["id": "clarity", "level": "accurate", "evidence": "I'd start with EXPLAIN ANALYZE on the slow query",
             "improvement": "x"],
            ["id": "method", "level": "concrete", "evidence": "the plan", "improvement": "x"],
        ]))
        workspace.scoreMockAnswer()
        await finish(workspace)
        let review = try XCTUnwrap(workspace.mockRubricReviews.last)
        XCTAssertEqual(levels(review), [
            "accuracy": "Not scored: " + CriterionProblem.evidenceNotInAnswer.explanation,
            "mechanism": "Not scored: " + CriterionProblem.missing.explanation,
            "method": "Not scored: " + CriterionProblem.evidenceTooShort.explanation,
            "clarity": "Not scored: " + CriterionProblem.levelNotInRubric.explanation,
        ])
        XCTAssertEqual(workspace.mockRubricReviews.count, 2)
    }

    func testQuotesAreCheckedAgainstTheAnswerThatWasSent() async throws {
        let engine = FakeEngine()
        await engine.set(reply: technicalReply)
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .technical
        workspace.candidate = typed
        let question = workspace.mockQuestion
        workspace.scoreMockAnswer()
        // Edited while the score streams: the quotes still come from the answer that was sent.
        workspace.candidate = "Something else entirely, with none of the quoted words."
        workspace.mockTopic = .behavioral
        workspace.mockIndex = 1
        await finish(workspace)

        let review = try XCTUnwrap(workspace.mockRubricReviews.first)
        XCTAssertEqual(review.response, typed)
        XCTAssertEqual(review.question, question)
        XCTAssertEqual(review.track, .technical)
        XCTAssertEqual(levels(review)["accuracy"], "Mostly accurate")
        let sent = await engine.requests
        XCTAssertEqual(sent.first?.scoring?.answer, typed)
    }

    func testTheStatusLineSaysScoredOnlyWhenACriterionShowsALevel() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .technical
        workspace.candidate = typed
        let cases: [(String, String)] = [
            ("Sure! Here is my assessment.", "Not scored: the model's reply was not in the expected format"),
            (modelReply([["id": "accuracy", "level": "mostly", "evidence": "an index on the filtered column helps",
                          "improvement": "Say when an index would not help."]]),
             "Not scored: no criterion could be shown with a level"),
            (technicalReply, "Scored against the rubric"),
        ]
        for (reply, status) in cases {
            await engine.set(reply: reply)
            workspace.scoreMockAnswer()
            await finish(workspace)
            XCTAssertEqual(workspace.message, status, reply)
        }
        XCTAssertEqual(workspace.mockRubricReviews.count, 3)
        // The words themselves, for each kind of result.
        XCTAssertEqual(AnswerSession.scoringReport(.notScored(.empty)),
                       "Not scored: the model's reply was not in the expected format")
        XCTAssertEqual(AnswerSession.scoringReport(.scored([])), "Not scored: no criterion could be shown with a level")
    }

    func testScoringAgainAfterARejectedReplyAsksTheModelAgain() async throws {
        // Mocked network: the real engine, with its answer cache on, against a scripted URLProtocol.
        RubricNetworkProtocol.run(reply: "Here is the score.")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RubricNetworkProtocol.self]
        let engine = InferenceEngine(session: URLSession(configuration: configuration))
        let workspace = makeWorkspace(engine: engine)
        useCloud(workspace, consent: true)
        var settings = workspace.config
        settings.cacheEnabled = true
        workspace.config = settings
        workspace.mockTopic = .technical
        workspace.candidate = typed
        workspace.scoreMockAnswer()
        await finish(workspace)
        XCTAssertEqual(workspace.mockRubricReviews.last?.result, .notScored(.notAnObject))
        XCTAssertEqual(RubricNetworkProtocol.requestBodies.count, 1)

        RubricNetworkProtocol.run(reply: technicalReply)
        workspace.scoreMockAnswer()
        await finish(workspace)
        XCTAssertEqual(RubricNetworkProtocol.requestBodies.count, 1, "The second score came from the cache")
        XCTAssertEqual(levels(try XCTUnwrap(workspace.mockRubricReviews.last))["method"], "Concrete")
        XCTAssertEqual(workspace.message, "Scored against the rubric")
    }

    // MARK: What the request carries

    func testAScoreIsSentAsDataWithNoEarlierTurnAndBecomesNoTurn() async throws {
        let engine = FakeEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .cybersecurity
        workspace.candidate = typed
        // A practice review first, so the Mock page has an earlier turn.
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        XCTAssertEqual(workspace.answers.turns(for: .mock).count, 1)

        await engine.set(reply: technicalReply)
        workspace.scoreMockAnswer()
        await finish(workspace)
        var requests = await engine.requests
        XCTAssertEqual(requests.count, 2)
        let score = requests[1]
        XCTAssertEqual(score.scoring, RubricScoringRequest(track: .cybersecurity, question: workspace.mockQuestion,
                                                           answer: typed))
        XCTAssertTrue(score.history.isEmpty, "A score carried an earlier turn")
        XCTAssertTrue(score.derivedSources.isEmpty)
        XCTAssertEqual(score.question, RubricPrompt.requestLabel)
        XCTAssertEqual(score.mode, .cybersecurity)

        // The next review sees the first review as its earlier turn, never the score.
        await engine.set(reply: "second feedback")
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        requests = await engine.requests
        XCTAssertEqual(requests.count, 3)
        XCTAssertEqual(requests[2].history.map(\.answer), ["fake answer"])
        XCTAssertNil(requests[2].scoring)
        XCTAssertEqual(workspace.mockReviews.map(\.feedback), ["fake answer", "second feedback"],
                       "The free-text review is unchanged")
        XCTAssertFalse(workspace.runScoresRubric)
        XCTAssertEqual(workspace.mockRubricReviews.count, 1)
    }

    func testTheScoreGoesWithTheSessionsInferenceSettings() async throws {
        let engine = FakeEngine()
        await engine.set(reply: technicalReply)
        let workspace = makeWorkspace(engine: engine)
        useCloud(workspace, consent: true)
        workspace.candidate = typed
        workspace.scoreMockAnswer()
        await finish(workspace)
        let configurations = await engine.configurations
        XCTAssertEqual(configurations.count, 1)
        let sent = try XCTUnwrap(configurations.first)
        XCTAssertEqual(sent.mode, .cloud)
        XCTAssertTrue(sent.cloudConsent)
        XCTAssertEqual(sent.cloudEndpoint, endpoint)
        XCTAssertEqual(sent.cloudContext, [])
        XCTAssertEqual(keyStore.reads, [endpoint], "The key came from the injected store, as for every cloud answer")

        // Without consent no key is read, and the engine is told consent is off.
        let refused = FakeEngine()
        let other = makeWorkspace(engine: refused)
        useCloud(other, consent: false)
        other.candidate = typed
        other.scoreMockAnswer()
        await finish(other)
        let withoutConsent = await refused.configurations
        XCTAssertEqual(withoutConsent.map(\.cloudConsent), [false])
        XCTAssertEqual(keyStore.reads, [endpoint])
    }

    // MARK: When nothing is scored

    func testNothingIsScoredWithoutAnAnswerOrWhileBusy() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.candidate = " \n\t "
        workspace.scoreMockAnswer()
        XCTAssertFalse(workspace.busy, "A blank answer was scored")

        workspace.candidate = typed
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        try await waitUntil { await engine.isHolding(0) }
        let run = workspace.answers.runInProgress
        workspace.scoreMockAnswer()
        XCTAssertFalse(workspace.runScoresRubric, "A score replaced the running review")
        await engine.release(0)
        await run?.value
        XCTAssertTrue(workspace.mockRubricReviews.isEmpty)
        XCTAssertEqual(workspace.mockReviews.count, 1)
    }

    func testACancelledOrEndedScoreRecordsNothing() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.candidate = typed
        workspace.scoreMockAnswer()
        try await waitUntil { await engine.isHolding(0) }
        var run = workspace.answers.runInProgress
        workspace.cancelAnswer()
        await engine.release(0)
        await run?.value
        XCTAssertTrue(workspace.mockRubricReviews.isEmpty, "A cancelled score was recorded")

        workspace.scoreMockAnswer()
        try await waitUntil { await engine.isHolding(1) }
        run = workspace.answers.runInProgress
        workspace.end()
        await engine.release(1)
        await run?.value
        XCTAssertTrue(workspace.mockRubricReviews.isEmpty, "The ended session's score was recorded")
        XCTAssertFalse(workspace.runScoresRubric)
    }

    func testEndingTheSessionClearsTheScores() async throws {
        let engine = FakeEngine()
        await engine.set(reply: technicalReply)
        let workspace = makeWorkspace(engine: engine)
        workspace.candidate = typed
        workspace.scoreMockAnswer()
        await finish(workspace)
        XCTAssertEqual(workspace.mockRubricReviews.count, 1)
        workspace.end()
        XCTAssertTrue(workspace.mockRubricReviews.isEmpty)
        XCTAssertFalse(workspace.runScoresRubric)
    }

    // MARK: Cloud consent (CRIT-1)

    func testWithdrawingConsentStopsACloudScore() async throws {
        let cases: [(String, (inout InferenceConfiguration) -> Void)] = [
            ("cloud processing was turned off", { $0.cloudConsent = false }),
            ("inference was switched to Local", { $0.mode = .local }),
        ]
        for (reason, narrow) in cases {
            let engine = makeHeldEngine(route: "api.example.com · model")
            let workspace = makeWorkspace(engine: engine)
            useCloud(workspace, consent: true)
            workspace.candidate = typed
            workspace.scoreMockAnswer()
            try await waitUntil { await engine.isHolding(0) }
            let run = workspace.answers.runInProgress
            var settings = workspace.config
            narrow(&settings)
            workspace.config = settings
            XCTAssertFalse(workspace.busy, reason)
            XCTAssertTrue(workspace.message.hasPrefix("Stopped the answer because " + reason), workspace.message)
            await engine.release(0)
            await run?.value
            XCTAssertTrue(workspace.mockRubricReviews.isEmpty, reason + ": a stopped score was recorded")
        }
    }

    func testTheRealEngineRefusesACloudScoreWithoutConsentAndSendsOnlyDataWithIt() async throws {
        RubricNetworkProtocol.run(reply: technicalReply)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RubricNetworkProtocol.self]
        let engine = InferenceEngine(session: URLSession(configuration: configuration))

        let refused = makeWorkspace(engine: engine)
        useCloud(refused, consent: false)
        refused.candidate = typed
        refused.scoreMockAnswer()
        await finish(refused)
        XCTAssertEqual(refused.message, InferenceFailure.cloudDisabled.localizedDescription)
        XCTAssertTrue(RubricNetworkProtocol.requestBodies.isEmpty, "A score left the Mac without consent")
        XCTAssertTrue(refused.mockRubricReviews.isEmpty)

        // Earlier turns may be shared, so only the score itself can keep its review out.
        let workspace = makeWorkspace(engine: engine)
        useCloud(workspace, consent: true, sharing: [.history])
        workspace.mockTopic = .technical
        workspace.candidate = typed
        workspace.ask(workspace.mockReviewPrompt, as: .mock, page: .mock)
        await finish(workspace)
        XCTAssertEqual(RubricNetworkProtocol.requestBodies.count, 1)
        workspace.scoreMockAnswer()
        await finish(workspace)
        let bodies = RubricNetworkProtocol.requestBodies
        XCTAssertEqual(bodies.count, 2)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodies[1]) as? [String: Any])
        let messages = try XCTUnwrap(object["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.map { $0["role"] as? String }, ["system", "user"], "An earlier turn was sent")
        XCTAssertEqual(messages[0]["content"] as? String, RubricPrompt.instruction(for: .technical))
        let user = try XCTUnwrap(messages[1]["content"] as? String)
        let fields = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(user.utf8)) as? [String: String])
        XCTAssertEqual(fields, ["interviewQuestion": workspace.mockQuestion, "candidateAnswer": typed])
        XCTAssertEqual(levels(try XCTUnwrap(workspace.mockRubricReviews.first))["method"], "Concrete")
    }
}

/// What assistive apps read from the rubric estimate card (M5). Mocked: a temporary vault and a fake
/// engine; the card is hosted offscreen and SwiftUI's accessibility tree is read in process, as
/// SpokenQuestionCardAccessibilityTests does. This is SwiftUI's tree, not VoiceOver's speech, and the
/// card's look is not checked: both stay on-screen checks.
@MainActor
final class RubricEstimateCardAccessibilityTests: WorkspaceTestCase {
    private let typed = "I'd start with EXPLAIN ANALYZE on the slow query to see the plan, and I would confirm it "
        + "by comparing the plan and the timing before and after."

    /// The card, offscreen, with its accessibility tree turned on (see SpokenQuestionCardAccessibilityTests).
    private func hostCard(_ workspace: Workspace) -> NSView {
        _ = NSApplication.shared
        let setter = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        let attribute = "AXEnhancedUserInterface"
        _ = NSApp.perform(setter, with: true as NSNumber, with: attribute)
        addTeardownBlock {
            MainActor.assumeIsolated {
                _ = NSApp.perform(setter, with: false as NSNumber, with: attribute)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 1_600),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        // The width a card gets in the narrowest window: 740 points, less the sidebar's 212 and the
        // page's padding (StudioRenderTests).
        let host = NSHostingView(rootView: RubricEstimateCard().environmentObject(workspace).frame(width: 476))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        addTeardownBlock {
            MainActor.assumeIsolated {
                window.close()
            }
        }
        return host
    }

    /// Every label and string value in the tree, in order.
    private func texts(in view: NSView) -> [String] {
        view.layoutSubtreeIfNeeded()
        var found: [String] = []
        let valueSelector = NSSelectorFromString("accessibilityValue")
        func visit(_ node: AnyObject) {
            if let label = node.accessibilityLabel?() ?? nil, !label.isEmpty {
                found.append(label)
            }
            if node.responds(to: valueSelector),
               let value = node.perform(valueSelector)?.takeUnretainedValue() as? String, !value.isEmpty {
                found.append(value)
            }
            for child in (node.accessibilityChildren?() ?? nil) ?? [] {
                visit(child as AnyObject)
            }
        }
        for child in view.accessibilityChildren() ?? [] {
            visit(child as AnyObject)
        }
        return found
    }

    func testEachRowIsReadWithItsNameLevelEstimateQuoteAndImprovementOrWhyItIsNotScored() async throws {
        let engine = FakeEngine()
        let items: [[String: String]] = [
            ["id": "method", "level": "concrete",
             "evidence": "I would confirm it by comparing the plan and the timing",
             "improvement": "Name the data you would compare on."],
        ]
        let data = try JSONSerialization.data(withJSONObject: ["criteria": items], options: [.sortedKeys])
        await engine.set(reply: String(decoding: data, as: UTF8.self))
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .technical
        workspace.candidate = typed
        workspace.scoreMockAnswer()
        await finish(workspace)
        await engine.set(reply: "Here is the score.")
        workspace.scoreMockAnswer()
        await finish(workspace)
        XCTAssertEqual(workspace.mockRubricReviews.count, 2)

        let all = texts(in: hostCard(workspace)).joined(separator: "\n")
        for expected in [
            "Practical method", "Concrete", "Estimate",
            "I would confirm it by comparing the plan and the timing", "Name the data you would compare on.",
            "Clarity", "Not scored", CriterionProblem.missing.explanation,
            "Whole answer", RubricOutputProblem.notAnObject.explanation,
        ] {
            XCTAssertTrue(all.contains(expected), "Assistive apps cannot read \u{201C}\(expected)\u{201D}:\n\(all)")
        }
    }

    func testNoLevelWithoutAGroundedQuoteAndNoRefusedScoreIsShown() async throws {
        let engine = FakeEngine()
        let items: [[String: String]] = [
            ["id": "method", "level": "concrete",
             "evidence": "I would confirm it by comparing the plan and the timing",
             "improvement": "Name the data you would compare on."],
            // Not in the answer, so "Uneven" must not show.
            ["id": "clarity", "level": "uneven", "evidence": "I would first look at the slow query plan",
             "improvement": "Lead with the index you would add."],
            // A grounded quote, but the improvement states a score, so neither shows.
            ["id": "mechanism", "level": "clear", "evidence": "comparing the plan and the timing before and after",
             "improvement": "This is a 9/10 answer already."],
        ]
        let data = try JSONSerialization.data(withJSONObject: ["criteria": items], options: [.sortedKeys])
        await engine.set(reply: String(decoding: data, as: UTF8.self))
        let workspace = makeWorkspace(engine: engine)
        workspace.mockTopic = .technical
        workspace.candidate = typed
        workspace.scoreMockAnswer()
        await finish(workspace)

        let all = texts(in: hostCard(workspace)).joined(separator: "\n")
        XCTAssertTrue(all.contains("Concrete"), "Control: the grounded level is read:\n\(all)")
        XCTAssertTrue(all.contains(CriterionProblem.evidenceNotInAnswer.explanation))
        XCTAssertTrue(all.contains(CriterionProblem.improvementStatesScore.explanation))
        for hidden in ["Uneven", "uneven", "9/10", "Lead with the index", "\"criteria\"", "What the model returned"] {
            XCTAssertFalse(all.contains(hidden), "The card shows \u{201C}\(hidden)\u{201D}:\n\(all)")
        }
    }
}
