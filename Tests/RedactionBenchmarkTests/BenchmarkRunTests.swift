// Copyright (c) 2026 Vineet Bhatt
// The redaction benchmark's run on the app's own redaction (harness step 5; PROTOCOL.md, "What is measured", "The
// harness and the regression gate" and "Reporting"). This is the benchmark itself, not a unit test, and nothing in it
// is mocked: it generates the development corpus of corpus version 1, scores it on the four paths through RealPaths,
// prints each path's report and failure list and its own runtime, and runs the regression gate on the text and prompt
// paths. The screen-to-prompt path is reported only, never gated.
//
// With NEXUS_GATE_WRITE=1 it writes benchmarks/redaction/gate-baseline.txt instead of comparing with it: the current
// records when there is no baseline yet, otherwise Gate.updatedBaseline, which refuses any unapproved regression. It
// writes no other file.
//
// Privacy (harness step 4's rule): what it prints, its failure messages and the baseline it writes hold IDs,
// categories, rows, shapes, outcomes and counts only. Before printing or writing anything, it checks all of that
// against the corpus's item texts, span texts and redactor outputs, and if any is found it prints and writes nothing
// and fails with document indices only.

import Foundation
import XCTest

final class BenchmarkRunTests: XCTestCase {
    private typealias T = TemplateTestSupport

    /// Corpus version 1 (PROTOCOL.md, "Corpus version 1, 2026-12-16"; CorpusVersionTests pins the same hash).
    static let corpusVersion = 1
    static let versionOneHash = "4ba386dc851cefe537566ff3e7f1ff4b9b0482e3fdcbd77fd0e50b79f1e5e8bb"

    static let baselinePath = "benchmarks/redaction/gate-baseline.txt"
    static let approvalsPath = "benchmarks/redaction/gate-approvals.txt"
    static let writeVariable = "NEXUS_GATE_WRITE"

    func testTheDevelopmentCorpusIsCorpusVersionOne() throws {
        let development = try DevelopmentCorpus.shared.get()
        XCTAssertEqual(development.errorCount, 0, "the development corpus has generation errors")
        XCTAssertEqual(development.hash, Self.versionOneHash, "the development corpus is not corpus version 1")
    }

