// Copyright (c) 2026 Vineet Bhatt
//
// The Mock page's STAR helper: assembling the outline into a reply, the check that names the empty
// elements, and the practice round's handling of the outline. Not mocked: these tests use the real
// `StarStory`, `SessionWork` and `MockInterview`, which need no engine, vault, key store or capture,
// so no test double is involved. Nothing here reaches a model; how the outline travels through the
// `Workspace` facade is tested, mocked, in StarHelperWorkspaceTests.
import NexusIntelligence
import XCTest
@testable import NexusDesktop

@MainActor
final class StarStoryTests: XCTestCase {
    private func story(_ situation: String, _ task: String, _ action: String, _ result: String) -> StarStory {
        StarStory(situation: situation, task: task, action: action, result: result)
    }

    // MARK: Assembly

    func testAssemblyJoinsTheElementsInStarOrderWhateverOrderTheyWereFilledIn() {
        var outline = StarStory()
        outline.result = "We shipped on time."
        outline.action = "I split the work and asked for help early."
        outline.situation = "Our release was at risk."
        outline.task = "I had to keep the date."
        XCTAssertEqual(
            outline.assembled,
            "Our release was at risk.\n\nI had to keep the date.\n\nI split the work and asked for help early."
                + "\n\nWe shipped on time."
        )
    }

    func testAssemblyLeavesOutEmptyElementsAndTrimsTheRest() {
        let outline = story("  Our release was at risk. \n", " \n\t ", "\tI asked for help.", "")
        XCTAssertEqual(outline.assembled, "Our release was at risk.\n\nI asked for help.")
        XCTAssertEqual(story("", "", "", "  We shipped.  ").assembled, "We shipped.")
        XCTAssertEqual(StarStory().assembled, "")
        XCTAssertEqual(story(" ", "\n", "\t", "\r\n").assembled, "")
    }

    func testAssemblyKeepsTheUsersWordsAndAddsNoElementNames() {
        let situation = "Two teams disagreed.\nNeither would move."
        let action = "I wrote both options down: cost, risk and time."
        let outline = story(situation, "", action, "Situation resolved.")
        XCTAssertEqual(outline.assembled, situation + "\n\n" + action + "\n\nSituation resolved.")
        for element in StarElement.allCases {
            XCTAssertFalse(outline.assembled.contains(element.rawValue + ":"),
                           "The assembled reply carries the label \(element.rawValue)")
        }
    }

    func testEachElementReadsAndWritesItsOwnField() {
        var outline = StarStory()
        for element in StarElement.allCases {
            outline[element] = element.rawValue.lowercased()
        }
        XCTAssertEqual(outline, story("situation", "task", "action", "result"))
        for element in StarElement.allCases {
            XCTAssertEqual(outline[element], element.rawValue.lowercased())
        }
        XCTAssertEqual(StarElement.allCases.map(\.rawValue), ["Situation", "Task", "Action", "Result"])
    }

    // MARK: The empty-element check

    func testTheCheckNamesTheEmptyElementsInStarOrder() {
        XCTAssertEqual(StarStory().emptyElements, StarElement.allCases)
        XCTAssertEqual(story("S", "", "A", " \n").emptyElements, [.task, .result])
        XCTAssertEqual(story("", "T", "", "R").emptyElements, [.situation, .action])
        XCTAssertEqual(story("S", "T", "A", "R").emptyElements, [])
        XCTAssertTrue(StarStory().isEmpty)
        XCTAssertFalse(story("", "", "", "R").isEmpty)
        XCTAssertFalse(story("S", "T", "A", "R").isEmpty)
    }

    func testWhitespaceAndInvisibleCharactersAloneLeaveAnElementEmpty() {
        let zeroWidthSpace = "\u{200B}"
        let byteOrderMark = "\u{FEFF}"
        let invisible = story(" \t", "\n\r\n", zeroWidthSpace + " " + byteOrderMark, "\u{00A0}\u{2003}")
        XCTAssertEqual(invisible.emptyElements, StarElement.allCases)
        XCTAssertTrue(invisible.isEmpty)
        XCTAssertEqual(invisible.assembled, "", "Invisible text was assembled into the reply")

        // One visible character is text, whatever surrounds it. Foundation counts the zero-width space
        // as whitespace, so it is trimmed with the spaces; the byte order mark is not, and stays.
        let visible = story(zeroWidthSpace + "x", " . ", byteOrderMark + "é", "1")
        XCTAssertEqual(visible.emptyElements, [])
        XCTAssertEqual(visible.assembled, "x\n\n.\n\n" + byteOrderMark + "é\n\n1")
    }

    func testTheCheckSummarySaysWhichElementsAreEmpty() {
        XCTAssertEqual(story("S", "T", "A", "R").checkSummary, "Every element has text.")
        XCTAssertEqual(story("S", "T", "A", "").checkSummary, "Result is empty.")
        XCTAssertEqual(story("", "T", "A", "R").checkSummary, "Situation is empty.")
        XCTAssertEqual(story("S", "", "A", "").checkSummary, "Task and Result are empty.")
        XCTAssertEqual(story("", "T", "", "R").checkSummary, "Situation and Action are empty.")
        XCTAssertEqual(story("S", "", "", "").checkSummary, "Task, Action and Result are empty.")
        XCTAssertEqual(StarStory().checkSummary, "Situation, Task, Action and Result are empty.")
    }

    // MARK: Session work

    func testAStarOutlineIsSessionWorkAndABlankOneIsNot() {
        XCTAssertTrue(SessionWork(starStory: "Our release was at risk.").exists)
        XCTAssertFalse(SessionWork(starStory: " \n\t ").exists)
        XCTAssertFalse(SessionWork().exists)
    }

