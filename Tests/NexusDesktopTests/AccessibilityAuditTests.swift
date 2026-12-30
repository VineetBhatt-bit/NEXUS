// Copyright (c) 2026 Vineet Bhatt
//
// The in-process accessibility audit (AccessibilityAudit.swift) and its results for every page of
// the studio (release criterion 5, M2).
//
// What each class is:
//   - AccessibilityAuditRuleTests: real tests of the audit's rules on plain values.
//   - AccessibilityAuditFixtureTests: real tests of the audit on small SwiftUI views written here,
//     with and without the defects it must find. No fake is involved.
//   - PageAccessibilityAuditTests: mocked. `WorkspaceTestCase` supplies a temporary vault, a fake
//     or held engine, a fake runner, a fake key store and a fake capture service; on Models, an
//     engine whose inventory waits (HeldInventoryEngine, below) or a model check that waits
//     (FakeModelCheck) holds a busy state. Heard speech and a running source are fed straight to the
//     capture controller. No microphone, screen, model, Docker, Keychain item or network is used.
//
// Every page is hosted offscreen and SwiftUI's accessibility tree is read in process. This is not
// VoiceOver: what VoiceOver says, and reaching each control with the keyboard, stay on-screen
// checks (docs/ON_SCREEN_CHECKS.md, Part 11). The sidebar's page rows, menus while open, alerts and
// the save panel are not read (see AccessibilityAudit.swift).
import AppKit
import SwiftUI
import XCTest
@testable import NexusCapture
@testable import NexusDesktop
import NexusIntelligence
import NexusStorage

// MARK: - The rules

final class AccessibilityAuditRuleTests: XCTestCase {
    private func generic(_ symbol: String) -> String? {
        ["minus.circle": "Remove", "doc.on.doc": "Copy"][symbol]
    }

    func testAControlWithNoNameIsReported() {
        let field = AuditedControl(role: "AXTextField", label: "  ")
        XCTAssertEqual(AccessibilityAuditRules.findings(in: [field], genericName: generic), [.unlabelled(field)])
    }

    func testAnImageOnlyButtonNamedOnlyByItsSymbolIsReported() {
        let bare = AuditedControl(role: "AXButton", label: "remove", symbol: "minus.circle")
        let named = AuditedControl(role: "AXButton", label: "Remove test case 2", symbol: "minus.circle")
        XCTAssertEqual(AccessibilityAuditRules.findings(in: [bare, named], genericName: generic),
                       [.imageOnlyWithoutLabel(bare, generic: "Remove")])
    }

    func testASymbolsOwnNameIsNotAName() {
        let button = AuditedControl(role: "AXButton", label: "chevron.left.forwardslash.chevron.right")
        XCTAssertEqual(AccessibilityAuditRules.findings(in: [button], genericName: generic),
                       [.imageOnlyWithoutLabel(button, generic: button.label)])
        XCTAssertFalse(AccessibilityAuditRules.looksLikeSymbolName("Use as question: a.b"))
        XCTAssertFalse(AccessibilityAuditRules.looksLikeSymbolName("Remove"))
    }

    /// A button that shows text has no symbol, so words that happen to match a symbol's description
    /// are its own.
    func testAButtonThatShowsTextIsNotImageOnly() {
        let copy = AuditedControl(role: "AXButton", label: "Copy")
        XCTAssertEqual(AccessibilityAuditRules.findings(in: [copy], genericName: generic), [])
    }

    func testControlsThatShareANameAreReportedOnceInPageOrder() {
        let first = AuditedControl(role: "AXButton", label: "Copy")
        let other = AuditedControl(role: "AXButton", label: "Start mic")
        let second = AuditedControl(role: "AXButton", label: " copy ")
        let field = AuditedControl(role: "AXTextArea", label: "Standard input")
        let button = AuditedControl(role: "AXButton", label: "Standard  input", enabled: false)
        let findings = AccessibilityAuditRules.findings(in: [first, other, field, second, button],
                                                        genericName: generic)
        XCTAssertEqual(findings, [.sharedLabel("Copy", [first, second]),
                                  .sharedLabel("Standard input", [field, button])])
    }

    /// A named busy indicator is a control SwiftUI no longer gives as a control; a spinner with no
    /// name is a spinner, and is not part of the name checks.
    func testANamedBusyIndicatorIsReported() {
        let refresh = AuditedControl(role: "AXBusyIndicator", label: "Refresh inventory")
        let spinner = AuditedControl(role: "AXBusyIndicator", label: "")
        let other = AuditedControl(role: "AXBusyIndicator", label: "")
        XCTAssertEqual(AccessibilityAuditRules.findings(in: [refresh, spinner, other], genericName: generic),
                       [.controlShownAsBusyIndicator(refresh)])
    }

