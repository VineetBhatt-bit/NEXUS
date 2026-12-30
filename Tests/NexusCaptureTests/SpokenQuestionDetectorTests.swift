// Copyright (c) 2026 Vineet Bhatt
//
// Spoken-question heuristic tests (CAP-8). Real unit tests of pure logic: the detector reads text
// only, so no microphone, speech recognizer, model or fake of any kind is involved. Each case lists
// the cue it must be found by, so a rule that stops firing fails here even when another rule would
// still catch the line.
import XCTest
@testable import NexusCapture

final class SpokenQuestionDetectorTests: XCTestCase {
    private func assertCue(_ expected: SpokenQuestionCue, _ lines: [String], file: StaticString = #filePath,
                           line: UInt = #line) {
        for text in lines {
            XCTAssertEqual(SpokenQuestionDetector.cue(in: text), expected, text, file: file, line: line)
            XCTAssertTrue(SpokenQuestion.resembles(text), text, file: file, line: line)
        }
    }

    private func assertStatements(_ lines: [String], file: StaticString = #filePath, line: UInt = #line) {
        for text in lines {
            XCTAssertNil(SpokenQuestionDetector.cue(in: text), text, file: file, line: line)
            XCTAssertFalse(SpokenQuestion.resembles(text), text, file: file, line: line)
        }
    }

    func testAQuestionMarkThatEndsAWordCounts() {
        assertCue(.questionMark, [
            "Is it sorted?", "क्या यह सही है?", "Which one\u{FF1F}", "So you'd shard it by user ID?"
        ])
        assertStatements(["The endpoint is search?q=heap", "Version 2?0 is a typo"])
    }

    func testHindiRequestsCountAnywhereInTheLine() {
        // Requests to tell, explain or write, at the end as Hindi puts them, in Devanagari and romanised.
        assertCue(.hindiRequest, [
            "अपने बारे में बताइए", "इस कोड को समझाओ", "एक फंक्शन लिखिए जो सूची को उलट दे", "पहले अपना प्रोजेक्ट बताओ",
            "apne project ke baare mein batao", "yeh algorithm samjhao", "Binary search samjhaiye",
            "आप अपना परिचय दीजिए", "ek example dijiye"
        ])
        // The future tense of "tell" is a statement, and so are words that only end like a request and
        // "pay attention".
        assertStatements(["मैं इसे कल बताऊँगा", "हमें इसके लिए कैश चाहिए", "maine bataya tha", "ध्यान दीजिए"])
    }

    func testHindiQuestionWordsCountInsideTheSentence() {
        // The old heuristic needed the word first; Hindi usually puts it before the verb (CAP-8).
        assertCue(.hindiQuestionWord, [
            "यह धीमा क्यों है", "आप इसे कैसे स्केल करेंगे", "आपका अनुभव कितने साल का है",
            "इस प्रोजेक्ट में आपने कौन सा डेटाबेस इस्तेमाल किया", "डेडलाइन कब है", "डेटा कहाँ स्टोर होता है",
            "डेटा कहां स्टोर होता है", "क्या आपको पता नहीं कि यह कैसे काम करता है",
            "aap redis ka use kaise karoge", "yeh approach kyun better hai", "aapne kaunsa database use kiya",
            "time complexity kya hai", "Kya aapne Kubernetes use kiya hai", "Achha, toh Kafka kahan fit hota hai",
            "Redis ki performance kaise improve karoge"
        ])
    }

    func testAReportedOrBecauseClauseIsAStatement() {
        assertStatements([
            "मैंने Redis इस्तेमाल किया", "यह सही है", "मुझे नहीं पता कि यह कैसे काम करता है",
            "पता नहीं यह कैसे काम करता है", "मैंने बताया कि यह कैसे काम करता है",
            "मैंने हैश मैप चुना क्यों कि यह तेज़ है", "मैंने हैश मैप चुना क्योंकि यह तेज़ है",
            "maine redis use kiya tha", "mujhe nahi pata ki yeh kaise kaam karta hai",
            "maine bataya ki yeh kaise kaam karta hai", "maine kaha tha ki yeh fast hai",
            "yeh fast hai kyunki cache hai", "yeh fast hai kyun ki cache hai", "theek hai"
        ])
    }

