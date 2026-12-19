// Copyright (c) 2026 Vineet Bhatt
//
// Asking before closing or quitting discards session work (DESK-24): what counts as work,
// the single asking function, and the question's text and keys.
// Mocked: `WorkspaceTestCase` supplies a temporary vault, fake engine, fake runner and fake
// key store (see TestDoubles.swift). The question is answered by `ExitAnswers`; no alert is
// ever shown.
import AppKit
import NexusIntelligence
import NexusVerification
import XCTest
@testable import NexusCapture
@testable import NexusDesktop

@MainActor
final class SessionExitTests: WorkspaceTestCase {
    // MARK: What counts as work

    func testANewSessionHasNoWork() {
        XCTAssertFalse(makeWorkspace().hasSessionWork)
        XCTAssertFalse(SessionWork().exists)
    }

    func testEachKindOfWorkCountsOnItsOwn() {
        let cases: [(String, SessionWork)] = [
            ("question", SessionWork(question: "What is a heap?")),
            ("answer", SessionWork(answer: "A tree.")),
            ("answering", SessionWork(answering: true)),
            ("turns", SessionWork(turns: 1)),
            ("problem", SessionWork(problem: "Two sum")),
            ("code", SessionWork(code: "print(1)")),
            ("case input", SessionWork(cases: [CaseRow(input: "1 2", expected: "")])),
            ("case expected", SessionWork(cases: [CaseRow(input: "", expected: "3")])),
            ("checking", SessionWork(checking: true)),
            ("report", SessionWork(hasReport: true)),
            ("reply", SessionWork(reply: "I would use a queue.")),
            ("reviews", SessionWork(reviews: 1)),
            ("transcript", SessionWork(transcript: "System audio: What is a heap?")),
        ]
        for (name, work) in cases {
            XCTAssertTrue(work.exists, "\(name) alone was not counted as work")
        }
    }

    func testBlankTextAndSettingsAreNotWork() {
        let blank = " \n\t "
        let whitespace = SessionWork(question: blank, answer: blank, problem: blank, code: blank,
                                     cases: [CaseRow(), CaseRow(input: blank, expected: blank), CaseRow()],
                                     reply: blank, transcript: blank)
        XCTAssertFalse(whitespace.exists)

        let workspace = makeWorkspace()
        // Choosing a region turns the image switch off, so choose it first.
        workspace.captureRegion = .right
        workspace.authorized = true
        workspace.useOCR = true
        workspace.useImage = true
        workspace.useProfile = true
        workspace.includeSystemAudio = true
        workspace.speechLocale = .hindi
        workspace.page = .coding
        workspace.mode = .systemDesign
        workspace.mockTopic = .behavioral
        workspace.mockIndex = 2
        workspace.language = .rust
        workspace.message = "A status line"
        workspace.caseRows = [CaseRow(), CaseRow()]
        workspace.config.mode = .cloud
        workspace.config.cloudConsent = true
        workspace.config.cloudContext = [.history, .screen]
        XCTAssertTrue(workspace.useImage)
        XCTAssertFalse(workspace.hasSessionWork, "Settings, switches or consent were counted as work")
    }

    // MARK: Mapping the session's state

    func testTheSessionsStateIsReadIntoWork() async throws {
        let workspace = makeWorkspace()
        workspace.question = "Live question"
        workspace.problem = "Two sum"
        workspace.draftCode = "print(1)"
        workspace.caseRows = [CaseRow(input: "1", expected: "2")]
        workspace.candidate = "My reply"
        var work = workspace.sessionWork
        XCTAssertEqual(work.question, "Live question")
        XCTAssertEqual(work.problem, "Two sum")
        XCTAssertEqual(work.code, "print(1)")
        XCTAssertEqual(work.cases.map(\.input), ["1"])
        XCTAssertEqual(work.cases.map(\.expected), ["2"])
        XCTAssertEqual(work.reply, "My reply")

        // An answer on the Mock page records a turn, its text and a review.
        workspace.ask("My reply", as: .technical, page: .mock)
        await finish(workspace)
        work = workspace.sessionWork
        XCTAssertEqual(work.turns, 1)
        XCTAssertEqual(work.answer, "fake answer")
        XCTAssertEqual(work.reviews, 1)

        // A check in progress, then its report.
        await runner.hold(0)
        workspace.verify()
        XCTAssertTrue(workspace.sessionWork.checking)
        let check = workspace.coding.checkInProgress
        await runner.release(0)
        await check?.value
        XCTAssertFalse(workspace.sessionWork.checking)
        XCTAssertTrue(workspace.sessionWork.hasReport)
    }