    func testDistinctNamesGiveNoFinding() {
        let controls = [
            AuditedControl(role: "AXButton", label: "Copy python code, block 1"),
            AuditedControl(role: "AXButton", label: "Copy python code, block 2"),
            AuditedControl(role: "AXCheckBox", label: "Include system audio"),
            AuditedControl(role: "AXButton", label: "Remove test case 1", symbol: "minus.circle"),
        ]
        XCTAssertEqual(AccessibilityAuditRules.findings(in: controls, genericName: generic), [])
    }
}

// MARK: - The audit on views written here

@MainActor
final class AccessibilityAuditFixtureTests: XCTestCase {
    private func audit<Content: View>(
        _ view: Content
    ) -> (controls: [AuditedControl], findings: [AccessibilityFinding]) {
        let window = AccessibilityTree.host(view.frame(width: 500), size: NSSize(width: 560, height: 700), in: self)
        let controls = AccessibilityTree.controls(in: window)
        let findings = AccessibilityAuditRules.findings(in: controls, genericName: AccessibilityTree.genericName)
        return (controls, findings)
    }

    /// The three defects the audit exists for, each seeded once.
    func testTheAuditFindsEachSeededDefect() {
        let result = audit(VStack {
            Text("Endpoint")
            TextField("Full HTTPS endpoint", text: .constant(""))
                .textFieldStyle(.plain)
            Button {} label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.plain)
            Button("Copy") {}
            Button("Copy") {}
            Button("Start mic") {}
        })
        let all = result.findings.map(\.description).joined(separator: "\n")
        XCTAssertEqual(result.controls.count, 5, "Control: the audit read \(result.controls)")
        XCTAssertEqual(result.findings.count, 3, all)
        XCTAssertTrue(result.findings.contains(.unlabelled(AuditedControl(role: "AXTextField", label: ""))), all)
        XCTAssertTrue(result.findings.contains {
            if case .imageOnlyWithoutLabel(let control, _) = $0 {
                return control.symbol == "minus.circle"
            }
            return false
        }, all)
        XCTAssertTrue(result.findings.contains {
            if case .sharedLabel(let label, let controls) = $0 {
                return label == "Copy" && controls.count == 2
            }
            return false
        }, all)
    }

    /// The same controls, named as the studio names them, give nothing to report.
    func testTheSameControlsWithNamesPass() {
        let result = audit(VStack {
            Text("Endpoint")
            TextField("Full HTTPS endpoint", text: .constant(""))
                .textFieldStyle(.plain)
                .accessibilityLabel("Endpoint")
            Button {} label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove test case 2")
            Button("Copy") {}
                .accessibilityLabel("Copy python code, block 1")
            Button("Copy") {}
                .accessibilityLabel("Copy python code, block 2")
            Picker("Speech", selection: .constant(1)) {
                Text("Automatic").tag(1)
            }
        })
        XCTAssertEqual(result.controls.map(\.label),
                       ["Endpoint", "Remove test case 2", "Copy python code, block 1", "Copy python code, block 2",
                        "Speech"],
                       "Control: a pop-up is named by the label SwiftUI draws beside it")
        XCTAssertEqual(result.findings, [], result.findings.map(\.description).joined(separator: "\n"))
    }

    /// A spinner in a button's label makes SwiftUI give the button as a busy indicator; hidden from
    /// assistive apps, the button stays a button. A spinner of its own is no finding.
    func testASpinnerInAButtonsLabelIsFoundAndHidingItFixesIt() {
        let shown = audit(Button {} label: {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.mini)
                Text("Refresh inventory")
            }
        })
        XCTAssertEqual(shown.findings, [.controlShownAsBusyIndicator(AuditedControl(role: "AXBusyIndicator",
                                                                                   label: "Refresh inventory"))],
                       "\(shown.controls)")
        let hidden = audit(VStack {
            Button {} label: {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityHidden(true)
                    Text("Refresh inventory")
                }
            }
            ProgressView()
                .controlSize(.small)
        })
        XCTAssertEqual(hidden.controls.map(\.role), ["AXButton", "AXBusyIndicator"], "\(hidden.controls)")
        XCTAssertEqual(hidden.findings, [], hidden.findings.map(\.description).joined(separator: "\n"))
    }

    /// Controls inside a closed disclosure group are read: the audit opens it first.
    func testTheAuditOpensDisclosureGroups() {
        let result = audit(DisclosureGroup("macOS capture permissions") {
            Button {} label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.plain)
        })
        XCTAssertEqual(result.controls.map(\.role), ["AXDisclosureTriangle", "AXButton"],
                       "The audit did not open the group: \(result.controls)")
        XCTAssertEqual(result.findings.count, 1, result.findings.map(\.description).joined(separator: "\n"))
    }
}

