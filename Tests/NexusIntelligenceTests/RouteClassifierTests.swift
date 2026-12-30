// Copyright (c) 2026 Vineet Bhatt
//
// The fast / deep / coding route classifier (`RouteClassifier`, which `Difficulty.classify` calls).
// Not mocked: pure logic on fixed strings, with no network, model or fake. The questions are written
// for these tests and are not a labelled set, so the tests check the documented rule, not how well
// its routes suit real interview questions.
import Foundation
import XCTest
@testable import NexusIntelligence

final class RouteClassifierTests: XCTestCase {
    private func route(_ text: String, _ mode: InterviewMode = .technical) -> Difficulty {
        Difficulty.classify(InterviewRequest(question: text, mode: mode))
    }

    private func assertRoutes(_ cases: [(String, Difficulty)], mode: InterviewMode = .technical,
                              file: StaticString = #filePath, line: UInt = #line) {
        for (text, expected) in cases {
            XCTAssertEqual(route(text, mode), expected, text, file: file, line: line)
        }
    }

    // MARK: Routes the earlier tests expect

    /// Every question the earlier routing tests name keeps its route.
    func testTheRoutesOfTheEarlierTestsAreKept() {
        assertRoutes([
            ("What is FIFO?", .quick),
            ("What is a heap?", .quick),
            ("What is a queue?", .quick),
            ("A queue is first in, first out.", .quick),
            ("Write code", .coding),
            ("Write code to reverse a list", .coding),
            ("Implement an LRU cache.", .coding),
            ("Design a cache", .deep),
            ("Design a URL shortener.", .deep),
            ("Tell me about a production issue you had to debug", .quick),
            (String(repeating: "a", count: 400), .quick),
            (String(repeating: "a", count: 401), .deep),
            (String(repeating: "why ", count: 77) + "is that?", .quick),
        ])
        XCTAssertEqual(route("Two sum", .algorithms), .coding)
        XCTAssertEqual(route("Q", .systemDesign), .deep)
    }

    // MARK: Code

    func testAFencedBlockIsCodeWhateverElseTheRequestSays() {
        let fenced = [
            "Why does this fail?\n```swift\nlet total = 1\n```",
            "Explain this:\n~~~\nsomething\n~~~",
            "Here:\n   ```\nplain words\n   ```",
        ]
        for text in fenced {
            XCTAssertEqual(CodeEvidence.strength(of: text), .code, text)
            XCTAssertEqual(route(text), .coding, text)
        }
        XCTAssertEqual(route("Tell me about a time you wrote this:\n```\nx\n```"), .coding, "Code before a story")
        XCTAssertEqual(route("Design a cache like this:\n```\nx\n```", .systemDesign), .coding)
        XCTAssertEqual(CodeEvidence.strength(of: "A line with ``` inside it"), .none, "A fence starts a line")
    }

    func testDefinitionsStatementsAndBlocksAreCode() {
        let code = [
            "def two_sum(nums, target):\n    return []",
            "func reverse(_ text: String) -> String { String(text.reversed()) }",
            "public int add(int a, int b) {\n  return a + b;\n}",
            "class Node:\n    pass",
            "SELECT name, age FROM users WHERE age > 30",
            "const add = (a, b) => a + b;",
            "for i in range(n):\n    total += i\n    print(total)",
            "#include <stdio.h>\nint main() {\n  printf(\"hi\");\n}",
        ]
        for text in code {
            XCTAssertEqual(CodeEvidence.strength(of: text), .code, text)
            XCTAssertEqual(route(text), .coding, text)
        }
    }

    func testProseIsNotCode() {
        let prose = [
            "What's the difference between == and === in JavaScript?",
            "Explain the CAP theorem; when would you choose consistency over availability?",
            "I have 5 years of experience (mostly backend) and want to move into ML.",
            "E = mc^2. What does it mean?",
            "Compare REST vs. gRPC (latency, tooling, streaming).",
            "My score was >= 90% and <= 100%, i.e. good.",
            "Tell me about yourself.",
        ]
        for text in prose {
            XCTAssertEqual(CodeEvidence.strength(of: text), .none, text)
        }
    }