    func testQuestionTagsAfterAStatement() {
        assertCue(.questionTag, [
            "It's O(n log n), right", "You've used Kafka, haven't you", "The array is sorted isn't it",
            "It is stable, is it", "आपने Redis इस्तेमाल किया है ना", "you used redis na",
            "Binary search hi use karoge, hai na"
        ])
        assertStatements(["That's right", "You are right", "That's correct", "It works, yes", "Fine, no problem"])
    }

    func testEnglishInterviewPrompts() {
        assertCue(.interviewPrompt, [
            "Walk me through your last project", "Tell me about a time you disagreed with your manager",
            "Describe the architecture", "Explain how a hash map handles collisions", "Design a URL shortener",
            "Implement LRU cache", "Okay so now, design a rate limiter",
            "Given an array of integers, find the pair that sums to the target",
            "Please write a function that reverses a linked list", "I'd like you to implement a trie",
            "I\u{2019}d like you to compare SQL and NoSQL", "Achha, explain the design",
            "Give me an example of polymorphism", "Talk me through the trade-offs", "Any questions for us"
        ])
    }

    func testEnglishQuestionWords() {
        assertCue(.questionWord, [
            "How would you test this", "So how does the cache stay consistent", "What's the time complexity",
            "Where is the bottleneck", "When would you use a heap", "When to use NoSQL",
            "Which database did you choose", "Which is faster, a heap or a BST",
            "Suppose the cache is full, what happens then",
            "Given a sorted array, how many comparisons does binary search need", "  How does it scale",
            "Why", "WHAT is a heap"
        ])
    }

    func testAnAuxiliaryBeforeItsSubject() {
        assertCue(.auxiliaryFirst, [
            "Can you hear me", "Have you used Kubernetes", "Does the array contain duplicates",
            "Don\u{2019}t you think a queue fits better", "I used a heap, does that work", "Is there a faster way",
            "Could You explain the trade-offs"
        ])
    }

    func testEnglishStatementsStayStatements() {
        assertStatements([
            "I would design a cache with LRU eviction", "However it works, it is fast", "Show me the code",
            "When I joined, we used Kafka", "What I did was use a heap", "How we solved it was by sharding",
            "Design is important", "Do it now", "Have a look at the logs", "Don't do that",
            "Can be done in linear time", "First, implement the trie, then the cache",
            "I implemented it with a hash map", "Let me explain my approach", "Thanks, that makes sense", "Okay.",
            "What a great answer", "Write-ahead logging keeps it durable", "I wonder how it scales",
            "Which I did last year", "Which means we need O(n) space", "Which is why I chose a heap",
            "A statement.", "whatever you prefer", "Thanks for joining.",
            "We have forty minutes.", "Let me think."
        ])
    }

    // MARK: - Review fixes (2026-12-30)

    func testATagAfterOnlyAnAcknowledgementIsAStatement() {
        // The candidate agreeing is not a question: a tag needs a statement before it.
        assertStatements([
            "Okay, right", "Yes, correct", "Alright, right.", "Alright, huh", "Yeah, exactly, right", "No, correct"
        ])
        assertCue(.questionTag, ["Yes, it is sorted, right", "Okay. The heap is full, right"])
    }

    func testAFillerThatOpensAStatementDoesNotMakeADeterminerASubject() {
        // "Now is the time…" puts the verb first without asking anything.
        assertStatements(["Now is the time to scale", "Next are the integration tests", "Then is the hard part"])
        // A pronoun subject, a skippable filler or a filler in its own clause still asks.
        assertCue(.auxiliaryFirst, [
            "Now is it sorted", "So is the array sorted", "Okay is the cache warm", "Well, is the array sorted",
            "Now, is the array sorted"
        ])
    }

    func testAReportedClauseEndsWithItsSentence() {
        // The "that" or "I don't know" of one sentence does not report the question of the next.
        assertCue(.hindiQuestionWord, [
            "मैंने बताया कि यह तेज़ है। आप इसे कैसे स्केल करेंगे", "mujhe pata nahi. aap kaise karoge",
            "maine bataya ki yeh fast hai. aap kaise scale karoge", "मुझे नहीं पता\nआप इसे कैसे करेंगे"
        ])
        // Within one sentence, commas included, it still does.
        assertStatements(["mujhe nahi pata, yeh kaise kaam karta hai", "मैंने बताया कि, यह कैसे काम करता है"])
    }