// MARK: - Every page of the studio

/// An engine whose model inventory waits until the test lets it go, so a page can be read while
/// "Refresh inventory" works. Mocked: it answers no question. A held call gives up after
/// `gateDeadline`, so a test that never releases it cannot hang.
private actor HeldInventoryEngine: AnswerEngine {
    private var held: [UUID: CheckedContinuation<Void, Never>] = [:]

    func answer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                onEvent: @escaping InferenceEngine.EventHandler) async throws {}

    func clearCache() async {}

    func localModels() async throws -> [LocalModel] {
        try await localModels(at: .standard)
    }

    func localModels(at endpoint: OllamaEndpoint) async throws -> [LocalModel] {
        let id = UUID()
        await withCheckedContinuation { continuation in
            held[id] = continuation
            Task {
                try? await Task.sleep(nanoseconds: gateDeadline)
                self.letGo(id)
            }
        }
        return []
    }

    func release() {
        for id in Array(held.keys) {
            letGo(id)
        }
    }

    private func letGo(_ id: UUID) {
        held.removeValue(forKey: id)?.resume()
    }
}

/// Mocked: see the file's header.
@MainActor
final class PageAccessibilityAuditTests: WorkspaceTestCase {
    /// The studio's default size; the narrowest window is 740 points wide.
    private let studioSize = NSSize(width: 1_180, height: 2_400)

    private func workspace(engine: any AnswerEngine = FakeEngine()) -> Workspace {
        makeWorkspace(engine: engine, confirmExit: { _ in true })
    }

    /// The controls of `page` in the studio window, after pressing each of `pressing` in turn.
    private func controls(_ workspace: Workspace, page: Page, pressing: [String] = [],
                          width: CGFloat? = nil, file: StaticString = #filePath,
                          line: UInt = #line) -> [AuditedControl] {
        workspace.page = page
        var size = studioSize
        size.width = width ?? size.width
        let window = AccessibilityTree.host(StudioWindow().environmentObject(workspace), size: size, in: self)
        for label in pressing {
            XCTAssertTrue(AccessibilityTree.press(label, in: window), "No \u{201C}\(label)\u{201D} to press",
                          file: file, line: line)
        }
        return AccessibilityTree.controls(in: window)
    }

    /// Fails with every finding, and checks first that `expected` controls were read, so a page that
    /// did not render cannot pass.
    private func assertClean(_ controls: [AuditedControl], expected: [String], _ context: String,
                             file: StaticString = #filePath, line: UInt = #line) {
        let labels = controls.map(\.label)
        for name in expected {
            XCTAssertTrue(labels.contains(name), "Control (\(context)): no \u{201C}\(name)\u{201D} in \(labels)",
                          file: file, line: line)
        }
        let findings = AccessibilityAuditRules.findings(in: controls, genericName: AccessibilityTree.genericName)
        XCTAssertEqual(findings, [], "\(context):\n" + findings.map(\.description).joined(separator: "\n"),
                       file: file, line: line)
    }

    private func hear(_ workspace: Workspace, _ lines: [(String, String, Bool)]) {
        for (source, text, final) in lines {
            let update = TranscriptUpdate(segment: UUID(), text: text, language: "en-US", final: final)
            workspace.capture.receive(update, source: source)
        }
    }

    /// An answer with two code blocks in one language, so each block has its own copy button.
    private let twoBlockAnswer = "Use a heap.\n\n\u{60}\u{60}\u{60}python\nimport heapq\n\u{60}\u{60}\u{60}\n\n"
        + "Then pop.\n\n\u{60}\u{60}\u{60}python\nheapq.heappop(h)\n\u{60}\u{60}\u{60}\n"

    private func tinyJPEG() throws -> Data {
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 4, bitsPerSample: 8,
                                     samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        return try XCTUnwrap(image?.representation(using: .jpeg, properties: [:]))
    }

    // MARK: Pages in a new session