    func testTwoSmallMarksAreOnlyAHint() {
        XCTAssertEqual(CodeEvidence.points(in: "QPS = 10000\nclient -> cache -> database"), 2)
        XCTAssertEqual(CodeEvidence.strength(of: "QPS = 10000\nclient -> cache -> database"), .hint)
        XCTAssertEqual(CodeEvidence.strength(of: "x = 5\nif x >= 3 print it"), .hint)
        XCTAssertEqual(CodeEvidence.strength(of: "x = 5\nif x >= 3 print it;"), .code, "A third mark")
        // Each family counts once, however often it occurs.
        XCTAssertEqual(CodeEvidence.points(in: "a == b, c != d, e && f, g || h"), 1)
        // Two indented lines in a row are a block; one is not.
        XCTAssertTrue(CodeEvidence.hasIndentedBlock("Steps:\n    first\n\tsecond"))
        XCTAssertFalse(CodeEvidence.hasIndentedBlock("Steps:\n    first\nsecond\n    third"))
        XCTAssertFalse(CodeEvidence.hasIndentedBlock("Steps:\n    first\n    \nsecond"), "A blank line ends it")
    }

    func testAHintTakesTheCodingRouteUnlessATaskOrADeepModeOutweighsIt() {
        let notes = "\nQPS = 10000\nclient -> gateway -> service"
        XCTAssertEqual(route("What happens here?\nx = 5\nif x >= 3 print it"), .coding)
        XCTAssertEqual(route("Design a rate limiter for an API." + notes), .deep)
        XCTAssertEqual(route("How would you scale this?" + notes), .deep)
        XCTAssertEqual(route("Requirements:" + notes), .coding, "Hint 2 against QPS 1")
        XCTAssertEqual(route("Requirements:" + notes, .systemDesign), .deep, "Hint 2 against QPS 1 and mode 2")
    }

    // MARK: Algorithmic signals

    func testProblemStatementsAndAlgorithmsTakeTheCodingRoute() {
        assertRoutes([
            ("Given an array of integers nums and an integer target, return the indices of the two numbers "
                + "that add up to target.", .coding),
            ("Input: nums = [2,7,11,15], target = 9\nOutput: [0,1]", .coding),
            ("Reverse a linked list in place.", .coding),
            ("Merge two sorted arrays without extra space.", .coding),
            ("Explain the sliding window technique with an example.", .coding),
            ("When would you use BFS instead of DFS?", .coding),
            ("Why is quicksort O(n log n) on average but O(n^2) in the worst case?", .coding),
            ("Is O(n) always faster than O(n log n)?", .coding),
            ("How do you avoid an off-by-one error in C++?", .coding),
            ("Explain recursion in Python.", .coding),
        ])
        // Coding problems phrased as design, and questions about what code prints.
        assertRoutes([
            ("Design an algorithm to serialize and deserialize a binary tree.", .coding),
            ("Design a data structure that supports insert, delete and getRandom in constant time.", .coding),
            ("What's the output?\nprint([i * i for i in range(3)])", .coding),
            ("How would you find the median of a stream of numbers?", .coding),
        ])
        XCTAssertEqual(CodeEvidence.strength(of: "print([i * i for i in range(3)])"), .hint,
                       "A call and a comprehension")
        XCTAssertEqual(CodeEvidence.strength(of: "Pick [one for each in the list] please"), .none,
                       "A comprehension alone is 1 point")
        // A data structure alone is a topic of 1 point: not enough for any route.
        XCTAssertEqual(route("How does a hash map handle collisions?"), .quick)
        XCTAssertEqual(RouteClassifier.signals(in: "How does a hash map handle collisions?").codingTopic, 1)
        // Data structures add 2 points at most.
        let many = RouteClassifier.signals(in: "Arrays, a linked list, a trie, a heap and a deque.")
        XCTAssertEqual(many.codingTopic, 2)
        XCTAssertEqual(many.codingTask, 0, "No verb starts it")
        XCTAssertEqual(RouteClassifier.signals(in: "Sort a linked list.").codingTask, 2, "A verb and a structure")
        XCTAssertEqual(RouteClassifier.signals(in: "Sort the meeting notes.").codingTask, 0, "A verb alone")
    }

    // MARK: System design signals

