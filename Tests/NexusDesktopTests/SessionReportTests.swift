// Copyright (c) 2026 Vineet Bhatt
//
// The session report (`SessionReport`, `MarkdownText`, `SessionReportFile`). Real tests, not mocked: each
// builds the report from fixed input written here, with the real `RubricDecoder` for rubric results, and
// no fake, engine, vault or network. Rendering is checked with Foundation's own Markdown parser
// (`AttributedString(markdown:)`, GitHub-flavoured), one real renderer; other renderers are not checked.
// The file test writes to a temporary folder. The toolbar button and its save panel are not exercised
// here: they need a person at the screen.
import Foundation
import NexusIntelligence
import NexusStorage
import XCTest
@testable import NexusDesktop

@MainActor
final class SessionReportTests: XCTestCase {
    private let india = TimeZone(identifier: "Asia/Kolkata")!
    /// 2026-12-30 08:35:00 UTC, 14:05 in India.
    private let exported = Date(timeIntervalSince1970: 1_798_619_700)

    private func id(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number))!
    }

    private func entry(_ number: Int, question: String, answer: String, model: String = "Ollama · qwen3-coder:30b",
                       mode: String = "Technical", first: Double? = 812, total: Double = 4_312.5) -> SessionEntry {
        SessionEntry(id: id(number), date: exported.addingTimeInterval(Double(number) * 100), mode: mode,
                     question: question, answer: answer, model: model, firstTokenMS: first, elapsedMS: total)
    }

    private func record(_ entry: SessionEntry?, page: Page = .live, local: Bool? = true,
                        sources: Set<ContextSource> = [], label: String? = nil) -> RunRecord {
        RunRecord(page: page, label: label ?? entry?.model ?? "Ollama · qwen3-coder:30b", isLocal: local,
                  sources: sources, firstTokenMS: entry?.firstTokenMS ?? 640, elapsedMS: entry?.elapsedMS ?? 2_000,
                  entryID: entry?.id)
    }

    private func report(entries: [SessionEntry] = [], records: [UUID: RunRecord] = [:],
                        mockReviews: [MockReview] = [], rubricReviews: [RubricReview] = [],
                        page: Page = .live, generating: Bool = false) -> SessionReport {
        SessionReport(exported: exported, page: page, liveMode: .systemDesign, mockTrack: .behavioral,
                      entries: entries, records: records, mockReviews: mockReviews, rubricReviews: rubricReviews,
                      generating: generating)
    }

    private func lines(_ report: SessionReport) -> [String] {
        report.markdown(in: india).components(separatedBy: "\n")
    }

    /// The lines from `heading` up to the next heading of the same or a higher level.
    private func section(_ heading: String, in report: SessionReport) throws -> [String] {
        let all = lines(report)
        let start = try XCTUnwrap(all.firstIndex(of: heading), "No heading \(heading)")
        let level = heading.prefix { $0 == "#" }.count
        let rest = all[(start + 1)...]
        let end = rest.firstIndex { line in
            let hashes = line.prefix { $0 == "#" }.count
            return hashes > 0 && hashes <= level && line.dropFirst(hashes).first == " "
        } ?? all.endIndex
        return Array(all[start..<end])
    }

    // MARK: Header, answers and latency

    func testTheHeaderNamesTheTimePageModeAndCounts() throws {
        let asked = entry(1, question: "How would you find a slow query?", answer: "Start with EXPLAIN ANALYZE.")
        let built = report(entries: [asked], records: [asked.id: record(asked)])
        let header = try section("# NEXUS AI session report", in: built).prefix(10)
        XCTAssertEqual(Array(header), [
            "# NEXUS AI session report",
            "",
            "- Exported: 2026-12-30 14:05 +05:30",
            "- Page: Live session",
            "- Live session mode: System design",
            "- Answers: 1. Mock reviews: 0. Rubric estimates: 0.",
            "- Shared with a cloud provider: answers 0 of 1, Mock reviews 0 of 0, rubric estimates 0 of 0.",
            "",
            "Questions, answers and every other text from a person or a model are quoted as plain text, with "
                + "Markdown characters escaped. Routes are as the inference engine reported them.",
            "",
        ])
        let text = built.markdown(in: india)
        XCTAssertFalse(text.contains("Mock studio track"), "No Mock work and not on the page")
        XCTAssertTrue(text.hasSuffix("ANALYZE\\.\n"), "The report does not end with one line break")
        XCTAssertEqual(built.fileName(in: india), "NEXUS AI session 2026-12-30 1405.md")
        XCTAssertEqual(report(page: .mock).fileName(in: TimeZone(identifier: "UTC")!),
                       "NEXUS AI session 2026-12-30 0835.md")
    }

    func testAnAnswerShowsItsPageModeTimeRouteModelLatencyAndText() throws {
        let asked = entry(1, question: "How would you find a slow query?", answer: "Start with EXPLAIN ANALYZE.")
        let built = report(entries: [asked], records: [asked.id: record(asked, page: .coding)])
        XCTAssertEqual(try section("### Answer 1", in: built), [
            "### Answer 1",
            "",
            "- Page: Coding workspace",
            "- Mode: Technical",
            "- Answered at: 14:06:40",
            "- Route: Local model",
            "- Model: Ollama · qwen3\\-coder\\:30b",
            "- Latency: first token 812.0 ms, total 4312.5 ms",
            "",
            "Question:",
            "",
            "> How would you find a slow query?",
            "",
            "Answer:",
            "",
            "> Start with EXPLAIN ANALYZE\\.",
            "",
        ])
    }

    func testACloudAnswerIsMarkedWithWhatItSentAndALocalOneIsNot() throws {
        let local = entry(1, question: "Local question", answer: "Local answer")
        let cloud = entry(2, question: "Cloud question", answer: "Cloud answer", model: "api.example.com · gpt-x",
                          first: nil, total: 900)
        let bare = entry(3, question: "Bare cloud question", answer: "Bare cloud answer",
                         model: "api.example.com · gpt-x")
        let built = report(entries: [local, cloud, bare], records: [
            local.id: record(local),
            cloud.id: record(cloud, local: false, sources: [.transcript, .history]),
            bare.id: record(bare, local: false),
        ])
        let text = built.markdown(in: india)
        XCTAssertTrue(text.contains("- Shared with a cloud provider: answers 2 of 3, Mock reviews 0 of 0, "
                                    + "rubric estimates 0 of 0."))
        let first = try section("### Answer 1", in: built)
        XCTAssertFalse(first.joined().contains("cloud provider"), "A local answer is marked: \(first)")
        XCTAssertTrue(first.contains("- Route: Local model"))
        XCTAssertEqual(Array(try section("### Answer 2 · shared with a cloud provider", in: built).prefix(9)), [
            "### Answer 2 · shared with a cloud provider",
            "",
            "- Page: Live session",
            "- Mode: Technical",
            "- Answered at: 14:08:20",
            "- Route: Cloud provider",
            "- Model: api\\.example\\.com · gpt\\-x",
            "- Latency: no first token, total 900.0 ms",
            // The sources in `ContextSource`'s order, whatever order they were given in.
            "- Shared with the cloud provider: this request, with earlier turns and reviewed transcript.",
        ])
        XCTAssertTrue(try section("### Answer 3 · shared with a cloud provider", in: built)
            .contains("- Shared with the cloud provider: this request, with no other context."))
    }

    func testARouteThatWasNotReportedOrNotRecordedIsNeitherLocalNorCloud() throws {
        let unreported = entry(1, question: "q1", answer: "a1", model: "Selecting model")
        let unrecorded = entry(2, question: "q2", answer: "a2")
        let built = report(entries: [unreported, unrecorded],
                           records: [unreported.id: record(unreported, local: nil)])
        let first = try section("### Answer 1", in: built)
        XCTAssertTrue(first.contains("- Route: Not reported by the inference engine"))
        XCTAssertFalse(first.contains { $0.hasPrefix("- Shared") })
        let second = try section("### Answer 2", in: built)
        XCTAssertTrue(second.contains("- Page: Not recorded"))
        XCTAssertTrue(second.contains("- Route: Not recorded"))
        let text = built.markdown(in: india)
        XCTAssertTrue(text.contains("- Shared with a cloud provider: answers 0 of 2,"))
        XCTAssertTrue(text.contains("- Route not reported or not recorded: 2."))
    }

    func testTheLatencySummaryMatchesThePerformancePage() throws {
        let firsts: [Double?] = [400, nil, 100, 300, 200]
        let entries = firsts.enumerated().map { index, first in
            entry(index + 1, question: "q", answer: "a", first: first, total: Double(index + 1) * 1_000)
        }
        let built = report(entries: entries)
        XCTAssertEqual(Array(try section("## Latency", in: built)), [
            "## Latency",
            "",
            "Over this session's answers, as the Performance page measures them. Rubric scores are not included.",
            "",
            "- Answers: 5, of which 4 have a first token",
            "- Time to first token: p50 200.0 ms, p95 400.0 ms, p99 400.0 ms",
            "- Total time: p50 3000.0 ms, p95 5000.0 ms, p99 5000.0 ms",
            "",
        ])
        // The same nearest-rank percentiles as the Performance page's "Current session latency" card.
        for values in [[100.0], [100, 200], [5, 1, 9, 3, 7, 2, 8], Array(stride(from: 1.0, through: 250, by: 1))] {
            let sorted = values.sorted()
            for percent in [50, 95, 99] {
                let ours = try XCTUnwrap(SessionReport.percentile(sorted, percent))
                XCTAssertEqual(String(format: "%.1f ms", ours), LibraryPanel.percentile(sorted, percent))
            }
        }
        XCTAssertNil(SessionReport.percentile([], 50))
        XCTAssertTrue(report(mockReviews: [MockReview(question: "q", response: "r", feedback: "f")])
            .markdown(in: india).contains("- Time to first token: no samples"))
    }

    // MARK: Mock reviews and rubric estimates

    func testAMockReviewIsListedOnceWithItsRoute() throws {
        let typed = entry(1, question: "Typed question", answer: "Typed answer")
        let reviewEntry = entry(2, question: "Give feedback on my answer…", answer: "Clear, but name a metric.",
                                model: "api.example.com · gpt-x", mode: "Mock interview", first: 300, total: 1_500)
        let run = record(reviewEntry, page: .mock, local: false, sources: [.history])
        let review = MockReview(question: "Tell me about a time you changed your mind.",
                                response: "I agreed to try my colleague's design first.",
                                feedback: "Clear, but name a metric.", run: run)
        let unrecorded = MockReview(question: "Second question", response: "Second reply", feedback: "Second feedback")
        let built = report(entries: [typed, reviewEntry], records: [typed.id: record(typed), reviewEntry.id: run],
                           mockReviews: [review, unrecorded], page: .mock)
        let text = built.markdown(in: india)
        XCTAssertEqual(built.listedAnswers.map(\.id), [typed.id], "The review's own answer is listed twice")
        XCTAssertFalse(text.contains("### Answer 2"))
        XCTAssertTrue(text.contains("- Mock studio track: Behavioral"))
        XCTAssertTrue(text.contains("- Answers: 1. Mock reviews: 2. Rubric estimates: 0."))
        XCTAssertTrue(text.contains("- Shared with a cloud provider: answers 0 of 1, Mock reviews 1 of 2, "))
        XCTAssertTrue(text.contains("- Answers: 2, of which 2 have a first token"), "Latency covers every answer")
        XCTAssertEqual(try section("### Mock review 1 · shared with a cloud provider", in: built), [
            "### Mock review 1 · shared with a cloud provider",
            "",
            "- Route: Cloud provider",
            "- Model: api\\.example\\.com · gpt\\-x",
            "- Latency: first token 300.0 ms, total 1500.0 ms",
            "- Shared with the cloud provider: this request, with earlier turns.",
            "",
            "Interviewer's question:",
            "",
            "> Tell me about a time you changed your mind\\.",
            "",
            "Your response:",
            "",
            "> I agreed to try my colleague's design first\\.",
            "",
            "Feedback:",
            "",
            "> Clear, but name a metric\\.",
            "",
        ])
        XCTAssertEqual(Array(try section("### Mock review 2", in: built).prefix(4)), [
            "### Mock review 2", "", "- Route: Not recorded", "",
        ])
    }

    private let typed = "I'd start with EXPLAIN ANALYZE on the slow query to see the plan. If it shows a sequential "
        + "scan on a large table, an index on the filter column is likely to help. I would confirm it by "
        + "comparing the plan and the timing before and after."

    private func modelReply(_ items: [[String: String]]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: ["criteria": items], options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    func testRubricLevelsAppearOnlyWithTheirGroundedQuotes() throws {
        let request = RubricScoringRequest(track: .technical, question: "How would you investigate a slow query?",
                                           answer: typed)
        let paraphrase = "adding an index on the filtered column should help"
        let reply = modelReply([
            ["id": "accuracy", "level": "mostly", "evidence": "an index on the filter column is likely to help",
             "improvement": "Say when an index would not help."],
            // A paraphrase: the decoder refuses it, so its level must not appear.
            ["id": "mechanism", "level": "partial", "evidence": paraphrase, "improvement": "Explain the scan."],
        ])
        let result = RubricDecoder.decode(reply, for: request)
        let run = record(nil, page: .mock, local: true, label: "Ollama · qwen3-coder:30b")
        let review = RubricReview(track: .technical, question: request.question, response: typed, result: result,
                                  run: run)
        let built = report(rubricReviews: [review], page: .mock)
        let estimate = try section("### Rubric estimate 1", in: built)
        XCTAssertEqual(Array(estimate.prefix(7)), [
            "### Rubric estimate 1",
            "",
            "- Track: Technical",
            "- Rubric: Technical, draft",
            "- Route: Local model",
            "- Model: Ollama · qwen3\\-coder\\:30b",
            "- Latency: first token 640.0 ms, total 2000.0 ms",
        ])
        XCTAssertEqual(try section("#### Technical accuracy: Mostly accurate (estimate)", in: built), [
            "#### Technical accuracy: Mostly accurate (estimate)",
            "",
            "Quote from the answer:",
            "",
            "> an index on the filter column is likely to help",
            "",
            "Improvement:",
            "",
            "> Say when an index would not help\\.",
            "",
        ])
        XCTAssertEqual(try section("#### Explains the mechanism: Not scored", in: built), [
            "#### Explains the mechanism: Not scored",
            "",
            MarkdownText.inline(CriterionProblem.evidenceNotInAnswer.explanation),
            "",
        ])
        for name in ["Practical method", "Clarity"] {
            XCTAssertEqual(try section("#### \(name): Not scored", in: built)[2],
                           MarkdownText.inline(CriterionProblem.missing.explanation))
        }
        let text = built.markdown(in: india)
        XCTAssertFalse(text.contains("Partial"), "A level without a grounded quote is shown")
        XCTAssertFalse(text.contains(paraphrase), "An ungrounded quote is shown")
        XCTAssertFalse(text.contains("Explain the scan"), "The refused row's improvement is shown")
        XCTAssertFalse(text.contains("\"criteria\""), "The model's raw reply is shown")
        XCTAssertTrue(text.contains("- Mock studio track: Behavioral"))
        XCTAssertTrue(text.contains("Each level is the model's estimate, shown only with a quote of the answer's own "
                                    + "words that grounds it."))
    }

    func testARejectedReplyShowsTheWholeAnswerAsNotScored() throws {
        let request = RubricScoringRequest(track: .technical, question: "q", answer: typed)
        let result = RubricDecoder.decode("Sure! Mostly accurate.", for: request)
        XCTAssertEqual(result, .notScored(.notAnObject))
        let review = RubricReview(track: .technical, question: "q", response: typed, result: result,
                                  run: record(nil, page: .mock, local: false, sources: []))
        let built = report(rubricReviews: [review])
        XCTAssertEqual(try section("#### Whole answer: Not scored", in: built), [
            "#### Whole answer: Not scored",
            "",
            MarkdownText.inline(RubricOutputProblem.notAnObject.explanation),
            "",
        ])
        let text = built.markdown(in: india)
        XCTAssertTrue(text.contains("### Rubric estimate 1 · shared with a cloud provider"))
        XCTAssertTrue(text.contains("rubric estimates 1 of 1."))
        XCTAssertFalse(text.contains("Mostly accurate"))
    }

    // MARK: Model text as plain text

    /// Text that would add structure if it were written into Markdown as it is.
    private let probes = [
        "# Heading\n## Another\nSetext heading\n===\nAnd one more\n---",
        "[click here](https://evil.example/steal) and ![pixel](https://evil.example/p.png)",
        "[ref]: https://evil.example\nSee [ref] and [ref][] and [[Wiki link]] and [^1]",
        "<https://evil.example> <script>alert(1)</script> <img src=x onerror=alert(1)>",
        "www.evil.example and https://evil.example/path?q=1 and ftp://evil.example",
        "```swift\nlet x = 1\n```\n~~~\ncode\n~~~\n`inline`",
        "- item\n+ item\n* item\n1. item\n2) item\n> quoted\n>> nested",
        "| a | b |\n|---|---|\n| 1 | 2 |",
        "**bold** __bold__ *em* _em_ ~~strike~~ ==mark== $x^2$ :smile: @someone #123 %%hidden%%",
        "&lt;b&gt; &amp; &#60;script&#62; &copy;",
        "line ending in a backslash \\\nnext \\\\ line",
        "    indented code\n\tTabbed\n\n    after a blank line",
        "***\n___\n- - -",
        "Right\u{202E}gnp.exe and \u{2066}isolate\u{2069} and a\u{0000}b\u{0007}c and \u{200F}mark",
        "Windows\r\nline\rbreaks\u{2028}and\u{2029}separators\u{0085}next\u{000B}tab\u{000C}feed",
    ]

    /// What a quoted text shows: the original with its lines as Foundation's parser joins them (a line
    /// break inside a paragraph, paragraphs run together), leading spaces as no-break spaces, trailing
    /// spaces dropped and hidden characters as U+FFFD.
    private func shown(_ text: String) -> String {
        var paragraphs: [[String]] = [[]]
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
            if trimmed.isEmpty {
                paragraphs.append([])
                continue
            }
            let lead = line.prefix { $0 == " " || $0 == "\t" }
            let spaces = lead.map { $0 == "\t" ? String(repeating: "\u{00A0}", count: 4) : "\u{00A0}" }.joined()
            let rest = line.dropFirst(lead.count)
            var body = String(rest)
            while body.last == " " || body.last == "\t" {
                body.removeLast()
            }
            let visible = String(String.UnicodeScalarView(body.unicodeScalars.map {
                MarkdownText.isHidden($0) ? MarkdownText.replacement : $0
            }))
            paragraphs[paragraphs.count - 1].append(spaces + visible)
        }
        return paragraphs.filter { !$0.isEmpty }.map { $0.joined(separator: "\n") }.joined()
    }

    /// No inline styling: no emphasis, code or strikethrough, only the line breaks the quote adds.
    private func onlyLineBreaks(_ intent: InlinePresentationIntent?) -> Bool {
        guard let intent else {
            return true
        }
        return intent.isSubset(of: [.lineBreak, .softBreak])
    }

    private func isHeader(_ kind: PresentationIntent.Kind) -> Bool {
        if case .header = kind {
            return true
        }
        return false
    }

    func testQuotedTextRendersAsWrittenWithNoLinkHeadingOrOtherStructure() throws {
        for probe in probes {
            let block = MarkdownText.quoted(probe)
            XCTAssertFalse(block.isEmpty)
            for line in block {
                XCTAssertTrue(line == ">" || line.hasPrefix("> "), "A line left the quote: \(line.debugDescription)")
            }
            let markdown = block.joined(separator: "\n")
            let parsed = try AttributedString(markdown: markdown,
                                              options: .init(interpretedSyntax: .full))
            XCTAssertEqual(String(parsed.characters), shown(probe), "Rendered differently: \(probe.debugDescription)")
            for run in parsed.runs {
                XCTAssertNil(run.link, "A link from \(probe.debugDescription)")
                XCTAssertNil(run.imageURL, "An image from \(probe.debugDescription)")
                XCTAssertTrue(onlyLineBreaks(run.inlinePresentationIntent),
                              "Inline styling from \(probe.debugDescription)")
                let kinds = run.presentationIntent?.components.map(\.kind) ?? []
                for kind in kinds {
                    switch kind {
                    case .blockQuote, .paragraph:
                        continue
                    default:
                        XCTFail("\(kind) from \(probe.debugDescription)")
                    }
                }
                XCTAssertTrue(kinds.contains(.blockQuote), "Text outside the quote from \(probe.debugDescription)")
            }
        }
    }

    /// A bare e-mail address is the one link that escaping does not stop: GitHub-flavoured Markdown
    /// finds it in plain text. Its visible text is the address itself, so it cannot hide another target.
    func testABareEmailAddressIsTheOnlyLinkAndShowsItsOwnAddress() throws {
        let markdown = MarkdownText.quoted("Write to someone@evil.example for help.").joined(separator: "\n")
        let parsed = try AttributedString(markdown: markdown, options: .init(interpretedSyntax: .full))
        let links = parsed.runs.compactMap { run -> (String, URL)? in
            run.link.map { (String(parsed[run.range].characters), $0) }
        }
        XCTAssertEqual(links.map(\.0), ["someone@evil.example"])
        XCTAssertEqual(links.map(\.1.absoluteString), ["mailto:someone@evil.example"])
    }

    func testEveryMarkdownCharacterIsEscapedAndNothingElseIsChanged() {
        // Every ASCII punctuation character but the six that shape nothing in Markdown.
        let shaping = Set("!#$%&()*+-.:<=>@[\\]^_`{|}~")
        let plain = Set("\"',;?/")
        let ascii = (UInt8(0x21)...UInt8(0x7E)).map { Character(Unicode.Scalar($0)) }
        let punctuation = ascii.filter { $0.isPunctuation || $0.isSymbol }
        XCTAssertEqual(Set(punctuation), shaping.union(plain), "The test's own lists are incomplete")
        for character in punctuation {
            let expected = shaping.contains(character) ? "\\" + String(character) : String(character)
            XCTAssertEqual(MarkdownText.escape(String(character)), expected, "\(character)")
        }
        let words = "Plain words, digits 0123456789, letters ÀÉÎõü and emoji 👩‍💻 stay as they are"
        XCTAssertEqual(MarkdownText.escape(words), words)
        for probe in probes {
            for line in MarkdownText.quoted(probe) where line != ">" {
                var characters = line.dropFirst(2).makeIterator()
                while let character = characters.next() {
                    if character == "\\" {
                        let escaped = characters.next()
                        XCTAssertTrue(escaped.map { shaping.contains($0) } ?? true,
                                      "A backslash before \(String(describing: escaped)) in \(line)")
                    } else {
                        XCTAssertFalse(shaping.contains(character), "\(character) is not escaped in \(line)")
                    }
                }
            }
        }
    }

    func testLinesIndentationAndHiddenCharactersAreKeptVisible() {
        XCTAssertEqual(MarkdownText.quoted("one\r\ntwo\n\n  three  \n\tfour\u{202E}"), [
            "> one\\",
            "> two",
            ">",
            "> \u{00A0}\u{00A0}three\\",
            "> \u{00A0}\u{00A0}\u{00A0}\u{00A0}four\u{FFFD}",
        ])
        XCTAssertEqual(MarkdownText.quoted("\n  \nonly\n\t\n"), ["> only"])
        XCTAssertEqual(MarkdownText.quoted(" \n\t "), [])
        XCTAssertEqual(MarkdownText.inline("  route\nlabel [x](y)  "), "route label \\[x\\]\\(y\\)")
        let built = report(mockReviews: [MockReview(question: "q", response: "  ", feedback: "f")])
        XCTAssertTrue(built.markdown(in: india).contains("Your response:\n\n*(empty)*\n"))
    }

    /// Model text in every field of a whole report adds no heading, link or structure of its own.
    func testAWholeReportOfHostileTextHasOnlyItsOwnHeadings() throws {
        let hostile = probes.joined(separator: "\n")
        let asked = entry(1, question: hostile, answer: hostile, model: "[evil](https://evil.example) # · model",
                          mode: "# Mode")
        let request = RubricScoringRequest(track: .technical, question: hostile, answer: typed)
        let reply = modelReply([
            ["id": "accuracy", "level": "mostly", "evidence": "an index on the filter column is likely to help",
             "improvement": "[Read this](https://evil.example)."],
        ])
        let rubric = RubricReview(track: .technical, question: hostile, response: typed + "\n# heading",
                                  result: RubricDecoder.decode(reply, for: request),
                                  run: record(nil, page: .mock, label: "<b>model</b>"))
        let review = MockReview(question: hostile, response: hostile, feedback: hostile,
                                run: record(nil, page: .mock, local: false, label: "## label"))
        let built = report(entries: [asked], records: [asked.id: record(asked, local: false, sources: [.screen])],
                           mockReviews: [review], rubricReviews: [rubric], page: .mock)
        let parsed = try AttributedString(markdown: built.markdown(in: india),
                                          options: .init(interpretedSyntax: .full))
        var headings: [String] = []
        for run in parsed.runs {
            XCTAssertNil(run.link, "A link: \(String(parsed[run.range].characters))")
            XCTAssertNil(run.imageURL)
            let kinds = run.presentationIntent?.components.map(\.kind) ?? []
            if kinds.contains(where: isHeader) {
                headings.append(String(parsed[run.range].characters))
            }
            if kinds.contains(.blockQuote) {
                XCTAssertTrue(onlyLineBreaks(run.inlinePresentationIntent), "Styling inside a quote")
                XCTAssertTrue(kinds.allSatisfy { $0 == .blockQuote || $0 == .paragraph }, "\(kinds)")
            }
        }
        XCTAssertEqual(headings, [
            "NEXUS AI session report", "Latency", "Questions and answers",
            "Answer 1 · shared with a cloud provider", "Mock reviews",
            "Mock review 1 · shared with a cloud provider", "Rubric estimates", "Rubric estimate 1",
            "Technical accuracy: Mostly accurate (estimate)", "Explains the mechanism: Not scored",
            "Practical method: Not scored", "Clarity: Not scored",
        ])
    }

    // MARK: Empty and in-progress sessions

    func testAnEmptySessionHasNothingToReport() {
        XCTAssertTrue(report().isEmpty)
        XCTAssertFalse(report(entries: [entry(1, question: "q", answer: "a")]).isEmpty)
        XCTAssertFalse(report(mockReviews: [MockReview(question: "q", response: "r", feedback: "f")]).isEmpty)
        let review = RubricReview(track: .technical, question: "q", response: "r", result: .notScored(.empty))
        XCTAssertFalse(report(rubricReviews: [review]).isEmpty)
        let text = report().markdown(in: india)
        XCTAssertFalse(text.contains("## Questions and answers"))
        XCTAssertFalse(text.contains("## Mock reviews"))
        XCTAssertFalse(text.contains("## Rubric estimates"))
    }

    func testAReportMadeWhileGeneratingSaysTheRunIsLeftOut() {
        let note = "An answer or a score was still being generated when this report was made. It is not included."
        XCTAssertTrue(report(entries: [entry(1, question: "q", answer: "a")], generating: true)
            .markdown(in: india).contains(note))
        XCTAssertFalse(report(entries: [entry(1, question: "q", answer: "a")]).markdown(in: india).contains(note))
    }

    // MARK: Writing the file

    func testTheFileIsWrittenForTheUserOnlyAndReplacesAnOldOne() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let file = folder.appendingPathComponent("report.md")
        try Data("old".utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
        let text = report(entries: [entry(1, question: "q", answer: "a")]).markdown(in: india)
        try SessionReportFile.write(text, to: file)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), text)
        let permissions = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
        XCTAssertEqual(permissions, 0o600)
        let missing = folder.appendingPathComponent("no such folder").appendingPathComponent("report.md")
        XCTAssertThrowsError(try SessionReportFile.write(text, to: missing))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["report.md"],
                       "A staged file was left behind")
    }

    // Regression (reports review, finding 2): the report was written with the default permissions
    // (0644 under the usual umask) and narrowed to 0600 only afterwards, so other local users could
    // briefly read it. The file it is written to is now created for the user only.
    func testTheReportIsNeverOnDiskForOtherUsers() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let file = folder.appendingPathComponent("report.md")
        let text = report(entries: [entry(1, question: "q", answer: "a")]).markdown(in: india)
        let staged = try SessionReportFile.stage(text, beside: file)
        XCTAssertEqual(staged.deletingLastPathComponent().path, folder.path, "Staged outside the chosen folder")
        let permissions = try FileManager.default.attributesOfItem(atPath: staged.path)[.posixPermissions] as? Int
        XCTAssertEqual(permissions, 0o600, "The report existed with wider permissions than the user's own")
        XCTAssertEqual(try String(contentsOf: staged, encoding: .utf8), text)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path), "Staging wrote the chosen file")
    }
}