    func testTheRealPathsAreScoredReportedAndGated() throws {
        let clock = ContinuousClock()
        let testStart = clock.now
        let development = try DevelopmentCorpus.shared.get()
        guard let corpus = development.corpus, development.hash == Self.versionOneHash else {
            XCTFail("the development corpus is not corpus version 1; nothing is scored")
            return
        }
        var runs: [PathRun] = []
        for path in HarnessPath.allCases {
            runs.append(PathRun(corpus: corpus, path: path, clock: clock))
        }
        // Everything to print, the gate's verdict and the file to write are made first and checked for generated
        // text before any of it is printed or written.
        let reportStart = clock.now
        let rows = corpus.items.map { (category: $0.corpusItem.category, text: $0.corpusItem.text) }
        let cardLike: Report.CardLikeFigures = (CardLike.corpusShare(rows), CardLike.exactShareCount())
        var blocks: [String] = []
        for run in runs {
            let report = Report.markdown(path: run.path, items: run.items, corpusHash: corpus.hash, cardLike: cardLike)
            let failures = FailureList.lines(run.items, templates: development.templates)
            var block = ["BENCHMARK-REPORT-BEGIN \(run.path.name)", report + "BENCHMARK-REPORT-END \(run.path.name)"]
            block.append("BENCHMARK-FAILURES-BEGIN \(run.path.name)")
            block += failures
            block.append("BENCHMARK-FAILURES-END \(run.path.name)")
            blocks.append(block.joined(separator: "\n"))
        }
        let gateStart = clock.now
        let gate = try gateOutcome(corpus: corpus, runs: runs)
        let gateEnd = clock.now
        var runtime = [
            "BENCHMARK-RUNTIME corpus generation \(formatted(development.seconds)) s, "
                + "\(corpus.items.count) items (fixture included)"
        ]
        for run in runs {
            runtime.append("BENCHMARK-RUNTIME \(run.path.name) redaction \(formatted(run.redactionSeconds)) s, "
                + "scoring \(formatted(run.scoringSeconds)) s, \(run.items.count) items")
        }
        runtime.append("BENCHMARK-RUNTIME reports and failure lists "
            + "\(formatted(Self.elapsed(gateStart - reportStart))) s")
        runtime.append("BENCHMARK-RUNTIME gate \(formatted(Self.elapsed(gateEnd - gateStart))) s")
        var documents = blocks + [runtime.joined(separator: "\n"), gate.printed]
        if let message = gate.failure {
            documents.append(message)
        }
        if let file = gate.file {
            documents.append(file)
        }
        let check = GeneratedTextCheck.run(
            documents: documents,
            items: corpus.items,
            templates: development.templates,
            outputs: runs.map(\.outputs)
        )
        guard check.findings.isEmpty else {
            XCTFail("the run's output holds generated text; nothing was printed or written:\n"
                + check.findings.joined(separator: "\n"))
            return
        }
        let controlStart = clock.now
        try assertTheCheckFindsGeneratedText(corpus: corpus, templates: development.templates)
        try assertTheCheckFindsAPrintedWordValue(corpus: corpus, templates: development.templates)
        // These lines, the write line and the total are added after the check; they hold fixed words and numbers
        // only.
        runtime.append("BENCHMARK-RUNTIME privacy check \(formatted(Self.elapsed(controlStart - gateEnd))) s, "
            + "its controls \(formatted(Self.elapsed(clock.now - controlStart))) s")
        for block in blocks {
            print(block)
        }
        print(runtime.joined(separator: "\n"))
        print(check.summary)
        print(gate.printed)
        if let message = gate.failure {
            XCTFail(message)
            return
        }
        if let file = gate.file {
            let url = T.repositoryRoot.appendingPathComponent(Self.baselinePath)
            try Data(file.utf8).write(to: url, options: .atomic)
            let written = try GateBaseline.parse(String(contentsOf: url, encoding: .utf8))
            let again = Gate.compare(baseline: written, current: gate.current, approvals: [])
            XCTAssertTrue(again.passes && again.entries.isEmpty, "the written baseline does not read back as the run")
            print("BENCHMARK-GATE-WRITE wrote \(Self.baselinePath): " + recordCounts(gate.current))
        }
        print("BENCHMARK-RUNTIME test total \(formatted(Self.elapsed(clock.now - testStart))) s")
        fflush(stdout)
    }

    /// Control for the privacy check, on documents that are never printed: a token item's whole text is found, and so
    /// is its span's text without its first scalar, by its runs.
    private func assertTheCheckFindsGeneratedText(corpus: HarnessCorpus, templates: [Template]) throws {
        let index = try XCTUnwrap(corpus.items.firstIndex { entry in
            let isToken = entry.corpusItem.category.hasPrefix("TOK-")
            return isToken && entry.corpusItem.spans.contains { $0.end - $0.start > GeneratedTextCheck.length }
        })
        let item = corpus.items[index].corpusItem
        let span = try XCTUnwrap(item.spans.first { $0.end - $0.start > GeneratedTextCheck.length })
        let scalars = Array(item.text.unicodeScalars)
        let shortened = String(String.UnicodeScalarView(scalars[(span.start + 1)..<span.end]))
        let control = GeneratedTextCheck.run(
            documents: [item.text, shortened],
            items: [corpus.items[index]],
            templates: templates,
            outputs: []
        )
        XCTAssertTrue(control.findings.contains("document 0 holds the item text of corpus item 0"),
                      "control: the check finds an item's text")
        XCTAssertTrue(control.findings.contains("document 1 holds the run of a span of corpus item 0"),
                      "control: the check finds part of a span")
    }