    func testDesignAndScalingTakeTheDeepRoute() {
        assertRoutes([
            ("How would you design a news feed for millions of users?", .deep),
            ("How would you scale a chat service?", .deep),
            ("Explain consistent hashing, sharding and replication.", .deep),
            ("Compare SQL and NoSQL databases. What are the tradeoffs?", .deep),
            ("Explain the trade-off between consistency and availability.", .deep),
            ("Walk me through the architecture of a CDN.", .deep),
            ("Redesign our monolith as microservices.", .deep),
            ("How do you reduce latency when throughput grows?", .deep),
            ("Prove that every comparison sort needs n log n comparisons.", .deep),
        ])
        assertRoutes([
            ("Design patterns: when would you use the observer pattern?", .quick),
            ("Design principles for small teams?", .quick),
            ("How do you reduce latency?", .quick),
        ])
        // However many design phrases occur, they are one task.
        let design = RouteClassifier.signals(in: "Design a cache. How would you design the eviction? Design it.")
        XCTAssertEqual(design.deepTask, 2)
        XCTAssertEqual(RouteClassifier.signals(in: "Design a URL shortener.").deepTopic, 1)
        XCTAssertEqual(RouteClassifier.signals(in: "System design of a scalable CDN").deepTopic, 5)
    }

    // MARK: Short definitional questions

    func testShortDefinitionalQuestionsTakeTheQuickRoute() {
        assertRoutes([
            ("What is dynamic programming?", .quick),
            ("Define memoization.", .quick),
            ("What is an algorithm?", .quick),
            ("What is the time complexity of binary search?", .quick),
            ("What's a trie?", .quick),
            ("What are microservices?", .quick),
            ("Explain what a load balancer is.", .quick),
            ("What is the CAP theorem?", .quick),
            ("What is a load balancer?", .quick),
        ])
        XCTAssertTrue(RouteClassifier.signals(in: "What is dynamic programming?").definitional)
        // Two sentences, a second line, or more than 12 words are not a short definitional question.
        assertRoutes([
            ("What is dynamic programming? Use it to solve coin change.", .coding),
            ("What is this?\nfor i in range(3): print(i)", .coding),
            ("What is the time complexity of binary search and why is it logarithmic for sorted arrays?",
                .coding),
        ])
        let longer = "What is a load balancer and how does it spread traffic across many servers?"
        XCTAssertEqual(longer.split(separator: " ").count, 14)
        XCTAssertFalse(RouteClassifier.signals(in: longer).definitional)
        let twelve = "What is a load balancer and how does it spread network traffic?"
        XCTAssertEqual(twelve.split(separator: " ").count, 12)
        XCTAssertTrue(RouteClassifier.signals(in: twelve).definitional, "12 words is the most")
        // A deep mode still decides a definitional question.
        XCTAssertEqual(route("What is overfitting?", .machineLearning), .deep)
        XCTAssertEqual(route("What is dynamic programming?", .research), .deep)
    }

    // MARK: Behavioural framing

    func testAStoryAboutPastWorkIsNotACodingOrDesignRequest() {
        assertRoutes([
            ("Tell me about a time you had to implement a feature under a tight deadline.", .quick),
            ("Have you ever debugged a production outage?", .quick),
            ("Describe a situation where your team disagreed about the architecture.", .quick),
            ("Tell me about a system you built and the tradeoffs you made.", .quick),
            ("Describe your experience with distributed systems.", .quick),
        ])
        XCTAssertEqual(route("Tell me about a time you designed a system.", .systemDesign), .deep)
        XCTAssertEqual(route("Tell me about a time you had to debug something. " + String(repeating: "x", count: 400)),
                       .deep, "A long story is deep")
        // A request that opens like a story but asks about a subject is not one.
        XCTAssertEqual(route("Describe the architecture of Kafka."), .deep)
        XCTAssertEqual(route("Tell me about the time complexity of heapsort."), .coding)
        XCTAssertEqual(route("Give an example of a time complexity worse than O(n^2)."), .coding)
        XCTAssertFalse(RouteClassifier.signals(in: "Tell me about a time complexity bound.").behavioural)
        XCTAssertTrue(RouteClassifier.signals(in: "Describe a time when your team missed a deadline.").behavioural)
    }

    // MARK: Whole words