    func testAFirstPersonReportingVerbReportsTheQuestionWordAfterIt() {
        // "I'll see how it works", "I'll tell you how", "understood how": statements without "ki".
        assertStatements([
            "main dekhta hoon kaise kaam karta hai", "मैं बताता हूँ कैसे", "मैं बताता हूं कैसे", "samajh gaya kaise",
            "main bataunga kaise", "मैं देखूँगा यह कैसे होता है", "samajh gayi yeh kyun slow hai"
        ])
        // The same verbs in the second person do not report anything.
        assertCue(.hindiQuestionWord, ["aap kaise dekhte ho", "aap batayenge kaise"])
    }

    func testAPromptVerbAfterAConnectiveContinuesTheSpeakersSentence() {
        assertStatements([
            "We'll code it up, then explain the result", "I tracked it, and explain the cause in the doc",
            "I'll write the code first, then describe my approach", "I fixed it, but tell me if it breaks again"
        ])
        // A prompt in a later clause without a connective, or in the first clause, still counts.
        assertCue(.interviewPrompt, [
            "I see, now explain the trade-offs", "That works, tell me about caching", "And explain the design"
        ])
    }

    func testWhichWithAVerdictContinuesAnEarlierSentence() {
        assertStatements([
            "Which is fine", "Which is great", "Which works", "Which was fine for us", "Which is okay",
            "Which is fine by me"
        ])
        assertCue(.questionWord, [
            "Which is better", "Which is faster, a heap or a BST", "Which one works", "Which is good for caching"
        ])
    }

    func testHostileLinesTakeTimeInProportionToTheirLength() {
        // Transcript text is untrusted. Each line must take at most 40 times as long as an ordinary line of
        // the same length, plus a margin for timer noise. Before the single forward pass, every question
        // word after a reported clause scanned the line back to its start.
        let count = 20_000
        let ordinary = fastest(of: String(repeating: "we used a cache ", count: count / 4))
        let hostile = [
            String(repeating: "x ", count: count / 2) + "कि " + String(repeating: "kaise ", count: count / 2),
            String(repeating: "word ", count: count / 2) + "maine bataya ki " + String(repeating: "kya ", count: 1)
                + String(repeating: "kaise ", count: count / 2),
            String(repeating: "kyun ki ", count: count / 2),
            String(repeating: "so ", count: count) + "is it",
            String(repeating: "a, ", count: count)
        ]
        let bound = 40 * ordinary + 0.25
        for text in hostile {
            let seconds = fastest(of: text, stoppingUnder: bound)
            XCTAssertLessThan(seconds, bound, "\(text.prefix(40))…: \(seconds) s against \(ordinary) s")
        }
    }

    /// The fastest of up to three runs of the detector on `text`, in seconds; it stops at the first under
    /// `bound`.
    private func fastest(of text: String, stoppingUnder bound: Double = 0) -> Double {
        let clock = ContinuousClock()
        var best = Double.infinity
        for _ in 0..<3 {
            let elapsed = clock.measure {
                _ = SpokenQuestionDetector.cue(in: text)
            }
            best = min(best, Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18)
            if best < bound {
                break
            }
        }
        return best
    }

    func testFillersAndClausesAreFoundAsSpoken() {
        // Fillers are skipped only at a clause start, and a hyphen inside a word does not end a clause.
        let words = SpokenQuestionDetector.clauses(of: "okay so, how - well, it’s write-ahead. done")
        XCTAssertEqual(words, [["okay", "so"], ["how"], ["well"], ["it’s", "write-ahead"], ["done"]])
        let spoken = ["okay", "so", "now", "explain", "so"]
        XCTAssertEqual(SpokenQuestionDetector.droppingFillers(spoken), ["explain", "so"])
        XCTAssertEqual(SpokenQuestionDetector.droppingFillers(["all", "right", "theek", "hai", "batao"]), ["batao"])
        XCTAssertEqual(SpokenQuestionDetector.normalize("Don\u{2019}t `Do` IT"), "don't 'do' it")
    }
}