    func testAnAnswerInProgressAndAPartialAnswerAreWork() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a heap?", as: .technical, page: .coding)
        try await waitUntil { await engine.isHolding(0) }
        XCTAssertTrue(workspace.sessionWork.answering)
        XCTAssertTrue(workspace.hasSessionWork)

        workspace.cancelAnswer()
        XCTAssertFalse(workspace.sessionWork.answering)
        XCTAssertEqual(workspace.sessionWork.answer, "partial")
        XCTAssertTrue(workspace.hasSessionWork, "Cancelling dropped the partial answer from the work")
    }

    func testEndingTheSessionLeavesNoWork() async {
        let workspace = makeWorkspace()
        workspace.ask("What is a queue?", as: .technical, page: .coding)
        await finish(workspace)
        workspace.ask("My reply", as: .technical, page: .mock)
        await finish(workspace)
        workspace.question = "Live question"
        workspace.problem = "Two sum"
        workspace.draftCode = "print(1)"
        workspace.caseRows = [CaseRow(input: "1", expected: "1")]
        workspace.candidate = "My reply"
        workspace.verify()
        await workspace.coding.checkInProgress?.value
        XCTAssertTrue(workspace.hasSessionWork)

        workspace.end()
        XCTAssertFalse(workspace.hasSessionWork)
    }

    /// A held answer and a held check that finish after the session ended bring nothing back.
    func testLateResultsDoNotBringWorkBack() async throws {
        let engine = makeHeldEngine()
        let workspace = makeWorkspace(engine: engine)
        workspace.ask("What is a heap?", as: .technical, page: .coding)
        try await waitUntil { await engine.isHolding(0) }
        await runner.hold(0)
        workspace.verify()
        // Keep the tasks: end() forgets them.
        let run = workspace.answers.runInProgress
        let check = workspace.coding.checkInProgress
        XCTAssertNotNil(run)
        XCTAssertNotNil(check)

        workspace.end()
        await engine.release(0)
        await runner.release(0)
        await run?.value
        await check?.value
        XCTAssertFalse(workspace.hasSessionWork, "A late result brought work back after the session ended")
    }

    // MARK: Asking

    func testTranscriptAloneAsksBeforeQuittingAndCancelKeepsIt() {
        let answers = ExitAnswers(false)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        let update = TranscriptUpdate(segment: UUID(), text: "I used a queue.", language: "en-US", final: true)
        workspace.capture.receive(update, source: TranscriptLine.microphone)

        XCTAssertFalse(workspace.mayEndSession(.quit))
        XCTAssertEqual(answers.asked, [.quit])
        XCTAssertTrue(workspace.capture.transcript.contains(update.text))

        workspace.end()
        XCTAssertTrue(workspace.capture.transcript.isEmpty)
        XCTAssertTrue(workspace.mayEndSession(.quit))
        XCTAssertEqual(answers.asked, [.quit], "An empty session should quit without asking again")
    }

    func testWithoutWorkNothingIsAsked() {
        let answers = ExitAnswers(false)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        XCTAssertTrue(workspace.mayEndSession(.closeWindow))
        XCTAssertTrue(workspace.mayEndSession(.quit))
        XCTAssertEqual(answers.asked, [])
    }

    func testWithWorkTheAnswerDecidesAndNothingIsDiscarded() {
        let answers = ExitAnswers(false)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        workspace.question = "Live question"

        XCTAssertFalse(workspace.mayEndSession(.closeWindow))
        XCTAssertEqual(answers.asked, [.closeWindow])
        XCTAssertEqual(workspace.question, "Live question")

        answers.answer = true
        XCTAssertTrue(workspace.mayEndSession(.quit))
        XCTAssertEqual(answers.asked, [.closeWindow, .quit])
        // Only a real close or quit ends the session; agreeing to it does not.
        XCTAssertEqual(workspace.question, "Live question")
        XCTAssertNotEqual(workspace.message, "Session ended.")
    }

    func testASecondExitWhileAskingIsRefusedWithoutAskingAgain() {
        let answers = ExitAnswers(true)
        let workspace = makeWorkspace(confirmExit: answers.ask)
        workspace.question = "Live question"
        var inner: Bool?
        answers.onAsk = { [unowned answers] in
            // Only from the first question, so a broken guard fails here instead of recursing.
            if answers.asked.count == 1 {
                inner = workspace.mayEndSession(.quit)
            }
        }

        XCTAssertTrue(workspace.mayEndSession(.closeWindow))
        XCTAssertEqual(inner, false)
        XCTAssertEqual(answers.asked, [.closeWindow])

        // The flag was reset, so a later exit asks again.
        answers.onAsk = nil
        XCTAssertTrue(workspace.mayEndSession(.quit))
        XCTAssertEqual(answers.asked, [.closeWindow, .quit])
    }

    // MARK: The question

    func testTheQuestionNamesWhatIsClearedAndCancelsByDefault() throws {
        _ = NSApplication.shared
        for exit in [SessionExit.closeWindow, .quit] {
            let alert = SessionExitAlert.make(for: exit)
            XCTAssertEqual(alert.alertStyle, .warning)
            XCTAssertEqual(alert.messageText, SessionExitAlert.title(for: exit))
            XCTAssertEqual(alert.informativeText, SessionExitAlert.message(for: exit))
            XCTAssertEqual(alert.buttons.map(\.title), [SessionExitAlert.confirmTitle(for: exit), "Cancel"])
            let confirm = try XCTUnwrap(alert.buttons.first)
            // Provisional styling (M3): the destructive style drew red text on a red button.
            XCTAssertFalse(confirm.hasDestructiveAction, "The low-contrast destructive style is back")
            XCTAssertEqual(confirm.keyEquivalent, "", "Return would discard the session")
            XCTAssertEqual(alert.buttons.last?.keyEquivalent, "\u{1b}", "Escape does not cancel")
            // NSAlert sets its buttons' look and keys again when it lays them out.
            alert.layout()
            XCTAssertEqual(confirm.keyEquivalent, "", "After layout, Return would discard the session")
            XCTAssertEqual(alert.buttons.last?.keyEquivalent, "\u{1b}", "After layout, Escape does not cancel")
        }
        XCTAssertEqual(SessionExitAlert.title(for: .closeWindow), "Close the studio and end this session?")
        XCTAssertEqual(SessionExitAlert.title(for: .quit), "Quit NEXUS AI and end this session?")
        XCTAssertEqual(SessionExitAlert.confirmTitle(for: .closeWindow), "End session and close")
        XCTAssertEqual(SessionExitAlert.confirmTitle(for: .quit), "End session and quit")
        let effects = ["questions and answers", "transcript", "code and test", "practice replies and reviews",
                       "Cloud consent is withdrawn", "returns to local"]
        for effect in effects {
            XCTAssertTrue(SessionExitAlert.cleared.contains(effect), "The question does not mention: \(effect)")
        }

        XCTAssertTrue(SessionExitAlert.confirmed(.alertFirstButtonReturn))
        XCTAssertFalse(SessionExitAlert.confirmed(.alertSecondButtonReturn))
        XCTAssertFalse(SessionExitAlert.confirmed(.abort))
        XCTAssertFalse(SessionExitAlert.confirmed(.cancel))
    }

    /// The regression test for the owner's finding of 2026-12-06: "End session and close" was red
    /// text on a red button. The confirm button's words must reach 4.5:1 against the button, in
    /// Light and Dark.
    ///
    /// A rendering check, not what the owner sees: the alert is laid out and drawn offscreen,
    /// never shown, and composited on the window background colour, so the real dialog's material
    /// is not drawn. With the destructive style, this measured about 2.4:1 in Light and 3.0:1 in
    /// Dark on macOS 27; a standard push button measured about 13:1 and 10:1.
    func testTheConfirmButtonsWordsHaveStandardContrast() throws {
        _ = NSApplication.shared
        for exit in [SessionExit.closeWindow, .quit] {
            let alert = SessionExitAlert.make(for: exit)
            alert.layout()
            let confirm = try XCTUnwrap(alert.buttons.first)
            for name in [NSAppearance.Name.aqua, .darkAqua] {
                let ratio = try Self.textContrast(of: confirm, in: alert, appearance: name)
                XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(exit), \(name.rawValue): the confirm button's words "
                                            + "are hard to read (\(ratio):1)")
            }
        }
    }

    /// The contrast between `button`'s words and its face, from an offscreen render of `alert` in
    /// `appearance`. The face is the button's most common colour away from its rounded ends; the
    /// words are the colour, of at least 6 pixels, that differs most from it.
    private static func textContrast(of button: NSButton, in alert: NSAlert,
                                     appearance name: NSAppearance.Name) throws -> Double {
        let appearance = try XCTUnwrap(NSAppearance(named: name))
        alert.window.appearance = appearance
        let content = try XCTUnwrap(alert.window.contentView)
        content.layoutSubtreeIfNeeded()
        var background = NSColor.white
        appearance.performAsCurrentDrawingAppearance {
            background = NSColor.windowBackgroundColor.usingColorSpace(.sRGB) ?? .white
        }
        let rep = try XCTUnwrap(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: rep)
        let scale = CGFloat(rep.pixelsWide) / content.bounds.width
        let frame = button.convert(button.bounds, to: content)
        let top = content.isFlipped ? frame.minY : content.bounds.height - frame.maxY
        var counts: [[Int]: Int] = [:]
        for x in Int((frame.minX + 20) * scale)..<Int((frame.maxX - 20) * scale) {
            for y in Int((top + 3) * scale)..<Int((top + frame.height - 3) * scale) {
                guard let pixel = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else {
                    continue
                }
                // Composite on the background, then round to 8 bits a channel.
                let alpha = pixel.alphaComponent
                let channels = [(pixel.redComponent, background.redComponent),
                                (pixel.greenComponent, background.greenComponent),
                                (pixel.blueComponent, background.blueComponent)]
                let key = channels.map { Int((($0.0 * alpha + $0.1 * (1 - alpha)) * 255).rounded()) }
                counts[key, default: 0] += 1
            }
        }
        let face = try XCTUnwrap(counts.max { $0.value < $1.value }?.key, "Nothing was drawn")
        let words = counts.filter { $0.value >= 6 }.keys.map { contrast($0, face) }
        return words.max() ?? 1
    }

    /// The WCAG 2.1 contrast ratio of two 8-bit sRGB colours.
    private static func contrast(_ first: [Int], _ second: [Int]) -> Double {
        func luminance(_ rgb: [Int]) -> Double {
            let linear = rgb.map { channel -> Double in
                let value = Double(channel) / 255
                return value <= 0.040_45 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let lighter = max(luminance(first), luminance(second))
        let darker = min(luminance(first), luminance(second))
        return (lighter + 0.05) / (darker + 0.05)
    }
}