    func testPhrasesMatchWholeWordsOnly() {
        XCTAssertEqual(route("How can I improve my resume?"), .quick, "\"prove\" is not in \"improve\"")
        XCTAssertEqual(RouteClassifier.signals(in: "Explain derived classes.").deepTask, 0)
        XCTAssertEqual(RouteClassifier.signals(in: "Our predesign a week ago").deepTask, 0)
        XCTAssertEqual(RouteClassifier.signals(in: "Which arrays?").codingTopic, 1)
        XCTAssertEqual(RouteClassifier.signals(in: "Which arraylike thing?").codingTopic, 0)
        XCTAssertEqual(route("What should I debug"), .coding, "A phrase at the very end counts")
        XCTAssertEqual(RouteClassifier.signals(in: "Big-O of it").codingTopic, 2)
        XCTAssertEqual(RouteClassifier.signals(in: "C++ or C#").codingTopic, 4)
    }

    func testRouteWordsSplitsOnEverythingButLettersDigitsAndUnderscores() {
        let words = RouteWords("Trade-off; Big-O, C++ and snake_case 42!")
        XCTAssertEqual(words.all, ["trade", "off", "big", "o", "c", "and", "snake_case", "42"])
        XCTAssertEqual(words.found, ["trade off", "big o"])
        XCTAssertTrue(words.start(with: "trade off"))
        XCTAssertFalse(words.start(with: "big o"), "Only the first words")
        XCTAssertFalse(RouteWords("trade").start(with: "trade off"), "Shorter than the phrase")
        XCTAssertEqual(RouteWords("").all, [])
        XCTAssertEqual(RouteWords("Écrire un algorithme").all, ["écrire", "un", "algorithme"])
        // Every phrase is lowercase words separated by single spaces, so it can match.
        for phrase in RouteClassifier.phrases {
            XCTAssertEqual(RouteWords(phrase).all.joined(separator: " "), phrase)
        }
    }

    // MARK: The rule

    /// The rule's order on signals set by hand, without reading any text.
    func testTheRuleTakesItsStepsInOrder() {
        func decide(_ signals: RouteSignals, _ mode: InterviewMode = .technical) -> Difficulty {
            RouteClassifier.route(signals, mode: mode)
        }
        XCTAssertEqual(decide(RouteSignals(), .algorithms), .coding)
        XCTAssertEqual(decide(RouteSignals(behavioural: true, deepTask: 8), .algorithms), .coding)
        XCTAssertEqual(decide(RouteSignals(hasCode: true, behavioural: true, deepTask: 8)), .coding)
        XCTAssertEqual(decide(RouteSignals(codingRequest: true, behavioural: true)), .quick)
        XCTAssertEqual(decide(RouteSignals(behavioural: true, codingTask: 4), .systemDesign), .deep)
        XCTAssertEqual(decide(RouteSignals(behavioural: true, long: true)), .deep)
        XCTAssertEqual(decide(RouteSignals(codingRequest: true, deepTask: 8)), .coding)
        // Tasks, with a tie to coding, and before topics.
        XCTAssertEqual(decide(RouteSignals(codingTask: 2, deepTask: 2)), .coding)
        XCTAssertEqual(decide(RouteSignals(codingTask: 2, deepTask: 4)), .deep)
        XCTAssertEqual(decide(RouteSignals(codingTask: 4, deepTask: 2)), .coding)
        XCTAssertEqual(decide(RouteSignals(deepTask: 2, codingTopic: 10)), .deep)
        XCTAssertEqual(decide(RouteSignals(codingTask: 2, deepTopic: 10)), .coding)
        // Topics, with a tie to coding, and the threshold.
        XCTAssertEqual(decide(RouteSignals(codingTopic: 2, deepTopic: 2)), .coding)
        XCTAssertEqual(decide(RouteSignals(codingTopic: 2, deepTopic: 3)), .deep)
        XCTAssertEqual(decide(RouteSignals(codingTopic: 1, deepTopic: 1)), .quick)
        XCTAssertEqual(decide(RouteSignals(codingTopic: 1)), .quick)
        XCTAssertEqual(decide(RouteSignals(deepTopic: 1)), .quick)
        XCTAssertEqual(decide(RouteSignals(deepTopic: 2)), .deep)
        XCTAssertEqual(decide(RouteSignals()), .quick)
        // A deep mode adds 2 deep points.
        XCTAssertEqual(decide(RouteSignals(), .systemDesign), .deep)
        XCTAssertEqual(decide(RouteSignals(codingTopic: 2), .research), .coding, "2 against 2")
        XCTAssertEqual(decide(RouteSignals(codingTopic: 2, deepTopic: 1), .mlops), .deep)
        XCTAssertEqual(decide(RouteSignals(codingTopic: 2), .hr), .coding, "HR is not a deep mode")
        XCTAssertEqual(decide(RouteSignals(), .machineLearning), .deep)
        XCTAssertEqual(decide(RouteSignals(), .cybersecurity), .quick)
        // A definitional question scores no topic; length still counts.
        XCTAssertEqual(decide(RouteSignals(definitional: true, codingTopic: 6)), .quick)
        XCTAssertEqual(decide(RouteSignals(definitional: true, deepTopic: 6)), .quick)
        XCTAssertEqual(decide(RouteSignals(definitional: true, codingTask: 2)), .coding, "Tasks still count")
        XCTAssertEqual(decide(RouteSignals(long: true)), .deep)
        XCTAssertEqual(decide(RouteSignals(codingTopic: 2, long: true)), .coding)
        XCTAssertEqual(decide(RouteSignals(codingTopic: 1, long: true)), .deep)
    }