    /// Control for the positional exemption, on documents that are never printed. It takes a W-drawn span (a word of
    /// the public word list) that has a run inside a real template ID. The span's text is found when a document prints
    /// it on its own, and when a document prints it inside a made-up template ID, which is no template's ID; a
    /// failure-list line that prints the real template ID as its template-ID field is public, its run included.
    private func assertTheCheckFindsAPrintedWordValue(corpus: HarnessCorpus, templates: [Template]) throws {
        let length = GeneratedTextCheck.length
        var templateByID: [ScalarString: Template] = [:]
        var templateByWindow: [[UInt32]: Template] = [:]
        for template in templates {
            templateByID[ScalarString(template.id)] = template
            let id = template.id.unicodeScalars.map(\.value)
            guard id.count >= length else {
                continue
            }
            for start in 0...(id.count - length) where templateByWindow[Array(id[start..<start + length])] == nil {
                templateByWindow[Array(id[start..<start + length])] = template
            }
        }
        let categories: Set<ScalarString> = ["ASSIGN-STRONG-WORD", "GAP-WEAK-PLAINWORD"]
        var found: (index: Int, span: GeneratedSpan, holder: Template)?
        search: for (index, entry) in corpus.items.enumerated() {
            guard categories.contains(ScalarString(entry.corpusItem.category)),
                  let template = templateByID[ScalarString(entry.templateID)] else {
                continue
            }
            let templateSpans = template.item.spans
            let scalars = entry.corpusItem.text.unicodeScalars.map(\.value)
            for (spanIndex, span) in entry.corpusItem.spans.enumerated() {
                guard spanIndex < templateSpans.count, Self.isOneWord(templateSpans[spanIndex]),
                      span.end - span.start >= length else {
                    continue
                }
                for start in span.start...(span.end - length) {
                    if let holder = templateByWindow[Array(scalars[start..<start + length])] {
                        found = (index, span, holder)
                        break search
                    }
                }
            }
        }
        let (index, span, holder) = try XCTUnwrap(found, "control: a W-drawn span has a run inside a template ID")
        let item = corpus.items[index].corpusItem
        let scalars = Array(item.text.unicodeScalars)
        let word = String(String.UnicodeScalarView(scalars[span.start..<span.end]))
        XCTAssertTrue(WordList.words.contains(word), "control: the span's text is a word of the public word list")
        let madeUpLine = item.category + " " + item.category + "/control-" + word + " 1/6"
        let fieldLine = holder.category + " " + holder.id + " 1/6"
        let control = GeneratedTextCheck.run(
            documents: ["control " + word, madeUpLine, fieldLine],
            items: [corpus.items[index]],
            templates: templates,
            outputs: []
        )
        XCTAssertTrue(control.findings.contains("document 0 holds the span text of corpus item 0"),
                      "control: the check finds a W value printed on its own")
        XCTAssertTrue(control.findings.contains("document 1 holds the span text of corpus item 0"),
                      "control: the check finds a W value inside a made-up template ID")
        XCTAssertFalse(control.findings.contains { $0.hasPrefix("document 2 ") },
                       "control: a run inside a printed template-ID field is public")
        let fieldOnly = GeneratedTextCheck.run(
            documents: [fieldLine],
            items: [corpus.items[index]],
            templates: templates,
            outputs: []
        )
        XCTAssertTrue(fieldOnly.findings.isEmpty && fieldOnly.printedFieldMatches > 0,
                      "control: the run inside the printed template-ID field is matched and counted as public")
    }

    /// True for a span that is one W placeholder and nothing else.
    private static func isOneWord(_ span: ItemSpan) -> Bool {
        guard span.segments.count == 1, case .value(let placeholder) = span.segments[0] else {
            return false
        }
        guard case .characters(.word, _, _) = placeholder.valueClass else {
            return false
        }
        return true
    }

    // MARK: - The gate

    private struct GateOutcome {
        let current: GateBaseline
        /// The lines to print between BENCHMARK-GATE-BEGIN and BENCHMARK-GATE-END.
        let printed: String
        /// The message the test fails with, if it fails.
        let failure: String?
        /// The baseline file to write, in write mode.
        let file: String?
    }