    func testEveryPageOfANewSessionHasNoFinding() {
        let expected: [Page: [String]] = [
            .dashboard: ["Open live session", "End session"],
            .live: ["I have consent to capture this session and use live assistance.", "Start mic", "Speech"],
            .coding: ["Generate solution", "Add test case", "Language"],
            .mock: ["Review my response", "Interview track"],
            .knowledge: ["Import text or PDF…", "Profile"],
            .history: ["Open Privacy"],
            .analytics: ["Export report"],
            .models: ["Refresh inventory", "Ollama port"],
            .privacy: ["Delete everything…", "Route"],
            .api: ["Save provider", "Update Keychain credential"],
            .performance: ["End session"],
            .about: ["End session"],
        ]
        for page in Page.allCases {
            let found = controls(workspace(), page: page)
            assertClean(found, expected: expected[page] ?? [], page.rawValue)
        }
    }

    func testEveryPageAtTheNarrowestWindowHasNoFinding() {
        for page in Page.allCases {
            let found = controls(workspace(), page: page, width: 740)
            assertClean(found, expected: ["End session"], page.rawValue + ", narrowest window")
        }
    }

    // MARK: Live session

    func testTheLivePageWithCaptureAReviewAndAnAnswerHasNoFinding() async throws {
        let engine = FakeEngine()
        await engine.set(reply: twoBlockAnswer)
        let studio = workspace(engine: engine)
        studio.authorized = true
        // "Okay." is heard twice from the interviewer and once from the microphone, so two lines
        // read the same, and three have the same words.
        hear(studio, [
            (TranscriptLine.systemAudio, "We store events in Postgres.", true),
            (TranscriptLine.systemAudio, "Okay.", true),
            (TranscriptLine.microphone, "Okay.", true),
            (TranscriptLine.systemAudio, "Okay.", true),
            (TranscriptLine.systemAudio, "How would you make the reads faster?", true),
            (TranscriptLine.microphone, "I would start with an index.", true),
            (TranscriptLine.systemAudio, "And how would you keep it small", false),
        ])
        studio.capture.isMicrophoneActive = true
        studio.capture.isScreenActive = true
        studio.capture.screenText = "SELECT * FROM events WHERE id = 1"
        studio.capture.frozenJPEG = try tinyJPEG()
        studio.reviewSpokenQuestion()
        XCTAssertNotNil(studio.spokenReview, "Control: no review opened")
        studio.ask("What is a heap?", as: .technical, page: .live)
        await finish(studio)
        XCTAssertEqual(studio.answer, twoBlockAnswer, "Control: the answer did not arrive")

        let found = controls(studio, page: .live)
        assertClean(found, expected: ["Stop mic", "Stop sharing", "Pause mic", "Analysis region",
                                      "Attach this OCR text", "Discard image", "Discard", "Copy response",
                                      "Review again…", "Open Microphone settings",
                                      "Send System audio: Okay., line 2", "Send Microphone: Okay.",
                                      "Send System audio: Okay., line 4", "Use as question: Okay., line 3",
                                      "Copy python code, block 2 of 2"], "Live, capturing with a review")
    }

    func testTheLivePageWithAPausedMicrophoneHasNoFinding() {
        let studio = workspace()
        studio.authorized = true
        studio.capture.isMicrophoneActive = true
        studio.capture.pauseMicrophone()
        XCTAssertTrue(studio.capture.isMicrophonePaused, "Control: the microphone did not pause")
        assertClean(controls(studio, page: .live), expected: ["Resume mic"], "Live, microphone paused")
    }

    func testThePagesWhileAnAnswerIsGeneratedHaveNoFinding() async throws {
        let engine = makeHeldEngine()
        let studio = workspace(engine: engine)
        studio.question = "What is a heap?"
        studio.ask(studio.question, as: .technical, page: .live)
        try await waitUntil { await engine.isHolding(0) }
        XCTAssertTrue(studio.busy, "Control: no answer is being generated")
        assertClean(controls(studio, page: .live), expected: ["Cancel"], "Live, generating")
        assertClean(controls(studio, page: .dashboard), expected: ["Stop"], "Dashboard, generating")
    }

    // MARK: Coding workspace