    func testTheSignalsOfARequestAreScoredAsDocumented() {
        let problem = "Given an array of numbers, return the maximum sum of a subarray in O(n) time using "
            + "dynamic programming in Python."
        XCTAssertEqual(RouteClassifier.signals(in: problem), RouteSignals(
            codingTask: 4,
            // Technique 2, complexity notation 2, language 2, data structures 2 (array, subarray).
            codingTopic: 8
        ))
        let design = "How would you design a scalable rate limiter? Discuss the tradeoffs and the bottleneck."
        XCTAssertEqual(RouteClassifier.signals(in: design), RouteSignals(
            // The design request, and "tradeoffs".
            deepTask: 4,
            // "scalable" 2, "rate limiter" 1, "bottleneck" 1.
            deepTopic: 4
        ))
        XCTAssertEqual(RouteClassifier.signals(in: "QPS = 10000\nclient -> cache"), RouteSignals(
            codeHint: true,
            codingTopic: 2,
            deepTopic: 1
        ))
    }

    // MARK: Long requests

    /// Words that are no signal, for filling a long request.
    private func filler(characters: Int) -> String {
        String(String(repeating: "the quick brown fox jumps over the lazy dog. ", count: characters / 45 + 1)
            .prefix(characters))
    }

    func testALongRequestIsReadAtItsStartAndEnd() {
        let middle = filler(characters: 6_000) + "\n```\ncode\n```\nDesign a cache.\n" + filler(characters: 6_000)
        XCTAssertGreaterThan(middle.count, RouteClassifier.readLimit)
        XCTAssertEqual(route(middle), .deep, "Only its length is read: the middle is not")
        XCTAssertEqual(RouteClassifier.signals(in: middle), RouteSignals(long: true))
        XCTAssertEqual(route("Reverse a linked list.\n" + filler(characters: 12_000)), .coding)
        XCTAssertEqual(route(filler(characters: 12_000) + "\nWhat is its time complexity?"), .coding,
                       "Complexity 2 against length 2")
        XCTAssertEqual(route(filler(characters: 12_000) + "\n```\nlet x = 1\n```"), .coding)

        let exact = filler(characters: RouteClassifier.readLimit)
        XCTAssertEqual(RouteClassifier.excerpt(of: exact), exact, "At the limit the whole text is read")
        let over = exact + "!"
        let excerpt = RouteClassifier.excerpt(of: over)
        XCTAssertEqual(excerpt.count, RouteClassifier.readLimit + 1)
        XCTAssertEqual(String(excerpt.prefix(RouteClassifier.readLimit / 2)), String(over.prefix(4_000)))
        XCTAssertTrue(excerpt.hasSuffix(String(over.suffix(4_000))))
        XCTAssertEqual(RouteClassifier.excerpt(of: filler(characters: 48_000)).count, RouteClassifier.readLimit + 1,
                       "However long the request, the same amount is read")
    }

    // MARK: Changes from the keyword classifier

