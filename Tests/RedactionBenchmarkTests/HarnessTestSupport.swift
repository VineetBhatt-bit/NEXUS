// Copyright (c) 2026 Vineet Bhatt
// Shared fixtures for the harness's report and gate tests (harness step 4). Mocked: fake redactors, not the app's.
// No redaction module is linked; the redactors here are closures that mask, cut or alter chosen spans and items.
// The corpus is real: the real generator makes it from the small test templates below, so every secret-looking
// value is drawn at run time and none is written in this file.

import Foundation
import XCTest

/// What a fake redactor does to one item.
enum FakeEdit: Equatable {
    /// Replace the span's scalars with the mask string.
    case mask(span: Int)
    /// Keep the span's first 4 scalars and replace the rest with the mask string.
    case keepFirstFour(span: Int)
    /// Keep the span's first `first` and last `last` scalars and replace the middle with the mask string.
    case keepEnds(span: Int, first: Int, last: Int)
    /// Insert a line break in the middle of the span.
    case breakLine(span: Int)
    /// Append text to the item's output.
    case append(String)
    /// Trim leading and trailing whitespace from the item's output.
    case trim
}

enum HarnessFixtures {
    private typealias T = TemplateTestSupport

    static let seed: UInt64 = 11

    /// One template per case the spec asks for: a token with a row (both rows), a tagged span, an indented secret
    /// item, a known gap, an ordinary category with an indented template, POL-EXAMPLE-PHONE and POL-CARD-ROW-LIKE.
    static let templateLines = [
        T.line("TOK-GITHUB-CLASSIC", "token ghp_⟦{ALNUM:36}⟧ leaked", id: "TOK-GITHUB-CLASSIC/bare-log",
               row: "bare"),
        T.line("TOK-GITHUB-CLASSIC", "GH_RELEASE_AUTH=ghp_⟦{ALNUM:36}⟧", id: "TOK-GITHUB-CLASSIC/assigned-env",
               row: "assigned"),
        T.line("CRED-EMAIL-PASSWORD",
               "can you try logging in with ⟦{CAT:PII-EMAIL}{EMAIL:io}⟧:⟦{G:10-16}⟧ on staging?",
               id: "CRED-EMAIL-PASSWORD/chat"),
        T.line("ASSIGN-ENV-STRONG", "  export DB_PASSWORD=⟦{G:12-20}⟧", id: "ASSIGN-ENV-STRONG/indented"),
        T.line("GAP-ID-SSN", "UPDATE employees SET ssn = '⟦{SSN}⟧' WHERE emp_id = 77;", id: "GAP-ID-SSN/sql"),
        T.line("ORD-ID", "order = Order.objects.get(pk={NUM:1-9999999})", id: "ORD-ID/get-pk"),
        T.line("ORD-ID", "    user_id = {NUM:1000000000-9999999999}", id: "ORD-ID/indented"),
        T.line("POL-EXAMPLE-PHONE", "Example: to_e164(\"⟦{CAT:PII-PHONE-INTL}{PHONE:INTL}⟧\") returns the digits.",
               id: "POL-EXAMPLE-PHONE/docs", source: "ITU-T E.164"),
        T.line("POL-CARD-ROW-LIKE", "station  t0    t1    t2    t3\nwest     ⟦{CARD:jcb:4-4-4-4:space2}⟧",
               id: "POL-CARD-ROW-LIKE/table", source: "ISO/IEC 7812-1")
    ]

    static let fixtureLines = ["let total = items.count", "func main() { print(total) }"]

    static let file = T.read(templateLines)

    static let generated = CorpusGenerator.generate(
        file,
        split: .development,
        seed: seed,
        development: [],
        fixture: FixtureFile(lines: fixtureLines, errors: [])
    )

    struct GenerationFailed: Error, CustomStringConvertible {
        let description: String
    }

    /// The test corpus, or an error naming the template errors (rules and template IDs, no text).
    static func corpus() throws -> HarnessCorpus {
        let errors = file.errors + generated.errors
        guard errors.isEmpty, generated.hash != nil else {
            throw GenerationFailed(description: errors.map(\.description).joined(separator: "\n"))
        }
        return HarnessCorpus(generated: generated, templates: file.templates, fixtureLines: fixtureLines)
    }

    // MARK: - Fake redactors (mocked, not the app's)

    static let identity: (String) -> String = { $0 }

    static let maskEverything: (String) -> String = { _ in SpanScoring.maskString }

    /// A fake redactor that applies `edits` to the items they name, by item ID, and returns every other item as it
    /// is. Every named item must be in the corpus.
    static func targeted(_ corpus: HarnessCorpus, _ edits: [String: [FakeEdit]]) -> (String) -> String {
        var outputs: [ScalarString: String] = [:]
        var found = Set<String>()
        for entry in corpus.items {
            let item = entry.corpusItem
            guard let itemEdits = edits[item.id] else {
                continue
            }
            found.insert(item.id)
            outputs[ScalarString(item.text)] = output(item, itemEdits)
        }
        precondition(found.count == edits.count, "an edit names an item that is not in the corpus")
        return { text in outputs[ScalarString(text)] ?? text }
    }