    func testTheCodingPageWithTestCasesAnAnswerAndAReportHasNoFinding() async throws {
        let engine = FakeEngine()
        await engine.set(reply: twoBlockAnswer)
        let studio = workspace(engine: engine)
        studio.problem = "Return the smallest item."
        studio.ask(studio.problem, as: .algorithms, page: .coding)
        await finish(studio)
        studio.draftCode = "print(1)"
        studio.caseRows = [CaseRow(input: "1", expected: "1"), CaseRow(input: "2", expected: "2"),
                           CaseRow(input: "3", expected: "3")]
        studio.report = FakeRunner.report(forCall: 0)
        let found = controls(studio, page: .coding)
        assertClean(found, expected: ["Copy generated code to editor", "Run isolated tests", "Load practice exercise",
                                      "Standard input, test case 3", "Remove test case 3",
                                      "Copy python code, block 2 of 2"],
                    "Coding, three test cases and an answer")
    }

    // MARK: Mock studio

    func testTheMockPageWithReviewsAScoreAndTheStarHelperHasNoFinding() async throws {
        let engine = FakeEngine()
        let studio = workspace(engine: engine)
        studio.mockTopic = .behavioral
        studio.candidate = "I led the migration and I measured the error rate before and after."
        // The same question reviewed twice, as MOCK.3 does.
        for _ in 0..<2 {
            studio.ask(studio.mockReviewPrompt, as: .mock, page: .mock)
            await finish(studio)
        }
        XCTAssertEqual(studio.mockReviews.count, 2, "Control: the reviews were not kept")
        await engine.set(reply: "Not a rubric reply.")
        studio.scoreMockAnswer()
        await finish(studio)
        XCTAssertEqual(studio.mockRubricReviews.count, 1, "Control: no rubric estimate")
        let found = controls(studio, page: .mock)
        let question = studio.mockReviews[0].question
        assertClean(found, expected: ["Use as my response", "Situation", "Score against the rubric",
                                      question + ", review 2 of 2"],
                    "Mock, two reviews of one question and a score")
    }

    // MARK: Session history

    /// Two answers to one question, saved in the same minute: the rows show the same question,
    /// time and mode, and each answer has two code blocks.
    func testTheHistoryPageWithSavedAnswersHasNoFinding() async throws {
        let minute = (Date().timeIntervalSinceReferenceDate / 60).rounded(.down) * 60 - 3_600
        let dates = [Date(timeIntervalSinceReferenceDate: minute + 5),
                     Date(timeIntervalSinceReferenceDate: minute + 40)]
        let vault = try Vault.open(at: service.url, keys: service.keys)
        for date in dates {
            try await vault.save(SessionEntry(date: date, mode: "Technical", question: "What is a heap?",
                                              answer: twoBlockAnswer, model: "m", firstTokenMS: nil, elapsedMS: 1))
        }
        let studio = workspace()
        studio.consentToSave = true
        await studio.reload()
        XCTAssertEqual(studio.history.count, 2, "Control: the saved answers were not read")

        let found = controls(studio, page: .history)
        let deletes = dates.map(AccessibilityNames.deleteSavedAnswer(date:))
        assertClean(found, expected: ["Search questions or responses"] + deletes,
                    "History, two saved answers to one question in one minute")
        XCTAssertEqual(found.filter { $0.label.hasPrefix("Copy python code") }.count, 4,
                       "Control: not every code block was read: \(found)")
    }

    // MARK: System pages

    /// While the window's own refresh of the model inventory runs, "Refresh inventory" shows a
    /// spinner and stays a button.
    func testTheModelsPageWhileTheInventoryLoadsHasNoFinding() async throws {
        let engine = HeldInventoryEngine()
        addTeardownBlock {
            await engine.release()
        }
        let studio = workspace(engine: engine)
        studio.page = .models
        let window = AccessibilityTree.host(StudioWindow().environmentObject(studio), size: studioSize, in: self)
        for _ in 0..<200 where !studio.loadingModels {
            AccessibilityTree.settle(window)
        }
        XCTAssertTrue(studio.loadingModels, "Control: the inventory is not loading")
        assertClean(AccessibilityTree.controls(in: window), expected: ["Refresh inventory"],
                    "Models, inventory loading")
    }