    /// The classifier before this one (`Difficulty.classify` at 8c3aff9), copied as a reference.
    private func keywordRoute(_ text: String, _ mode: InterviewMode) -> Difficulty {
        let input = text.lowercased()
        let coding = ["write code", "implement ", "algorithm", "debug ", "time complexity", "sql query",
                      "dynamic programming"]
        if mode == .algorithms || coding.contains(where: input.contains) {
            return .coding
        }
        let deepModes: [InterviewMode] = [.research, .systemDesign, .machineLearning, .mlops]
        let deep = ["prove ", "derive ", "tradeoff", "architecture", "design a"]
        if deepModes.contains(mode) || input.count > 400 || deep.contains(where: input.contains) {
            return .deep
        }
        return .quick
    }

    /// Each route that changed on purpose, with the reason, and routes that did not change.
    func testTheRoutesThatChangedFromTheKeywordClassifierChangedOnPurpose() {
        let longProblem = "Given an array of integers, find the length of the longest run of equal values. "
            + String(repeating: "The values can be negative and the run may wrap around the end. ", count: 6)
        XCTAssertGreaterThan(longProblem.count, 400)
        let changed: [(text: String, mode: InterviewMode, before: Difficulty, after: Difficulty)] = [
            // Short definitional questions: the topic named is being defined.
            ("What is dynamic programming?", .technical, .coding, .quick),
            ("What is the time complexity of binary search?", .technical, .coding, .quick),
            ("What is the time complexity of a hash map lookup?", .systemDesign, .coding, .deep),
            // Problem statements and data-structure tasks.
            ("Given an array of integers nums and an integer target, return the indices of the two numbers "
                + "that add up to target.", .technical, .quick, .coding),
            ("Reverse a linked list.", .technical, .quick, .coding),
            (longProblem, .technical, .deep, .coding),
            // Algorithm topics the keyword list did not name.
            ("When would you use BFS instead of DFS?", .technical, .quick, .coding),
            // Code with no keyword.
            ("def two_sum(nums, target):\n    return []", .technical, .quick, .coding),
            // System-design topics and requests the keyword list did not name.
            ("Explain consistent hashing, sharding and replication.", .technical, .quick, .deep),
            ("How would you scale a chat service?", .technical, .quick, .deep),
            ("Explain the trade-off between consistency and availability.", .technical, .quick, .deep),
            // "prove " matched inside "improve ".
            ("How can I improve my resume?", .technical, .deep, .quick),
            // "implement " in a story about past work.
            ("Tell me about a time you had to implement a feature under a tight deadline.", .technical, .coding,
             .quick),
            // "algorithm" with more design than coding in a design mode.
            ("Which algorithm does consistent hashing use?", .systemDesign, .coding, .deep),
        ]
        for item in changed {
            XCTAssertEqual(keywordRoute(item.text, item.mode), item.before, "Before: " + item.text)
            XCTAssertEqual(route(item.text, item.mode), item.after, "After: " + item.text)
        }
        let kept: [(String, InterviewMode)] = [
            ("Write code to reverse a list", .technical),
            ("Implement an LRU cache.", .technical),
            ("Design a cache", .technical),
            ("What is FIFO?", .technical),
            ("Explain the time complexity of merge sort.", .technical),
            ("Write an SQL query that finds duplicate emails.", .technical),
            ("What are the tradeoffs of microservices?", .technical),
            ("Describe the architecture of Kafka.", .technical),
            ("Redesign a legacy monolith as microservices.", .technical),
            ("Two sum", .algorithms),
            ("Q", .systemDesign),
            ("How do you monitor drift?", .mlops),
            ("Tell me about yourself.", .hr),
            (String(repeating: "a", count: 401), .technical),
        ]
        for (text, mode) in kept {
            XCTAssertEqual(route(text, mode), keywordRoute(text, mode), text)
        }
    }

    // MARK: Through Difficulty

    func testDifficultyClassifiesTheReviewedSpokenQuestionAndScoresDeep() {
        let app = "Answer the spoken question."
        XCTAssertEqual(Difficulty.classify(InterviewRequest(question: app, spokenQuestion: "Reverse a linked list.")),
                       .coding)
        XCTAssertEqual(Difficulty.classify(InterviewRequest(question: "Reverse a linked list.", spokenQuestion: " ")),
                       .coding, "A blank spoken question leaves the typed one")
        XCTAssertEqual(Difficulty.classify(InterviewRequest(question: "Reverse a linked list.",
                                                            spokenQuestion: "What is a queue?")),
                       .quick, "The spoken question decides alone")
    }
}