    /// The output of a fake redactor for one item: span edits from the last span to the first, so that earlier
    /// offsets stay valid, then item edits in order.
    static func output(_ item: CorpusItem, _ edits: [FakeEdit]) -> String {
        var scalars = Array(item.text.unicodeScalars)
        let mask = Array(SpanScoring.maskString.unicodeScalars)
        var spanEdits: [(index: Int, edit: FakeEdit)] = []
        for edit in edits {
            switch edit {
            case .mask(let index), .keepFirstFour(let index), .breakLine(let index), .keepEnds(let index, _, _):
                spanEdits.append((index, edit))
            case .append, .trim:
                continue
            }
        }
        for (index, edit) in spanEdits.sorted(by: { $0.index > $1.index }) {
            let span = item.spans[index]
            switch edit {
            case .mask:
                scalars.replaceSubrange(span.start..<span.end, with: mask)
            case .keepFirstFour:
                scalars.replaceSubrange(span.start + 4..<span.end, with: mask)
            case .keepEnds(_, let first, let last):
                scalars.replaceSubrange(span.start + first..<span.end - last, with: mask)
            case .breakLine:
                scalars.insert("\n", at: (span.start + span.end) / 2)
            case .append, .trim:
                continue
            }
        }
        var text = String(String.UnicodeScalarView(scalars))
        for edit in edits {
            switch edit {
            case .append(let suffix):
                text += suffix
            case .trim:
                text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            case .mask, .keepFirstFour, .keepEnds, .breakLine:
                continue
            }
        }
        return text
    }

    /// Edits for every instance 1 to 6 of a template.
    static func all(_ templateID: String, _ edits: [FakeEdit]) -> [String: [FakeEdit]] {
        var result: [String: [FakeEdit]] = [:]
        for instance in 1...6 {
            result["\(templateID)#\(instance)"] = edits
        }
        return result
    }

    /// The report tests' targeted redactor (mocked): TOK bare items 1 to 3 masked, item 4 cut after 4 scalars, item
    /// 5 cut to its first 6 and last 4 scalars, item 6 exposed; every TOK assigned span masked; every
    /// CRED-EMAIL-PASSWORD password masked and its email left; ASSIGN-ENV-STRONG left; GAP-ID-SSN item 1 masked;
    /// ORD-ID/get-pk item 1 altered; every POL-CARD-ROW-LIKE row masked; POL-EXAMPLE-PHONE left.
    static let reportEdits: [String: [FakeEdit]] = {
        var edits: [String: [FakeEdit]] = [
            "TOK-GITHUB-CLASSIC/bare-log#1": [.mask(span: 0)],
            "TOK-GITHUB-CLASSIC/bare-log#2": [.mask(span: 0)],
            "TOK-GITHUB-CLASSIC/bare-log#3": [.mask(span: 0)],
            "TOK-GITHUB-CLASSIC/bare-log#4": [.keepFirstFour(span: 0)],
            "TOK-GITHUB-CLASSIC/bare-log#5": [.keepEnds(span: 0, first: 6, last: 4)],
            "GAP-ID-SSN/sql#1": [.mask(span: 0)],
            "ORD-ID/get-pk#1": [.append(" ")]
        ]
        edits.merge(all("TOK-GITHUB-CLASSIC/assigned-env", [.mask(span: 0)])) { $1 }
        edits.merge(all("CRED-EMAIL-PASSWORD/chat", [.mask(span: 1)])) { $1 }
        edits.merge(all("POL-CARD-ROW-LIKE/table", [.mask(span: 0)])) { $1 }
        return edits
    }()

    // MARK: - Privacy checks

    /// Whether `needle` occurs in `haystack` as a run of Unicode scalars.
    static func containsScalars(_ haystack: String, _ needle: String) -> Bool {
        let hay = haystack.unicodeScalars.map(\.value)
        let pin = needle.unicodeScalars.map(\.value)
        guard !pin.isEmpty, pin.count <= hay.count else {
            return pin.isEmpty
        }
        for start in 0...(hay.count - pin.count) where hay[start] == pin[0] {
            if hay[start..<start + pin.count].elementsEqual(pin) {
                return true
            }
        }
        return false
    }

    /// The run length the privacy checks forbid: a span s is checked by its runs of k = min(8, |s|) scalars.
    static let privacyRunLength = 8

    /// Every run of k = min(`privacyRunLength`, |s|) consecutive scalars of every span s of the corpus, as scalar
    /// values, without repeats.
    static func spanRuns(_ corpus: HarnessCorpus) -> [[UInt32]] {
        var runs: [[UInt32]] = []
        var seen = Set<[UInt32]>()
        for entry in corpus.items {
            let item = entry.corpusItem
            let scalars = item.text.unicodeScalars.map(\.value)
            for span in item.spans {
                let spanScalars = Array(scalars[span.start..<span.end])
                let length = min(privacyRunLength, spanScalars.count)
                for start in 0...(spanScalars.count - length) {
                    let run = Array(spanScalars[start..<start + length])
                    if seen.insert(run).inserted {
                        runs.append(run)
                    }
                }
            }
        }
        return runs
    }

    /// The indices of the `runs` that occur in `document` as runs of Unicode scalars.
    static func runsFound(in document: String, _ runs: [[UInt32]]) -> [Int] {
        let scalars = document.unicodeScalars.map(\.value)
        var windows: [Int: Set<[UInt32]>] = [:]
        for length in Set(runs.map(\.count)) where length <= scalars.count {
            var found = Set<[UInt32]>()
            for start in 0...(scalars.count - length) {
                found.insert(Array(scalars[start..<start + length]))
            }
            windows[length] = found
        }
        return runs.indices.filter { windows[runs[$0].count]?.contains(runs[$0]) == true }
    }

    /// Every item text and every span text of the corpus.
    static func generatedTexts(_ corpus: HarnessCorpus) -> [String] {
        var texts: [String] = []
        for entry in corpus.items {
            let item = entry.corpusItem
            texts.append(item.text)
            let scalars = Array(item.text.unicodeScalars)
            for span in item.spans {
                texts.append(String(String.UnicodeScalarView(scalars[span.start..<span.end])))
            }
        }
        return texts
    }
}