    /// While "Check model" runs it shows a spinner and stays a button.
    func testTheModelsPageWhileAModelIsCheckedHasNoFinding() async throws {
        let engine = FakeEngine()
        await engine.set(models: [FakeEngine.model("qwen3-coder:30b")])
        let check = FakeModelCheck()
        await check.set(holds: true)
        addTeardownBlock {
            await check.release()
        }
        let studio = Workspace(engine: engine, vaultService: service, codeRunner: runner, keyStore: keyStore,
                               modelCheck: check, captureService: captureService, defaults: defaults,
                               confirmExit: { _ in true }, confirmDeleteEverything: { false })
        await studio.refreshModels()
        let checking = Task {
            await studio.checkModel()
        }
        for _ in 0..<500 where await check.calls.isEmpty {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(studio.checkingModel, "Control: no model check is running")
        assertClean(controls(studio, page: .models), expected: ["Check model"], "Models, checking a model")
        await check.release()
        await checking.value
    }

    func testTheModelsPageWithModelsAndAnotherPortHasNoFinding() async throws {
        let engine = FakeEngine()
        await engine.set(models: [FakeEngine.model("qwen3-coder:30b"), FakeEngine.model("llama3.2:3b")])
        let studio = workspace(engine: engine)
        await studio.refreshModels()
        XCTAssertEqual(studio.models.count, 2, "Control: no models")
        var settings = studio.config
        settings.localEndpoint = try XCTUnwrap(OllamaEndpoint(port: 11_435))
        studio.config = settings
        let found = controls(studio, page: .models)
        assertClean(found, expected: ["Check model", "Use the default port, 11434"], "Models, two models, port 11435")
    }

    func testThePrivacyAndAPIPagesOnTheCloudRouteHaveNoFinding() {
        for page in [Page.privacy, .api] {
            let studio = workspace()
            var settings = studio.config
            settings.mode = .hybrid
            settings.cloudEndpoint = "https://api.example.test/v1/chat/completions"
            settings.cloudConsent = true
            studio.config = settings
            let pressing = page == .api ? ["Update Keychain credential"] : []
            let found = controls(studio, page: page, pressing: pressing)
            var expected = ["Allow sending my question to api.example.test this session",
                            "Allow earlier turns in cloud requests"]
            if page == .api {
                expected.append("API key")
            }
            assertClean(found, expected: expected, page.rawValue + ", hybrid route with consent")
        }
    }

    /// Regression (accessibility review, low): the Endpoint and API key fields are named by the label
    /// beside them, which replaced the placeholder they show as their name, so Voice Control did not
    /// find a field by its placeholder's words. Each now also answers to its placeholder (WCAG 2.5.3).
    func testTheAPIFieldsAnswerToTheirPlaceholders() throws {
        let studio = workspace()
        studio.page = .api
        let window = AccessibilityTree.host(StudioWindow().environmentObject(studio), size: studioSize, in: self)
        XCTAssertTrue(AccessibilityTree.press("Update Keychain credential", in: window))
        for name in ["Endpoint", "API key"] {
            let field = try XCTUnwrap(AccessibilityTree.field(name, in: window), "No \(name) field")
            XCTAssertFalse(field.placeholder.isEmpty, "Control: the \(name) field shows a placeholder")
            XCTAssertTrue(field.inputLabels.contains(field.placeholder),
                          "\(name): input labels \(field.inputLabels) lack \(field.placeholder)")
            XCTAssertTrue(field.inputLabels.contains(name), "\(name): input labels \(field.inputLabels)")
        }
    }

    func testThePrivacyPageWithAMissingVaultKeyHasNoFinding() async throws {
        try await seedVaultAndLoseTheKey()
        let studio = workspace()
        await studio.reload()
        XCTAssertTrue(studio.vaultKeyMissing, "Control: the key is not missing")
        assertClean(controls(studio, page: .privacy), expected: ["Check again"], "Privacy, vault key missing")
    }

    // MARK: Other windows

    func testTheAnswerPanelHasNoFinding() async throws {
        let engine = FakeEngine()
        await engine.set(reply: "Use an index on the event time.")
        let studio = workspace(engine: engine)
        studio.authorized = true
        hear(studio, [(TranscriptLine.systemAudio, "How would you make the reads faster?", true)])
        studio.reviewSpokenQuestion()
        studio.answerSpokenQuestion()
        await finish(studio)
        let panel = AnswerPanelView(capture: studio.capture, onReview: {}, onOpenStudio: {})
            .environmentObject(studio)
        let window = AccessibilityTree.host(panel, size: NSSize(width: 360, height: 520), in: self)
        assertClean(AccessibilityTree.controls(in: window), expected: ["Copy answer", "Open studio"], "Answer panel")
    }

    func testTheSettingsWindowHasNoFinding() {
        let studio = workspace()
        let settings = ScrollView {
            SettingsPanel(page: .privacy)
                .environmentObject(studio)
                .padding(24)
        }
        let window = AccessibilityTree.host(settings, size: NSSize(width: 540, height: 2_400), in: self)
        assertClean(AccessibilityTree.controls(in: window), expected: ["Delete everything…"], "Settings window")
    }
}
