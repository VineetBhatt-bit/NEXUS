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