    /// The gate's verdict on the run, made before anything is printed or written.
    private func gateOutcome(corpus: HarnessCorpus, runs: [PathRun]) throws -> GateOutcome {
        let gated = runs.filter(\.path.isGated).map { (path: $0.path, items: $0.items) }
        let current = GateBaseline.make(corpusVersion: Self.corpusVersion, corpusHash: corpus.hash, scored: gated)
        let writeMode = ProcessInfo.processInfo.environment[Self.writeVariable] == "1"
        let baselineURL = T.repositoryRoot.appendingPathComponent(Self.baselinePath)
        let approvalsURL = T.repositoryRoot.appendingPathComponent(Self.approvalsPath)
        var printed = ["BENCHMARK-GATE-BEGIN", "Mode: " + (writeMode ? "write" : "compare") + "."]
        func outcome(failure: String?, file: String?) -> GateOutcome {
            printed.append("BENCHMARK-GATE-END")
            return GateOutcome(current: current, printed: printed.joined(separator: "\n"), failure: failure, file: file)
        }
        guard FileManager.default.fileExists(atPath: approvalsURL.path) else {
            return outcome(failure: "the approvals file \(Self.approvalsPath) is missing", file: nil)
        }
        let approvals: [GateApproval]
        do {
            approvals = try GateApprovals.parse(String(contentsOf: approvalsURL, encoding: .utf8))
        } catch {
            return outcome(failure: "\(Self.approvalsPath): \(error)", file: nil)
        }
        printed.append("Approvals read: \(approvals.count).")
        guard FileManager.default.fileExists(atPath: baselineURL.path) else {
            if writeMode {
                printed.append("No baseline exists: the current records are the first baseline.")
                return outcome(failure: nil, file: GateBaseline.render(current))
            }
            let instruction = "the baseline \(Self.baselinePath) is missing; run the benchmark once in write mode: "
                + "\(Self.writeVariable)=1 bash scripts/swift.sh test --filter BenchmarkRunTests"
            return outcome(failure: instruction, file: nil)
        }
        let baseline: GateBaseline
        do {
            baseline = try GateBaseline.parse(String(contentsOf: baselineURL, encoding: .utf8))
        } catch {
            return outcome(failure: "\(Self.baselinePath): \(error)", file: nil)
        }
        let result = Gate.compare(baseline: baseline, current: current, approvals: approvals)
        printed.append("Baseline: " + recordCounts(baseline) + ".")
        printed.append(result.summary)
        if let message = result.failureMessage {
            return outcome(failure: message, file: nil)
        }
        guard writeMode else {
            printed.append("The gate passes.")
            return outcome(failure: nil, file: nil)
        }
        do {
            let file = try Gate.updatedBaseline(baseline: baseline, current: current, approvals: approvals)
            printed.append("The gate passes; the baseline is rewritten from the current records.")
            return outcome(failure: nil, file: file)
        } catch {
            return outcome(failure: "\(error)", file: nil)
        }
    }

    private func recordCounts(_ baseline: GateBaseline) -> String {
        let counts = baseline.paths.map { pathRecords -> String in
            var byKind: [String] = []
            for kind in GateRecord.Kind.allCases {
                let count = pathRecords.records.filter { $0.kind == kind }.count
                byKind.append("\(kind.rawValue) \(count)")
            }
            return "\(pathRecords.path.name) \(pathRecords.records.count) records ("
                + byKind.joined(separator: ", ") + ")"
        }
        return "corpus \(baseline.corpusVersion), " + counts.joined(separator: "; ")
    }

    // MARK: - Time

    private func formatted(_ seconds: Double) -> String {
        String(format: "%.2f", seconds)
    }