    // MARK: The practice round

    func testTheHelperIsOfferedOnTheBehaviouralTracksOnly() {
        let round = MockInterview()
        for track in InterviewMode.allCases {
            round.topic = track
            XCTAssertEqual(round.offersStarHelper, track == .behavioral || track == .hr,
                           "The STAR helper is offered wrongly on \(track.rawValue)")
        }
    }

    func testUsingTheOutlinePutsItIntoTheReplyInStarOrder() {
        let round = MockInterview()
        round.topic = .behavioral
        round.star = story("Our release was at risk.", "", "I asked for help.", "We shipped.")
        round.useStarStory()
        XCTAssertEqual(round.reply, "Our release was at risk.\n\nI asked for help.\n\nWe shipped.")
        XCTAssertEqual(round.scoringRequest.answer, round.reply, "Scoring would not score the reply")
        XCTAssertTrue(round.reviewPrompt.hasSuffix("My response: " + round.reply))

        // Using it again after an edit to the outline replaces the reply with the new outline, once the
        // user has agreed: the reply then differs from the outline, so the view asks first.
        round.star.task = "I had to keep the date."
        round.useStarStory(replacingTypedText: true)
        XCTAssertEqual(
            round.reply,
            "Our release was at risk.\n\nI had to keep the date.\n\nI asked for help.\n\nWe shipped."
        )
    }

    func testAnEmptyOutlineLeavesTheReplyAlone() {
        let round = MockInterview()
        round.reply = "My own reply."
        round.star = story(" ", "\n", "", "\u{200B}")
        round.useStarStory()
        XCTAssertEqual(round.reply, "My own reply.")
    }

    func testTheOutlineIsNotInTheReplyUntilItIsUsed() {
        let round = MockInterview()
        round.topic = .behavioral
        round.star = story("Our release was at risk.", "", "", "")
        XCTAssertEqual(round.reply, "")
        XCTAssertEqual(round.scoringRequest.answer, "")
        XCTAssertFalse(round.reviewPrompt.contains("Our release was at risk."))
    }

    func testReplacingAskedOnlyForTypedTextThatIsNotTheOutline() {
        let round = MockInterview()
        round.star = story("Our release was at risk.", "", "", "")
        XCTAssertFalse(round.starWouldReplaceReply, "An empty reply needs no question")
        round.reply = " \n "
        XCTAssertFalse(round.starWouldReplaceReply, "A blank reply needs no question")
        round.reply = "Something I typed."
        XCTAssertTrue(round.starWouldReplaceReply, "Typed text would be replaced without asking")
        round.useStarStory(replacingTypedText: true)
        XCTAssertFalse(round.starWouldReplaceReply, "A reply that is the outline needs no question")
        round.reply += " And a sentence I added."
        XCTAssertTrue(round.starWouldReplaceReply, "An edited reply would be replaced without asking")
    }

    // Regression (STAR review, finding 2): `useStarStory` overwrote typed text whenever it was called,
    // relying on the view to ask first.
    func testTypedTextIsReplacedOnlyWhenTheUserAgreed() {
        let round = MockInterview()
        round.topic = .behavioral
        round.star = story("Our release was at risk.", "", "I asked for help.", "")
        round.reply = "Something I typed."
        round.useStarStory()
        XCTAssertEqual(round.reply, "Something I typed.", "Typed text was replaced without the user agreeing")
        round.useStarStory(replacingTypedText: true)
        XCTAssertEqual(round.reply, "Our release was at risk.\n\nI asked for help.")

        // A reply that is an earlier outline differs from the outline now, so it too waits for agreement.
        round.star.result = "We shipped."
        round.useStarStory()
        XCTAssertEqual(round.reply, "Our release was at risk.\n\nI asked for help.")
        round.useStarStory(replacingTypedText: true)
        XCTAssertEqual(round.reply, "Our release was at risk.\n\nI asked for help.\n\nWe shipped.")
    }

    func testMovingToAnotherQuestionAndEndingTheRoundClearTheOutline() {
        let round = MockInterview()
        round.topic = .behavioral
        let outline = story("S", "T", "A", "R")
        round.star = outline
        round.index = 0
        XCTAssertEqual(round.star, outline, "Setting the same question cleared the outline")
        round.index += 1
        XCTAssertEqual(round.star, StarStory(), "The outline outlived its question")

        round.star = outline
        round.reset()
        XCTAssertEqual(round.star, StarStory(), "Ending the round kept the outline")
    }

    // Regression (STAR review, finding 1): changing the track kept the outline, so it could be used as
    // the reply to another track's question, or stay as unseen session work on a track without the helper.
    func testChangingTheTrackClearsTheOutline() {
        let round = MockInterview()
        round.topic = .behavioral
        let outline = story("S", "T", "A", "R")
        round.star = outline
        round.topic = .behavioral
        XCTAssertEqual(round.star, outline, "Setting the same track cleared the outline")
        round.topic = .hr
        XCTAssertEqual(round.star, StarStory(), "The outline outlived its track")

        // Behavioural, then a track without the helper, then back: the outline does not come back.
        round.topic = .behavioral
        round.star = outline
        round.topic = .technical
        XCTAssertFalse(round.offersStarHelper)
        XCTAssertEqual(round.star, StarStory(), "An outline the user cannot see was kept")
        round.topic = .behavioral
        XCTAssertEqual(round.star, StarStory(), "Returning to the track brought an old outline back")
    }
}