    /// A duration in seconds.
    fileprivate static func elapsed(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

/// The development corpus of the shipped templates and fixture with the development seed, generated once per test
/// process.
private struct DevelopmentCorpus {
    static let shared = Result { try DevelopmentCorpus() }

    let templates: [Template]
    let errorCount: Int
    let hash: String?
    /// Nil when the templates, the fixture or the generation reported an error: such a corpus is never scored.
    let corpus: HarnessCorpus?
    let seconds: Double

    private init() throws {
        let clock = ContinuousClock()
        let start = clock.now
        let root = TemplateTestSupport.repositoryRoot
        let templatesURL = root.appendingPathComponent("benchmarks/redaction/dev-templates.jsonl")
        let file = TemplateFile.read(try Data(contentsOf: templatesURL), split: .development)
        let fixture = Fixture.read(try Data(contentsOf: root.appendingPathComponent(Fixture.relativePath)))
        let generated = CorpusGenerator.generate(
            file,
            split: .development,
            seed: CorpusGenerator.developmentSeed,
            development: [],
            fixture: fixture
        )
        templates = file.templates
        errorCount = file.errors.count + fixture.errors.count + generated.errors.count
        hash = generated.hash
        if errorCount == 0 && generated.hash != nil {
            corpus = HarnessCorpus(generated: generated, templates: file.templates, fixtureLines: fixture.lines)
        } else {
            corpus = nil
        }
        seconds = BenchmarkRunTests.elapsed(clock.now - start)
    }
}

/// One path's run: every item through the path's real redactor once, then scored.
private struct PathRun {
    let path: HarnessPath
    let items: [ScoredItem]
    /// The redactor's output for each corpus item, in corpus order: checked against what the run prints, never
    /// printed itself.
    let outputs: [String]
    let redactionSeconds: Double
    let scoringSeconds: Double

    init(corpus: HarnessCorpus, path: HarnessPath, clock: ContinuousClock) {
        let redactor = RealPaths.redactor(for: path)
        let redactionStart = clock.now
        let outputs = corpus.items.map { redactor($0.corpusItem.text) }
        let scoringStart = clock.now
        // The scoring asks for each item's output in corpus order; it gets the output recorded above.
        var next = 0
        let items = Harness.score(corpus, path: path) { text in
            let entry = corpus.items[next]
            precondition(entry.corpusItem.text.unicodeScalars.elementsEqual(text.unicodeScalars),
                         "the scoring asked for items out of corpus order")
            next += 1
            return outputs[next - 1]
        }
        let end = clock.now
        self.path = path
        self.items = items
        self.outputs = outputs
        redactionSeconds = BenchmarkRunTests.elapsed(scoringStart - redactionStart)
        scoringSeconds = BenchmarkRunTests.elapsed(end - scoringStart)
    }
}

/// The check that nothing the run prints or writes holds generated text. Forbidden are every item text, span text
/// and redactor output of 8 or more scalars, and every run of 8 scalars of a span of 8 or more scalars. Two kinds of
/// match are public by construction, counted and not forbidden:
/// - a text or run that lies inside its template's literal text, a CHOICE option or a placeholder argument (an email
///   domain, say), all of which the shapes print, wherever it is printed;
/// - an occurrence whose scalars lie entirely inside a template ID or a shape that the document prints at that place
///   as a field (`PrintedFields`). Only that occurrence is public: the same text anywhere else, a W or WORDS value
///   printed on its own or inside other text included, is a finding.
///
/// The second, positional rule was settled after the first run. The first run exempted any text inside a word of the
/// generator's public word list wherever it was printed, an exemption added after the run's first real output; since
/// a W value is one word of that list, a printed W value could never be found. A whole-word rule tried next (public
/// only where a printed template ID or shape holds the whole word) flagged runs of W values that the failure lists
/// print inside other words of real template IDs, such as `constructor`. The positional rule replaced both, and the
/// second control checks it in both directions.
///
/// Shorter texts are counted, not checked: a short value such as a 3-digit code is found in any count, and the
/// structure of the printed lines (IDs, shapes and counts, checked on the test corpus by FailureListTests and
/// GateTests) is the guard for them.
private enum GeneratedTextCheck {
    static let length = 8

    struct Result {
        let findings: [String]
        let summary: String
        /// Matched texts public as template text.
        let templateTextMatches: Int
        /// Matched texts whose every occurrence lies inside a template ID or shape printed as a field.
        let printedFieldMatches: Int
    }

    /// Checks `documents` against the items' texts, their spans' texts and runs, and `outputs[p][i]`, the output of
    /// `items[i]` on path p. Only a text whose first 8 scalars occur in a document is searched for in full, so the
    /// spans' runs are hashed in place and never copied unless one matches. The IDs and shapes of `templates` are the
    /// ones a document may print as fields.
    static func run(
        documents: [String],
        items: [HarnessCorpus.Item],
        templates: [Template],
        outputs: [[String]]
    ) -> Result {
        var state = State(documents: documents, printedFields: PrintedFields(templates: templates))
        var templateByID: [ScalarString: Template] = [:]
        for template in templates {
            templateByID[ScalarString(template.id)] = template
        }
        var piecesByItem: [[[UInt32]]] = []
        var spanRuns = 0
        for (index, entry) in items.enumerated() {
            let item = entry.corpusItem
            let scalars = item.text.unicodeScalars.map(\.value)
            let pieces = templateByID[ScalarString(entry.templateID)].map(publicPieces) ?? []
            piecesByItem.append(pieces)
            state.check(scalars[...], "item text", index, pieces)
            for span in item.spans {
                let spanScalars = scalars[span.start..<span.end]
                state.check(spanScalars, "span text", index, pieces)
                guard spanScalars.count >= length else {
                    continue
                }
                for start in span.start...(span.end - length) {
                    spanRuns += 1
                    state.check(scalars[start..<start + length], "run of a span", index, pieces)
                }
            }
        }
        for (pathIndex, pathOutputs) in outputs.enumerated() {
            for (index, output) in pathOutputs.enumerated() {
                let scalars = output.unicodeScalars.map(\.value)
                state.check(scalars[...], "output on path \(pathIndex)", index, piecesByItem[index])
            }
        }
        state.finish()
        let summary = "BENCHMARK-PRIVACY \(documents.count) documents checked against \(state.texts) texts "
            + "and \(spanRuns) span runs; \(state.skipped) texts shorter than \(length) scalars not checked; "
            + "\(state.candidateCount) candidates searched in full; "
            + "\(state.templateTextMatches + state.printedFieldMatches) matches are public text "
            + "(\(state.templateTextMatches) template text, \(state.printedFieldMatches) only inside a template ID or "
            + "shape printed as a field); findings \(state.findings.count)"
        return Result(
            findings: state.findings,
            summary: summary,
            templateTextMatches: state.templateTextMatches,
            printedFieldMatches: state.printedFieldMatches
        )
    }

    /// The template IDs and shapes a document prints as fields, looked up on the line that holds a match. Fields are
    /// space-separated. A template-ID field is a whole field that is a template's ID, or the template-ID part of an
    /// item ID, a template's ID then `#` and a number (the gate's and the baseline's lines). A shape field is the
    /// shape of a failure-list line `<category> <row|-> <template ID> <shape> <masked>/<partly>/<exposed>`, when it is
    /// one of the shapes of that line's template. The report prints no template ID.
    private struct PrintedFields {
        private static let space: UInt32 = 0x20
        private static let newline: UInt32 = 0x0A
        private static let hash: UInt32 = 0x23
        private static let slash: UInt32 = 0x2F
        private static let rows: Set<[UInt32]> = Set(
            [TemplateRow.bare.rawValue, TemplateRow.assigned.rawValue, "-"].map { $0.unicodeScalars.map(\.value) }
        )

        private let templateByID: [[UInt32]: Template]

        init(templates: [Template]) {
            var templateByID: [[UInt32]: Template] = [:]
            for template in templates {
                templateByID[template.id.unicodeScalars.map(\.value)] = template
            }
            self.templateByID = templateByID
        }

        /// True when the `count` scalars at `start` in `document` lie inside a template-ID field or a shape field of
        /// their line.
        func covers(_ document: [UInt32], start: Int, count: Int) -> Bool {
            let end = start + count
            var lineStart = start
            while lineStart > 0 && document[lineStart - 1] != Self.newline {
                lineStart -= 1
            }
            var lineEnd = start
            while lineEnd < document.count && document[lineEnd] != Self.newline {
                lineEnd += 1
            }
            guard end <= lineEnd else {
                return false
            }
            let fields = Self.fields(document, lineStart..<lineEnd)
            for field in fields where field.lowerBound <= start && end <= field.upperBound {
                if let id = idPart(document, field), id.lowerBound <= start && end <= id.upperBound {
                    return true
                }
            }
            if let shape = shapeField(document, fields), shape.lowerBound <= start && end <= shape.upperBound {
                return true
            }
            return false
        }

        /// The field itself when it is a template's ID; its part before `#` when it is an item ID.
        private func idPart(_ document: [UInt32], _ field: Range<Int>) -> Range<Int>? {
            if templateByID[Array(document[field])] != nil {
                return field
            }
            guard let mark = document[field].lastIndex(of: Self.hash) else {
                return nil
            }
            let number = document[(mark + 1)..<field.upperBound]
            guard !number.isEmpty, number.allSatisfy(Self.isDigit) else {
                return nil
            }
            return templateByID[Array(document[field.lowerBound..<mark])] != nil ? field.lowerBound..<mark : nil
        }

        /// The shape field of a failure-list span line, when it is a shape of the line's template.
        private func shapeField(_ document: [UInt32], _ fields: [Range<Int>]) -> Range<Int>? {
            guard fields.count >= 5, let last = fields.last, Self.isOutcomeCounts(document[last]),
                  Self.rows.contains(Array(document[fields[1]])),
                  let template = templateByID[Array(document[fields[2]])] else {
                return nil
            }
            let shape = fields[3].lowerBound..<(last.lowerBound - 1)
            let printed = document[shape]
            for span in template.item.spans where Shape.of(span).unicodeScalars.map(\.value).elementsEqual(printed) {
                return shape
            }
            return nil
        }

        /// The line's fields, split at every space, so a shape that holds spaces spans several.
        private static func fields(_ document: [UInt32], _ line: Range<Int>) -> [Range<Int>] {
            var result: [Range<Int>] = []
            var fieldStart = line.lowerBound
            for offset in line where document[offset] == space {
                result.append(fieldStart..<offset)
                fieldStart = offset + 1
            }
            result.append(fieldStart..<line.upperBound)
            return result
        }

        /// `<masked>/<partly>/<exposed>`: three numbers.
        private static func isOutcomeCounts(_ field: ArraySlice<UInt32>) -> Bool {
            let parts = field.split(separator: slash, omittingEmptySubsequences: false)
            return parts.count == 3 && parts.allSatisfy { !$0.isEmpty && $0.allSatisfy(isDigit) }
        }

        private static func isDigit(_ scalar: UInt32) -> Bool {
            (0x30...0x39).contains(scalar)
        }
    }

    /// The documents, their 8-scalar windows' hashes, and what the check has found. A text whose first window's hash
    /// occurs in a document is kept as a candidate; `finish` then finds where those hashes occur, in one pass over the
    /// documents, and confirms each candidate there.
    private struct State {
        /// A text whose first window's hash occurs in some document.
        private struct Candidate {
            let needle: [UInt32]
            let first: UInt64
            let kind: String
            let index: Int
            let pieces: [[UInt32]]
        }

        private let documents: [[UInt32]]
        /// Each document's window hashes, by start offset.
        private let windowHashes: [[UInt64]]
        private let printedFields: PrintedFields
        private var windows = Set<UInt64>()
        private var candidates: [Candidate] = []
        private(set) var findings: [String] = []
        private(set) var texts = 0
        private(set) var skipped = 0
        /// Matched texts that lie inside their template's public text.
        private(set) var templateTextMatches = 0
        /// Matched texts whose every occurrence lies inside a template ID or shape printed as a field.
        private(set) var printedFieldMatches = 0

        init(documents: [String], printedFields: PrintedFields) {
            let length = GeneratedTextCheck.length
            self.printedFields = printedFields
            self.documents = documents.map { $0.unicodeScalars.map(\.value) }
            windowHashes = self.documents.map { scalars in
                guard scalars.count >= length else {
                    return []
                }
                return (0...(scalars.count - length)).map { GeneratedTextCheck.hash(scalars[$0..<$0 + length]) }
            }
            for hashes in windowHashes {
                windows.formUnion(hashes)
            }
        }

        var candidateCount: Int {
            candidates.count
        }

        /// Counts `text` and keeps it as a candidate when its first window's hash occurs in a document.
        mutating func check(_ text: ArraySlice<UInt32>, _ kind: String, _ index: Int, _ pieces: [[UInt32]]) {
            let length = GeneratedTextCheck.length
            let isRun = kind == "run of a span"
            guard text.count >= length else {
                if !isRun {
                    skipped += 1
                }
                return
            }
            if !isRun {
                texts += 1
            }
            let first = GeneratedTextCheck.hash(text.prefix(length))
            guard windows.contains(first) else {
                return
            }
            candidates.append(Candidate(needle: Array(text), first: first, kind: kind, index: index, pieces: pieces))
        }

        /// Confirms the candidates: a finding for each document that holds one, unless the text is public. Template
        /// text is public wherever it is printed; any other text only at each occurrence that `printedFields` covers.
        mutating func finish() {
            let wanted = Set(candidates.map(\.first))
            var positions: [UInt64: [(document: Int, offset: Int)]] = [:]
            for (document, hashes) in windowHashes.enumerated() {
                for (offset, hash) in hashes.enumerated() where wanted.contains(hash) {
                    positions[hash, default: []].append((document, offset))
                }
            }
            for candidate in candidates {
                let needle = candidate.needle
                var matched = false
                var isTemplateText = false
                var holding: [Int] = []
                for position in positions[candidate.first] ?? [] where !holding.contains(position.document) {
                    let document = documents[position.document]
                    let end = position.offset + needle.count
                    guard end <= document.count && document[position.offset..<end].elementsEqual(needle) else {
                        continue
                    }
                    if !matched {
                        matched = true
                        isTemplateText = candidate.pieces.contains { GeneratedTextCheck.contains($0, needle) }
                    }
                    if isTemplateText {
                        break
                    }
                    if !printedFields.covers(document, start: position.offset, count: needle.count) {
                        holding.append(position.document)
                    }
                }
                guard matched else {
                    continue
                }
                if isTemplateText {
                    templateTextMatches += 1
                    continue
                }
                guard !holding.isEmpty else {
                    printedFieldMatches += 1
                    continue
                }
                for document in holding {
                    let what = "the \(candidate.kind) of corpus item \(candidate.index)"
                    findings.append("document \(document) holds " + what)
                }
            }
        }
    }

    /// The template's public text: every literal piece, in context or in a span, every CHOICE option, and every
    /// placeholder argument, the CAT tags included.
    private static func publicPieces(_ template: Template) -> [[UInt32]] {
        var segments: [ItemSegment] = []
        var pieces: [[UInt32]] = []
        for part in template.item.parts {
            switch part {
            case .context(let segment):
                segments.append(segment)
            case .span(let span):
                if let tag = span.tag {
                    pieces.append(tag.unicodeScalars.map(\.value))
                }
                segments += span.segments
            }
        }
        for segment in segments {
            switch segment {
            case .text(let text):
                pieces.append(text.unicodeScalars.map(\.value))
            case .value(let placeholder):
                if case .choice(let options) = placeholder.valueClass {
                    pieces += options.map { $0.unicodeScalars.map(\.value) }
                } else {
                    pieces += placeholder.arguments.map { $0.unicodeScalars.map(\.value) }
                }
            }
        }
        return pieces
    }

    /// FNV-1a over the scalar values.
    static func hash(_ scalars: ArraySlice<UInt32>) -> UInt64 {
        var value: UInt64 = 0xcbf2_9ce4_8422_2325
        for scalar in scalars {
            value = (value ^ UInt64(scalar)) &* 0x0000_0100_0000_01b3
        }
        return value
    }

    static func contains(_ haystack: [UInt32], _ needle: [UInt32]) -> Bool {
        guard !needle.isEmpty, needle.count <= haystack.count else {
            return needle.isEmpty
        }
        for start in 0...(haystack.count - needle.count) where haystack[start] == needle[0] {
            if haystack[start..<start + needle.count].elementsEqual(needle) {
                return true
            }
        }
        return false
    }
}
