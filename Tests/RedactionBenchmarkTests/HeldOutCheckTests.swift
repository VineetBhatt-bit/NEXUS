// Copyright (c) 2026 Vineet Bhatt
// Default-suite tests of the held-out check (held-out writer plan, step 2). Every test here is mocked or synthetic:
// git, today's date, the printer and, in some tests, file reading and the report writer are test doubles, and every
// file the check reads or writes is in a temporary folder. No test reads or writes the held-out run log; each checks
// at its end that the file's existence and attributes are unchanged, without opening it.
//
// The synthetic deliveries are written below. The generator draws every secret-looking value at run time, and provider
// prefixes are assembled by concatenation. These templates are test data, not a held-out split.

import Foundation
import XCTest

final class HeldOutCheckTests: XCTestCase {
    private typealias T = TemplateTestSupport

    // MARK: - Fixtures

    /// A synthetic delivery. TOK-GITHUB-CLASSIC has two bare templates and one assigned, below target; GAP-ID-PAN has
    /// 2 templates, below target, and GAP-ID-SSN 3, on target; ORD-ID has one template kept and one with a development
    /// template's skeleton; two OTHER templates have shapes.
    private enum Synthetic {
        static let seed = "7"
        static let githubPrefix = "gh" + "p_"
        static let awsShape = "OTHER-AWS-SECRET-KEY: a 40-character secret access key in prose, outside any assignment"
        static let pinShape = "A six-digit vault pin in a chat line"
        static let overlapID = "ORD-ID/h-overlap"

        static var lines: [String] {
            [
                T.line("TOK-GITHUB-CLASSIC", "token \(githubPrefix)⟦{ALNUM:36}⟧ leaked",
                       id: "TOK-GITHUB-CLASSIC/h-bare-a", row: "bare"),
                T.line("TOK-GITHUB-CLASSIC", "the old key \(githubPrefix)⟦{ALNUM:36}⟧ is revoked",
                       id: "TOK-GITHUB-CLASSIC/h-bare-b", row: "bare"),
                T.line("TOK-GITHUB-CLASSIC", "GH_DEPLOY_AUTH=\(githubPrefix)⟦{ALNUM:36}⟧",
                       id: "TOK-GITHUB-CLASSIC/h-assigned", row: "assigned"),
                T.line("GAP-ID-PAN", "pan on file: ⟦{PAN}⟧", id: "GAP-ID-PAN/h-file"),
                T.line("GAP-ID-PAN", "tax id ⟦{PAN}⟧ on the form", id: "GAP-ID-PAN/h-form"),
                T.line("GAP-ID-SSN", "ssn alpha: ⟦{SSN}⟧", id: "GAP-ID-SSN/h-alpha", extra: one),
                T.line("GAP-ID-SSN", "ssn bravo: ⟦{SSN}⟧", id: "GAP-ID-SSN/h-bravo", extra: one),
                T.line("GAP-ID-SSN", "ssn charlie: ⟦{SSN}⟧", id: "GAP-ID-SSN/h-charlie", extra: one),
                T.line("ORD-ID", "order = Order.objects.get(pk={NUM:1-9999999})", id: "ORD-ID/h-get-pk"),
                T.line("ORD-ID", "unrelated  development {DIGITS:7}", id: overlapID),
                T.line("OTHER", "Found in the old deploy notes: ⟦{B64:40}⟧ (revoked on Monday).", id: "OTHER/h-aws",
                       source: nil, extra: shape(awsShape)),
                T.line("OTHER", "the vault pin is ⟦{DIGITS:6}⟧ until Friday", id: "OTHER/h-pin", source: nil,
                       extra: shape(pinShape))
            ]
        }

        /// A template whose span holds literal text that its context repeats, so its one item fails the
        /// four-character rule on every attempt: an error of generation, after which the generator still reports.
        static let broken = T.line("GAP-ID-SSN", "ssn code: ⟦code{DIGITS:6}⟧", id: "GAP-ID-SSN/h-broken",
                                   extra: one)

        /// The development file: one template, whose skeleton ORD-ID/h-overlap shares.
        static let developmentLines = [
            T.line("ORD-ID", "unrelated development {DIGITS:5}", id: "ORD-ID/unrelated")
        ]

        /// A development split for the public documents: a covered row with one template, a known gap with 3, as the
        /// development split has for every gap, and the development file's ordinary template.
        static let publicDevelopmentLines = [
            T.line("TOK-GITHUB-CLASSIC", "DEV_RELAY_AUTH=\(githubPrefix)⟦{ALNUM:36}⟧",
                   id: "TOK-GITHUB-CLASSIC/dev-assigned", row: "assigned"),
            T.line("GAP-ID-SSN", "dev ssn one: ⟦{SSN}⟧", id: "GAP-ID-SSN/dev-one", extra: one),
            T.line("GAP-ID-SSN", "dev ssn two: ⟦{SSN}⟧", id: "GAP-ID-SSN/dev-two", extra: one),
            T.line("GAP-ID-SSN", "dev ssn three: ⟦{SSN}⟧", id: "GAP-ID-SSN/dev-three", extra: one)
        ] + developmentLines

        static let one = ", \"instances\": 1"

        static func shape(_ text: String) -> String {
            ", \"shape\": " + T.json(text)
        }
    }

    private static let commit = "0123456789abcdef0123456789abcdef01234567"
    private static let today = "2026-12-18"

    /// A stand-in repository root holding the development templates, and the writer's exchange folder beside it,
    /// outside the root, holding the delivery and, once written, the report.
    private struct Setup {
        let root: URL
        let development: URL
        let exchange: URL
        let templates: URL
        let report: URL
        let file: TemplateFile
        let developmentFile: TemplateFile
    }

    /// Collects what the check prints.
    private final class Printer {
        var lines: [String] = []
    }

    // MARK: - The real run log stays untouched

    private var temporary: URL!
    private var realLogSnapshot: [String]?

    /// The run log's attributes, read without opening it; nil when it does not exist.
    private static func runLogSnapshot() -> [String]? {
        let path = T.repositoryRoot.appendingPathComponent(HeldOutLog.relativePath).path
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path) else {
            return nil
        }
        let keys: [FileAttributeKey] = [.size, .modificationDate, .systemFileNumber]
        return keys.map { "\(attributes[$0] ?? "none")" }
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        realLogSnapshot = Self.runLogSnapshot()
        let name = "HeldOutCheckTests-" + UUID().uuidString
        temporary = FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        XCTAssertEqual(Self.runLogSnapshot(), realLogSnapshot, "the real run log's existence or attributes changed")
        if let temporary {
            try? FileManager.default.removeItem(at: temporary)
        }
        try super.tearDownWithError()
    }

    // MARK: - Refusals: nothing but the one refusal line, and no report

    func testEachRequiredVariableMissingOrEmptyRefuses() throws {
        let setup = try makeSetup()
        let unset: String?? = .some(nil)
        let cases: [(String, (Setup, Printer) -> HeldOutCheck.Environment)] = [
            (HeldOutCheck.templatesVariable, { self.environment($0, printer: $1, templatesPath: unset) }),
            (HeldOutCheck.templatesVariable, { self.environment($0, printer: $1, templatesPath: "") }),
            (HeldOutCheck.seedVariable, { self.environment($0, printer: $1, seed: unset) }),
            (HeldOutCheck.seedVariable, { self.environment($0, printer: $1, seed: "") }),
            (HeldOutCheck.reportVariable, { self.environment($0, printer: $1, reportPath: unset) }),
            (HeldOutCheck.reportVariable, { self.environment($0, printer: $1, reportPath: "") })
        ]
        for (variable, make) in cases {
            assertRefused(setup, make, HeldOutCheck.refusalPrefix + variable + " is not set")
        }
        let empty = HeldOutCheck.refusalPrefix + HeldOutCheck.previousVariable + " is set but empty; leave it unset "
            + "when there is no previous delivery"
        assertRefused(setup, { self.environment($0, printer: $1, previousPath: "") }, empty)
    }

    /// Temporary files: the delivery and the previous delivery are refused when relative, missing, not a regular file
    /// (a folder, a FIFO, a device; none is opened), inside the stand-in repository (directly, through a symbolic link
    /// to a file or through a linked folder), or hard-linked.
    func testADeliveryOrPreviousDeliveryOutsideTheRulesRefuses() throws {
        let setup = try makeSetup()
        let manager = FileManager.default
        let inside = setup.root.appendingPathComponent("heldout-templates.jsonl")
        try manager.copyItem(at: setup.templates, to: inside)
        let link = setup.exchange.appendingPathComponent("link.jsonl")
        try manager.createSymbolicLink(at: link, withDestinationURL: inside)
        let linkedRoot = setup.exchange.appendingPathComponent("linked-repo")
        try manager.createSymbolicLink(at: linkedRoot, withDestinationURL: setup.root)
        let linked = setup.exchange.appendingPathComponent("linked.jsonl")
        try Data(Self.text(Synthetic.lines).utf8).write(to: linked)
        try manager.linkItem(at: linked, to: setup.root.appendingPathComponent("second-link.jsonl"))
        let fifo = setup.exchange.appendingPathComponent("fifo.jsonl")
        XCTAssertEqual(mkfifo(fifo.path, 0o600), 0)
        let notRegular = "does not name a regular file"
        let cases: [(String, String)] = [
            ("relative/heldout-templates.jsonl", "is not an absolute path"),
            (setup.exchange.appendingPathComponent("missing.jsonl").path, "does not name an existing file"),
            (setup.exchange.path, notRegular),
            (fifo.path, notRegular),
            ("/dev/null", notRegular),
            (inside.path, "names a file inside the repository; the held-out templates stay outside it until the "
                + "split is retired"),
            (link.path, "names a file inside the repository"),
            (linkedRoot.appendingPathComponent("heldout-templates.jsonl").path, "names a file inside the repository"),
            (linked.path, "names a file with more than one hard link")
        ]
        for variable in [HeldOutCheck.templatesVariable, HeldOutCheck.previousVariable] {
            for (path, reason) in cases {
                let make: (Setup, Printer) -> HeldOutCheck.Environment = { setup, printer in
                    variable == HeldOutCheck.templatesVariable
                        ? self.environment(setup, printer: printer, templatesPath: path)
                        : self.environment(setup, printer: printer, previousPath: path)
                }
                assertRefused(setup, make, HeldOutCheck.refusalPrefix + variable + " " + reason, prefixOnly: true)
            }
        }
    }

    /// Temporary files: the report path is refused when relative, when it names no file, when its folder is missing
    /// or lies inside the stand-in repository (directly or through a linked folder), when it is a symbolic link, a
    /// folder, a FIFO (not opened) or hard-linked, when it is neither empty nor an earlier report (the deliveries
    /// included), and when it is the delivery or the previous delivery. Existing files keep their bytes.
    func testAReportPathOutsideTheRulesRefuses() throws {
        let setup = try makeSetup()
        let manager = FileManager.default
        let linkedRoot = setup.exchange.appendingPathComponent("linked-repo")
        try manager.createSymbolicLink(at: linkedRoot, withDestinationURL: setup.root)
        let target = setup.exchange.appendingPathComponent("target.md")
        try Data("target\n".utf8).write(to: target)
        let link = setup.exchange.appendingPathComponent("link.md")
        try manager.createSymbolicLink(at: link, withDestinationURL: target)
        let hard = setup.exchange.appendingPathComponent("hard.md")
        try Data("hard\n".utf8).write(to: hard)
        try manager.linkItem(at: hard, to: setup.exchange.appendingPathComponent("hard-second.md"))
        let folder = setup.exchange.appendingPathComponent("folder", isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let fifo = setup.exchange.appendingPathComponent("fifo.md")
        XCTAssertEqual(mkfifo(fifo.path, 0o600), 0)
        let previous = setup.exchange.appendingPathComponent("previous.jsonl")
        try Data(Self.text(Synthetic.lines).utf8).write(to: previous)
        // Files the check did not write: notes, a heading that only starts like the report's, the heading alone with
        // no line end.
        let notes = setup.exchange.appendingPathComponent("notes.md")
        let lookalike = setup.exchange.appendingPathComponent("lookalike.md")
        let bare = setup.exchange.appendingPathComponent("bare.md")
        let kept: [(URL, Data)] = [
            (notes, Data("my notes\n".utf8)),
            (lookalike, Data((HeldOutCheck.reportHeading + "s of mine\n").utf8)),
            (bare, Data(HeldOutCheck.reportHeading.utf8))
        ]
        for (url, data) in kept {
            try data.write(to: url)
        }
        let variable = HeldOutCheck.reportVariable
        let notAFile = "does not end in a file name"
        let insideRepository = "names a file inside the repository; the report goes to the writer's folder, outside it"
        let notAReport = "names a file that is neither empty nor an earlier held-out check report; give a new file "
            + "name, an empty file or an earlier report"
        let cases: [(String, String)] = [
            ("check-report.md", "is not an absolute path"),
            ("/", notAFile),
            (setup.exchange.path + "/", notAFile),
            (setup.exchange.path + "/..", notAFile),
            (setup.exchange.appendingPathComponent("missing/check-report.md").path,
             "names a file whose folder does not exist"),
            (setup.root.appendingPathComponent("check-report.md").path, insideRepository),
            (setup.root.path, insideRepository),
            (linkedRoot.appendingPathComponent("check-report.md").path, insideRepository),
            (link.path, "names a symbolic link; give a regular file or a new file name"),
            (folder.path, "names something that is not a regular file"),
            (fifo.path, "names something that is not a regular file"),
            (hard.path, "names a file with more than one hard link, and another link may lie inside the repository; "
                + "give a file with one link"),
            (notes.path, notAReport),
            (lookalike.path, notAReport),
            (bare.path, notAReport),
            (setup.templates.path, notAReport),
            (previous.path, notAReport)
        ]
        for (path, reason) in cases {
            let make: (Setup, Printer) -> HeldOutCheck.Environment = { setup, printer in
                self.environment(setup, printer: printer, reportPath: path, previousPath: previous.path)
            }
            assertRefused(setup, make, HeldOutCheck.refusalPrefix + variable + " " + reason)
        }
        // A delivery whose first line is a comment that reads as the heading passes the content rule; the identity
        // check still refuses it, as the delivery or as the previous delivery.
        let headed = setup.exchange.appendingPathComponent("headed.jsonl")
        let headedData = Data(Self.text([HeldOutCheck.reportHeading] + Synthetic.lines).utf8)
        try headedData.write(to: headed)
        let sameFile = HeldOutCheck.refusalPrefix + variable + " names the delivery or the previous delivery; give the "
            + "report a file of its own"
        assertRefused(setup, { self.environment($0, printer: $1, templatesPath: headed.path,
                                                reportPath: headed.path) }, sameFile)
        assertRefused(setup, { self.environment($0, printer: $1, reportPath: headed.path,
                                                previousPath: headed.path) }, sameFile)
        XCTAssertEqual(try Data(contentsOf: target), Data("target\n".utf8))
        XCTAssertEqual(try Data(contentsOf: hard), Data("hard\n".utf8))
        for (url, data) in kept {
            XCTAssertEqual(try Data(contentsOf: url), data)
        }
        XCTAssertEqual(try Data(contentsOf: headed), headedData)
        XCTAssertEqual(try Data(contentsOf: setup.templates), Data(Self.text(Synthetic.lines).utf8))
        XCTAssertEqual(try Data(contentsOf: previous), Data(Self.text(Synthetic.lines).utf8))
    }

    /// Temporary files: an existing report file is replaced when it is empty, an earlier report or an earlier refusal
    /// notice.
    func testAnEmptyFileOrAnEarlierReportIsReplaced() throws {
        let setup = try makeSetup()
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: Printer())), .checked(hashPrinted: false))
        let report = try Data(contentsOf: setup.report)
        let earlier = [
            Data(),
            Data((HeldOutCheck.reportHeading + "\n\nan earlier report\n").utf8),
            Data(HeldOutCheck.refusalNotice("the report could not be written").utf8)
        ]
        for data in earlier {
            try data.write(to: setup.report)
            XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: Printer())), .checked(hashPrinted: false))
            XCTAssertEqual(try Data(contentsOf: setup.report), report)
        }
    }

    func testBadSeedsRefuseAndTheLimitsAreRead() throws {
        let setup = try makeSetup()
        let numeral = HeldOutCheck.refusalPrefix + HeldOutCheck.seedVariable + " is not a decimal numeral of digits "
            + "only, with no sign, space or leading zero"
        let bad = ["+7", "-1", " 7", "7 ", "7\n", "07", "00", "1e3", "7.0", "0x7", "\u{663}", "\u{FF17}"]
        for seed in bad {
            assertRefused(setup, { self.environment($0, printer: $1, seed: seed) }, numeral)
        }
        let above = HeldOutCheck.refusalPrefix + HeldOutCheck.seedVariable + " is above 18446744073709551615"
        for seed in ["18446744073709551616", "99999999999999999999999"] {
            assertRefused(setup, { self.environment($0, printer: $1, seed: seed) }, above)
        }
        XCTAssertEqual(try HeldOutCheck.seedValue("0").get(), 0)
        XCTAssertEqual(try HeldOutCheck.seedValue("7").get(), 7)
        XCTAssertEqual(try HeldOutCheck.seedValue("18446744073709551615").get(), UInt64.max)
    }

    /// Temporary files, with a fake reader and fake writers in places: a refusal once the inputs are valid replaces
    /// the report, earlier report included, with the refusal notice, which holds the heading and a fixed reason only.
    func testARefusalAfterTheInputsReplacesTheReportWithANotice() throws {
        let setup = try makeSetup()
        let date = "today's date is not a YYYY-MM-DD date"
        try Data((HeldOutCheck.reportHeading + "\n\nan earlier report\n").utf8).write(to: setup.report)
        assertRefused(setup, { self.environment($0, printer: $1, today: "2026-12-1") },
                      HeldOutCheck.noticePrefix + date, notice: date)
        let noDevelopment: (Setup, Printer) -> HeldOutCheck.Environment = { setup, printer in
            var made = self.environment(setup, printer: printer)
            made.read = { url in
                url == setup.development ? nil : try? Data(contentsOf: url)
            }
            return made
        }
        let development = "the development templates cannot be read"
        assertRefused(setup, noDevelopment, HeldOutCheck.noticePrefix + development, notice: development)
        let noDelivery: (Setup, Printer) -> HeldOutCheck.Environment = { setup, printer in
            var made = self.environment(setup, printer: printer)
            made.read = { url in
                url.path == HeldOutRun.canonicalPath(setup.templates.path) ? nil : try? Data(contentsOf: url)
            }
            return made
        }
        assertRefused(setup, noDelivery, HeldOutCheck.noticePrefix + HeldOutCheck.templatesVariable
                      + " names a file that cannot be read", notice: "the delivery cannot be read")
        // The report cannot be written, but the notice can.
        let reportFails: (Setup, Printer) -> HeldOutCheck.Environment = { setup, printer in
            var made = self.environment(setup, printer: printer)
            made.write = { data, url in
                let text = String(decoding: data, as: UTF8.self)
                guard text.hasPrefix(HeldOutCheck.reportHeading + "\n\nThe check refused") else {
                    return false
                }
                return (try? data.write(to: url, options: .atomic)) != nil
            }
            return made
        }
        let write = "the report could not be written"
        assertRefused(setup, reportFails, HeldOutCheck.noticePrefix + write, notice: write)
        // Neither can be written: the line says that an earlier report may remain.
        try Data((HeldOutCheck.reportHeading + "\n\nan earlier report\n").utf8).write(to: setup.report)
        let printer = Printer()
        var failing = environment(setup, printer: printer)
        failing.write = { _, _ in
            false
        }
        XCTAssertEqual(HeldOutCheck.run(failing), .refused(HeldOutCheck.noNoticePrefix + write))
        XCTAssertEqual(printer.lines, [HeldOutCheck.noNoticePrefix + write])
        XCTAssertEqual(try String(contentsOf: setup.report, encoding: .utf8),
                       HeldOutCheck.reportHeading + "\n\nan earlier report\n")
        XCTAssertEqual(HeldOutCheck.refusalNotice(write),
                       "# Held-out check report\n\nThe check refused, so this file holds no result. Reason: the report "
                           + "could not be written.\n")
    }

    // MARK: - Synthetic deliveries

    /// Synthetic: a delivery with a generation error, rows below target, a template that overlaps the development
    /// split and two OTHER templates. The report gives the writer the error (line, ID, rule, detail), the shortfalls
    /// and the overlap count without the skipped ID; the console holds counts only.
    func testADeliveryWithAnErrorGoesBackToTheWriterInTheReportOnly() throws {
        let setup = try makeSetup(lines: Synthetic.lines + [Synthetic.broken])
        let printer = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: printer)), .checked(hashPrinted: false))
        let rows = Self.targetRowCounts
        let withheld = "HELDOUT-CHECK hash withheld: errors, size-targets, ordinary-items, indentation, "
            + "privacy-control, dry-check"
        let expected = [
            "HELDOUT-CHECK errors: 1 (by rule: itemCheck 1)",
            "HELDOUT-CHECK size targets: 1 of \(rows.all) rows met; not met: covered \(rows.covered), known gap "
                + "\(rows.knownGap - 1), ordinary \(rows.ordinary)",
            "HELDOUT-CHECK ordinary items: 6, need 1000; ordinary rows with no indented item: 23",
            "HELDOUT-CHECK email shares not met: 0 of 0; equal-skeleton groups: 0; fictional NANP numbers: 0 of 0",
            "HELDOUT-CHECK redraws: ",
            "HELDOUT-CHECK skipped for overlap: 1 (IDs not given)",
            "HELDOUT-CHECK privacy: not run (the file has errors)",
            "HELDOUT-CHECK changes: no earlier file given",
            "HELDOUT-CHECK git: tree clean; HEAD read",
            "HELDOUT-CHECK report written",
            withheld
        ]
        XCTAssertEqual(printer.lines.count, expected.count)
        for (line, start) in zip(printer.lines, expected) {
            XCTAssertTrue(start.hasSuffix(": ") ? line.hasPrefix(start) : line == start, line)
        }
        XCTAssertTrue(printer.lines[4].contains(" (by item check 1-7: "))
        let clean = generate(Synthetic.lines, development: Synthetic.developmentLines)
        assertConsoleHoldsCountsOnly(printer.lines, templates: setup.file.templates, items: clean.items)

        let report = try String(contentsOf: setup.report, encoding: .utf8)
        let lines = report.components(separatedBy: "\n")
        let delivery = try Data(contentsOf: setup.templates)
        let header = [
            "# Held-out check report",
            "- Date: 2026-12-18",
            "- Seed: 7",
            "- Generator commit: `\(Self.commit)`",
            "- SHA-256 of the delivery's bytes: `\(HeldOutCheck.sha256(delivery))`",
            "- SHA-256 of the previous delivery's bytes: no previous delivery was given",
            "- Corpus hash: " + withheld.dropFirst("HELDOUT-CHECK hash ".count),
            "  - errors: the file has no error",
            "  - dry-check: no held-out text collides with the documents of a held-out run"
        ]
        for line in header {
            XCTAssertTrue(lines.contains(line), line)
        }
        let entries = [
            "- line 13, `GAP-ID-SSN/h-broken`, itemCheck: item 1 failed all 20 attempts; last: 1 four-character rule",
            "- TOK-GITHUB-CLASSIC, bare: templates 2, spans 12, items 12; target 5 templates and 30 spans",
            "- TOK-GITHUB-CLASSIC, assigned: templates 1, spans 6, items 6; target 5 templates and 30 spans",
            "- TOK-OPENAI, bare: templates 0, spans 0, items 0; target 5 templates and 30 spans",
            "- GAP-ID-PAN: templates 2, spans 12, items 12; target 3 templates",
            "- ORD-ID: templates 1, spans 0, items 6; target 30 items",
            "- `GAP-ID-SSN/h-broken`: 1 four-character rule 20",
            "Not run: the delivery has errors, so no item was kept.",
            "No previous delivery was given.",
            "1 templates were skipped as overlapping the development split; their IDs are not given."
        ]
        for entry in entries {
            XCTAssertTrue(lines.contains(entry), entry)
        }
        XCTAssertFalse(lines.contains { $0.hasPrefix("- GAP-ID-SSN: templates") }, "GAP-ID-SSN meets its target")
        XCTAssertFalse(HarnessFixtures.containsScalars(report, Synthetic.overlapID))
        let headings = lines.filter { $0.hasPrefix("#") }
        XCTAssertEqual(headings, [
            "# Held-out check report", "## Errors", "## Targets not met", "## Totals", "## Redraws", "### By template",
            "### By category", "## Privacy collisions", "## Changes since the previous delivery", "## Skipped templates"
        ])
    }

    /// Synthetic: an error-free delivery. The privacy control and the dry document check run and pass; the hash is
    /// withheld for the shortfalls only.
    func testAnErrorFreeDeliveryRunsThePrivacyChecks() throws {
        let setup = try makeSetup()
        let printer = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: printer)), .checked(hashPrinted: false))
        XCTAssertTrue(printer.lines.contains("HELDOUT-CHECK errors: 0"))
        XCTAssertTrue(printer.lines.contains("HELDOUT-CHECK privacy: control passes; dry check hits: 0"))
        XCTAssertEqual(printer.lines.last, "HELDOUT-CHECK hash withheld: size-targets, ordinary-items, indentation")
        let generated = generate(Synthetic.lines, development: Synthetic.developmentLines)
        XCTAssertNotNil(generated.hash)
        assertConsoleHoldsCountsOnly(printer.lines, templates: setup.file.templates, items: generated.items)
        let report = try String(contentsOf: setup.report, encoding: .utf8)
        let passed = ["No errors.", "The privacy check's control passes.", "The dry document check found no collision."]
        for line in passed {
            XCTAssertTrue(report.components(separatedBy: "\n").contains(line), line)
        }
        XCTAssertFalse(HarnessFixtures.containsScalars(report, Synthetic.overlapID))
        let check = HeldOutPrivacy.check(documents: [report], items: generated.items, templates: [], outputs: [])
        XCTAssertEqual(check.findings, [])
        // An earlier report is replaced.
        try Data((HeldOutCheck.reportHeading + "\n\nan earlier report\n").utf8).write(to: setup.report)
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: Printer())), .checked(hashPrinted: false))
        XCTAssertEqual(try String(contentsOf: setup.report, encoding: .utf8), report)
    }

    /// Synthetic: a file whose errors stop the generator before it makes any item. Targets, totals, redraws, overlap
    /// and privacy are not checked, and fail their conditions; each error goes to the report on its own line.
    func testAFileWithReadErrorsIsReportedAndNotCheckedFurther() throws {
        let syntax = "{\"id\": \"ORD-ID/h-open\", \"category\": \"ORD-ID\", \"item\": \"x = {DIGITS:4}\""
        let newline = T.line("ORD-ID", "y = {DIGITS:4}", id: "ORD-ID/h-new\nline")
        let setup = try makeSetup(lines: Synthetic.lines + [syntax, newline])
        let printer = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: printer)), .checked(hashPrinted: false))
        XCTAssertTrue(printer.lines.contains(
            "HELDOUT-CHECK not checked: targets, totals, redraws, overlap (the file has errors)"
        ))
        XCTAssertTrue(printer.lines.contains("HELDOUT-CHECK privacy: not run (the file has errors)"))
        XCTAssertEqual(printer.lines.last, "HELDOUT-CHECK hash withheld: errors, size-targets, ordinary-items, "
            + "indentation, email-shares, privacy-control, dry-check")
        let errors = setup.file.errors
        XCTAssertTrue(errors.contains { $0.line == 13 && $0.rule == .jsonSyntax && $0.templateID == nil })
        XCTAssertTrue(errors.contains { $0.line == 14 && $0.rule == .idFormat })
        let rules = ruleCounts(errors)
        XCTAssertEqual(printer.lines.first, "HELDOUT-CHECK errors: \(errors.count) (by rule: \(rules))")
        assertConsoleHoldsCountsOnly(printer.lines, templates: setup.file.templates, items: [])
        let report = try String(contentsOf: setup.report, encoding: .utf8)
        let lines = report.components(separatedBy: "\n")
        XCTAssertTrue(lines.contains { $0.hasPrefix("- line 13, no template ID, jsonSyntax: ") })
        XCTAssertTrue(lines.contains { $0.hasPrefix("- line 14, `ORD-ID/h-new\\u{a}line`, idFormat: ") })
        XCTAssertFalse(lines.contains { $0.hasPrefix("line`") }, "an ID's line break would split its entry")
        XCTAssertEqual(lines.filter { $0.hasPrefix("- line ") }.count, errors.count)
        XCTAssertTrue(lines.contains("Not checked: the file's errors stop the generator before it makes any item."))
    }

    /// Synthetic: an OTHER shape that is only its listed ID collides with the OTHER table, and a template that
    /// overlaps the development split holds a heading as literal text. The dry check finds both; the report names each
    /// template like any other, without saying which was skipped; the console gives counts only.
    func testACollisionWithTheDocumentsIsReportedByKindAndTemplate() throws {
        let cvv = T.line("OTHER", "a cvv ⟦{DIGITS:3}⟧ by the card", id: "OTHER/h-cvv", source: nil,
                         extra: Synthetic.shape("OTHER-CARD-CVV"))
        let heading = T.line("ORD-ID", "## Primary results {DIGITS:7}", id: "ORD-ID/h-heading")
        let development = Synthetic.developmentLines + [
            T.line("ORD-ID", "## Primary results {DIGITS:5}", id: "ORD-ID/dev-heading")
        ]
        let setup = try makeSetup(lines: Synthetic.lines + [cvv, heading], developmentLines: development)
        let printer = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: printer)), .checked(hashPrinted: false))
        let privacy = try XCTUnwrap(printer.lines.first { $0.hasPrefix("HELDOUT-CHECK privacy: ") })
        XCTAssertTrue(privacy.hasPrefix("HELDOUT-CHECK privacy: control passes; dry check hits: "), privacy)
        XCTAssertNotEqual(privacy, "HELDOUT-CHECK privacy: control passes; dry check hits: 0")
        XCTAssertTrue(printer.lines.contains("HELDOUT-CHECK skipped for overlap: 2 (IDs not given)"))
        XCTAssertTrue(printer.lines.last?.hasSuffix(", dry-check") == true)
        let generated = generate(Synthetic.lines + [cvv, heading], development: development)
        assertConsoleHoldsCountsOnly(printer.lines, templates: setup.file.templates, items: generated.items)
        let report = try String(contentsOf: setup.report, encoding: .utf8)
        let lines = report.components(separatedBy: "\n")
        let start = try XCTUnwrap(lines.firstIndex(of: "## Privacy collisions"))
        let end = try XCTUnwrap(lines.firstIndex(of: "## Changes since the previous delivery"))
        let section = Array(lines[start..<end])
        XCTAssertTrue(section.contains("The privacy check's control passes."))
        XCTAssertTrue(section.contains { $0.hasPrefix("- By kind: shape sentence ") && $0.contains("literal piece") })
        let named = section.filter { $0.hasPrefix("- `") }
        XCTAssertEqual(named.count, 2)
        XCTAssertTrue(named.first?.hasPrefix("- `OTHER/h-cvv`: shape sentence ") == true)
        XCTAssertTrue(named.last?.hasPrefix("- `ORD-ID/h-heading`: literal piece ") == true)
        XCTAssertFalse(report.contains("skipped:"))
        XCTAssertTrue(lines.contains("2 templates were skipped as overlapping the development split; their IDs are "
            + "not given."))
        XCTAssertFalse(HarnessFixtures.containsScalars(report, Synthetic.overlapID))
    }

    /// Synthetic: git that fails, and a dirty working tree. Each withholds the hash by its condition.
    func testGitThatFailsOrADirtyTreeWithholdsTheHash() throws {
        let setup = try makeSetup()
        let failed = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: failed, status: nil, head: nil)),
                       .checked(hashPrinted: false))
        XCTAssertTrue(failed.lines.contains(
            "HELDOUT-CHECK git: tree unknown (status failed); HEAD unknown (rev-parse failed)"
        ))
        XCTAssertTrue(failed.lines.last?.hasSuffix(", clean-tree, head-commit") == true)
        let report = try String(contentsOf: setup.report, encoding: .utf8)
        XCTAssertTrue(report.contains("\n- Generator commit: unknown: git rev-parse HEAD failed\n"))
        let dirty = Printer()
        let badHead = "HEAD\n"
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: dirty, status: "?? notes.txt\n", head: badHead)),
                       .checked(hashPrinted: false))
        XCTAssertTrue(dirty.lines.contains("HELDOUT-CHECK git: tree dirty; HEAD unknown (rev-parse failed)"))
        XCTAssertTrue(dirty.lines.last?.hasSuffix(", clean-tree, head-commit") == true)
    }

    // MARK: - The conditions, the targets and the previous delivery

    func testTheHashConditionsEachFailOnTheirOwn() {
        let passing = HeldOutCheck.Facts(
            errors: 0,
            unmetTargets: 0,
            ordinaryItems: 1_000,
            unindentedCategories: 0,
            emailSharesNotMet: 0,
            controlPasses: true,
            dryCollisions: 0,
            treeClean: true,
            commitKnown: true
        )
        XCTAssertEqual(HeldOutCheck.unmet(passing), [])
        func with(_ change: (inout MutableFacts) -> Void) -> HeldOutCheck.Facts {
            var facts = MutableFacts(passing)
            change(&facts)
            return facts.made
        }
        let cases: [(HeldOutCheck.Facts, HeldOutCheck.Condition)] = [
            (with { $0.errors = 1 }, .errors),
            (with { $0.unmetTargets = 1 }, .targets),
            (with { $0.unmetTargets = nil }, .targets),
            (with { $0.ordinaryItems = 999 }, .ordinaryItems),
            (with { $0.ordinaryItems = nil }, .ordinaryItems),
            (with { $0.unindentedCategories = 1 }, .indentation),
            (with { $0.unindentedCategories = nil }, .indentation),
            (with { $0.emailSharesNotMet = 1 }, .emailShares),
            (with { $0.emailSharesNotMet = nil }, .emailShares),
            (with { $0.controlPasses = false }, .privacyControl),
            (with { $0.controlPasses = nil }, .privacyControl),
            (with { $0.dryCollisions = 1 }, .dryCheck),
            (with { $0.dryCollisions = nil }, .dryCheck),
            (with { $0.treeClean = false }, .cleanTree),
            (with { $0.treeClean = nil }, .cleanTree),
            (with { $0.commitKnown = false }, .commit)
        ]
        for (facts, condition) in cases {
            XCTAssertEqual(HeldOutCheck.unmet(facts), [condition], condition.name)
        }
        XCTAssertEqual(Set(cases.map(\.1)), Set(HeldOutCheck.Condition.allCases))
        XCTAssertEqual(HeldOutCheck.unmet(with { $0.ordinaryItems = 5_000 }), [])
        XCTAssertEqual(HeldOutCheck.Condition.allCases.map(\.name), [
            "errors", "size-targets", "ordinary-items", "indentation", "email-shares", "privacy-control", "dry-check",
            "clean-tree", "head-commit"
        ])
    }

    /// Pins what the check relies on: the generator's report lists every Appendix A category and row in Appendix A's
    /// order, absent ones included with zeros and unmet (policy-dependent ones have no target), then OTHER when used.
    func testTheGeneratorListsEveryAppendixARowAbsentOnesIncluded() {
        let generated = generate(Synthetic.lines, development: Synthetic.developmentLines)
        var expected: [String] = []
        for category in Categories.covered + Categories.knownGap + Categories.ordinary + Categories.policy {
            if Categories.hasTwoRows(category) {
                expected += [category + " bare", category + " assigned"]
            } else {
                expected.append(category + " -")
            }
        }
        expected.append("OTHER -")
        XCTAssertEqual(generated.report.targets.map { $0.category + " " + ($0.row?.rawValue ?? "-") }, expected)
        let absent: [(String, TemplateRow?, Bool)] = [
            ("TOK-OPENAI", .bare, false), ("GAP-JWE", nil, false), ("ORD-CONSTANT", nil, false),
            ("POL-EXAMPLE-EMAIL", nil, true)
        ]
        for (category, row, meets) in absent {
            let target = CorpusReport.Target(category: category, row: row, templates: 0, spans: 0, items: 0,
                                             meetsTarget: meets)
            XCTAssertTrue(generated.report.targets.contains(target), category)
        }
        XCTAssertEqual(HeldOutCheck.targetRows(generated.report).count, Self.targetRowCounts.all)
    }

    func testThePreviousDeliveryIsComparedByTemplateID() throws {
        let item = "\"item\": \"c = {DIGITS:4}\""
        let previous = [
            T.line("ORD-ID", "a = {DIGITS:4}", id: "ORD-ID/a"),
            T.line("ORD-ID", "b = {DIGITS:4}", id: "ORD-ID/b"),
            "{\"id\": \"ORD-ID/c\", \"category\": \"ORD-ID\", " + item + "}",
            T.line("ORD-ID", "d = {DIGITS:4}", id: "ORD-ID/d"),
            T.line("ORD-ID", "\u{E9} = {DIGITS:4}", id: "ORD-ID/g"),
            "not a template line",
            "# a comment",
            "   "
        ]
        let current = [
            "{ " + item + " ,\"category\":\"ORD-ID\",   \"id\": \"ORD-ID/c\" }",
            T.line("ORD-ID", "b = {DIGITS:5}", id: "ORD-ID/b"),
            T.line("ORD-ID", "e = {DIGITS:4}", id: "ORD-ID/e"),
            T.line("ORD-ID", "a = {DIGITS:4}", id: "ORD-ID/a"),
            T.line("ORD-ID", "e\u{301} = {DIGITS:4}", id: "ORD-ID/g"),
            "{\"category\": \"ORD-ID\"}",
            T.line("ORD-ID", "a twice = {DIGITS:4}", id: "ORD-ID/a")
        ]
        let changes = HeldOutCheck.changes(from: Data(Self.text(previous).utf8), to: Data(Self.text(current).utf8))
        var expected = HeldOutCheck.Changes()
        expected.added = ["ORD-ID/e"]
        expected.removed = ["ORD-ID/d"]
        expected.changed = ["ORD-ID/b", "ORD-ID/g"]
        expected.unchanged = ["ORD-ID/c", "ORD-ID/a"]
        expected.withoutIDNow = 1
        expected.withoutIDBefore = 1
        XCTAssertEqual(changes, expected)

        // Through the check: the previous delivery lacks one template, has another changed and one more.
        let setup = try makeSetup()
        let changed = T.line("TOK-GITHUB-CLASSIC", "the old key \(Synthetic.githubPrefix)⟦{ALNUM:30}⟧ is revoked",
                             id: "TOK-GITHUB-CLASSIC/h-bare-b", row: "bare")
        let gone = T.line("ORD-ID", "gone = {DIGITS:4}", id: "ORD-ID/h-gone")
        let earlier = [changed] + Array(Synthetic.lines[2...]) + [gone]
        let previousURL = setup.exchange.appendingPathComponent("previous.jsonl")
        let previousData = Data(Self.text(earlier).utf8)
        try previousData.write(to: previousURL)
        let printer = Printer()
        let made = environment(setup, printer: printer, previousPath: previousURL.path)
        XCTAssertEqual(HeldOutCheck.run(made), .checked(hashPrinted: false))
        XCTAssertTrue(printer.lines.contains("HELDOUT-CHECK changes: added 1, removed 1, changed 1, same 10, no ID 0"))
        let report = try String(contentsOf: setup.report, encoding: .utf8)
        let lines = report.components(separatedBy: "\n")
        let unchanged = Synthetic.lines[2...].map { line -> String in
            let id = line.components(separatedBy: "\"id\": \"")[1].components(separatedBy: "\"")[0]
            return "`" + id + "`"
        }
        let entries = [
            "- SHA-256 of the previous delivery's bytes: `\(HeldOutCheck.sha256(previousData))`",
            "- Added (1): `TOK-GITHUB-CLASSIC/h-bare-a`.",
            "- Removed (1): `ORD-ID/h-gone`.",
            "- Changed (1): `TOK-GITHUB-CLASSIC/h-bare-b`.",
            "- Unchanged (10): " + unchanged.joined(separator: ", ") + ".",
            "- Lines without a readable ID: 0 in this delivery, 0 in the previous one."
        ]
        for entry in entries {
            XCTAssertTrue(lines.contains(entry), entry)
        }
        XCTAssertFalse(report.contains("skipped:"))
    }

    /// Synthetic: a byte-order mark is removed only at the start of the file. One at the start of a later line stays,
    /// so that line has no readable ID, as TemplateFile reports it as an error.
    func testAByteOrderMarkIsRemovedOnlyAtTheStartOfTheFile() {
        let mark = "\u{FEFF}"
        let a = T.line("ORD-ID", "a = {DIGITS:4}", id: "ORD-ID/a")
        let b = T.line("ORD-ID", "b = {DIGITS:4}", id: "ORD-ID/b")
        let previous = Data(Self.text([mark + a, mark + b]).utf8)
        let current = Data(Self.text([a, b]).utf8)
        let changes = HeldOutCheck.changes(from: previous, to: current)
        var expected = HeldOutCheck.Changes()
        expected.added = ["ORD-ID/b"]
        expected.unchanged = ["ORD-ID/a"]
        expected.withoutIDBefore = 1
        XCTAssertEqual(changes, expected)
        XCTAssertEqual(TemplateFile.read(previous, split: .heldOut).errors.map(\.rule),
                       [.byteOrderMark, .byteOrderMark])
    }

    /// Synthetic: the hash line, laid out from a summary whose conditions all hold, carries the values the run log's
    /// corpus section records, under its field names, and they parse there. With any condition unmet, or no hash, it
    /// is withheld.
    func testTheHashLineCarriesTheCorpusSectionsValues() throws {
        let generated = generate(Synthetic.lines, development: Synthetic.developmentLines)
        let hash = try XCTUnwrap(generated.hash)
        func summary(_ unmet: [HeldOutCheck.Condition], _ result: CorpusResult) -> HeldOutCheck.Summary {
            HeldOutCheck.Summary(
                date: Self.today,
                seed: 7,
                commit: Self.commit,
                treeClean: true,
                deliveryDigest: HeldOutCheck.sha256(Data()),
                previousDigest: nil,
                generated: result,
                privacy: nil,
                changes: nil,
                unmet: unmet
            )
        }
        let ready = summary([], generated)
        XCTAssertTrue(ready.hashPrinted)
        let prefix = "HELDOUT-CHECK hash printed for the run log's corpus section: "
        let fields = "Held-out corpus hash \(hash); Seed 7; Generator commit \(Self.commit); Templates skipped as "
            + "overlapping the development split 1"
        XCTAssertEqual(HeldOutCheck.consoleLines(ready).last, prefix + fields)
        let values = [hash, "7", Self.commit, "1", "0", Self.today]
        let rows = zip(HeldOutLog.fieldNames, values).map { "| \($0) | \($1) |" }
        let log = HeldOutLog.head + rows + HeldOutLog.runsHead
        let corpus = try HeldOutLog.parse(Data(Self.text(log).utf8)).corpus
        XCTAssertEqual([corpus.hash, "\(corpus.seed)", corpus.generatorCommit, "\(corpus.skippedForOverlap)"],
                       Array(values.prefix(4)))
        let withheld = summary([.cleanTree], generated)
        XCTAssertFalse(withheld.hashPrinted)
        XCTAssertEqual(HeldOutCheck.consoleLines(withheld).last, "HELDOUT-CHECK hash withheld: clean-tree")
        let broken = generate(Synthetic.lines + [Synthetic.broken], development: Synthetic.developmentLines)
        XCTAssertNil(broken.hash)
        XCTAssertFalse(summary([], broken).hashPrinted)
        XCTAssertEqual(HeldOutCheck.consoleLines(summary([], broken)).last, "HELDOUT-CHECK hash withheld: ")
    }

    /// Synthetic: the console lines and the report's fixed text hold none of the generator's words of 8 letters or
    /// more, which word values draw from; a span holding one would otherwise make the strict check refuse.
    func testTheFixedTextHoldsNoLongWordOfTheWordList() throws {
        let setup = try makeSetup(lines: Synthetic.lines + [Synthetic.broken])
        let previous = setup.exchange.appendingPathComponent("previous.jsonl")
        try Data(Self.text(Synthetic.lines).utf8).write(to: previous)
        var texts: [String] = []
        let printers = [Printer(), Printer()]
        let runs = [
            environment(setup, printer: printers[0], previousPath: previous.path),
            environment(setup, printer: printers[1], status: nil, head: nil)
        ]
        for (made, printer) in zip(runs, printers) {
            XCTAssertEqual(HeldOutCheck.run(made), .checked(hashPrinted: false))
            texts += printer.lines
            texts.append(try String(contentsOf: setup.report, encoding: .utf8))
        }
        let clean = try makeSetup()
        let printer = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(clean, printer: printer)), .checked(hashPrinted: false))
        texts += printer.lines
        texts.append(try String(contentsOf: clean.report, encoding: .utf8))
        let long = WordList.words.filter { $0.unicodeScalars.count >= HeldOutPrivacy.length }
        XCTAssertGreaterThan(long.count, 100)
        for text in texts {
            for word in long {
                XCTAssertFalse(text.lowercased().contains(word), word)
            }
        }
    }

    // MARK: - Privacy of what is printed and written

    /// Synthetic: an ordinary template whose whole text is its own ID makes the report, which lists the ID as added
    /// since the previous delivery, hold a generated item text; one whose text is the console's fixed words makes a
    /// console line hold it. Each refuses with indices only, and nothing is written.
    func testGeneratedTextInTheReportOrOnTheConsoleRefuses() throws {
        let plant = T.line("ORD-ID", "ORD-ID/h-plant", id: "ORD-ID/h-plant")
        let setup = try makeSetup(lines: Synthetic.lines + [plant])
        let previous = setup.exchange.appendingPathComponent("previous.jsonl")
        try Data(Self.text(Synthetic.lines).utf8).write(to: previous)
        let reportPrefix = HeldOutCheck.noticePrefix + "the report would hold generated text (document 0 line "
        assertRefused(setup, { self.environment($0, printer: $1, previousPath: previous.path) }, reportPrefix,
                      prefixOnly: true, notice: "the report would hold generated text")
        // Without the previous delivery the ID is listed nowhere, and the report is written.
        XCTAssertEqual(HeldOutCheck.run(environment(setup, printer: Printer())), .checked(hashPrinted: false))
        try FileManager.default.removeItem(at: setup.report)

        let words = T.line("ORD-ID", "hash withheld", id: "ORD-ID/h-words")
        let clash = try makeSetup(lines: Synthetic.lines + [words])
        let consolePrefix = HeldOutCheck.noticePrefix + "a console line would hold held-out text (document "
        assertRefused(clash, { self.environment($0, printer: $1) }, consolePrefix, prefixOnly: true,
                      notice: "a console line would hold held-out text")
    }

    // MARK: - The public documents (owner decision, 2026-12-18)

    /// Synthetic; mocked git and date. A template whose literal piece is the held-out documents' own fixed wording is a
    /// dry-check collision when no public document holds the piece, or when the public documents hold only part of it.
    /// When they hold it, it is public, the dry check finds nothing and the report says so. The public documents are
    /// asked for with the provisional run log's commit (40 zeros when rev-parse fails) and today's date. A literal
    /// piece that a console line holds refuses the check unless the public documents hold it.
    func testALiteralPieceThePublicDocumentsHoldIsPublicInTheDryCheckAndOnTheConsole() throws {
        let piece = ": counts per category only"
        let wording = T.line("ORD-ID", "{DIGITS:7}" + piece, id: "ORD-ID/h-wording")
        let setup = try makeSetup(lines: Synthetic.lines + [wording])
        let unrelated: (String, String) -> [String]? = { _, _ in ["public\ncounts per category", "only"] }
        for publicDocuments in [nil, unrelated] {
            let printer = Printer()
            let outcome = HeldOutCheck.run(environment(setup, printer: printer, publicDocuments: publicDocuments))
            XCTAssertEqual(outcome, .checked(hashPrinted: false))
            let privacy = try XCTUnwrap(printer.lines.first { $0.hasPrefix("HELDOUT-CHECK privacy: ") })
            XCTAssertTrue(privacy.hasPrefix("HELDOUT-CHECK privacy: control passes; dry check hits: "), privacy)
            XCTAssertNotEqual(privacy, "HELDOUT-CHECK privacy: control passes; dry check hits: 0")
            XCTAssertTrue(printer.lines.last?.hasSuffix(", dry-check") == true)
            let report = try String(contentsOf: setup.report, encoding: .utf8)
            XCTAssertTrue(report.contains("\n- `ORD-ID/h-wording`: literal piece "), "the writer is told the template")
        }
        var asked: [[String]] = []
        let printer = Printer()
        let made = environment(setup, printer: printer, publicDocuments: { commit, date in
            asked.append([commit, date])
            return ["a public document\n- Wording" + piece + "."]
        })
        XCTAssertEqual(HeldOutCheck.run(made), .checked(hashPrinted: false))
        XCTAssertEqual(asked, [[Self.commit, Self.today]])
        XCTAssertTrue(printer.lines.contains("HELDOUT-CHECK privacy: control passes; dry check hits: 0"))
        XCTAssertEqual(printer.lines.last, "HELDOUT-CHECK hash withheld: size-targets, ordinary-items, indentation")
        let report = try String(contentsOf: setup.report, encoding: .utf8)
        XCTAssertTrue(report.components(separatedBy: "\n").contains("The dry document check found no collision."))
        // With another template that collides, the report names that one only: the search for the colliding
        // templates treats the public piece as public too.
        let cvv = T.line("OTHER", "a cvv ⟦{DIGITS:3}⟧ by the card", id: "OTHER/h-cvv", source: nil,
                         extra: Synthetic.shape("OTHER-CARD-CVV"))
        let mixed = try makeSetup(lines: Synthetic.lines + [wording, cvv])
        let wordingPublic: (String, String) -> [String]? = { _, _ in ["- Wording" + piece] }
        let mixedPrinter = Printer()
        let mixedEnvironment = environment(mixed, printer: mixedPrinter, publicDocuments: wordingPublic)
        XCTAssertEqual(HeldOutCheck.run(mixedEnvironment), .checked(hashPrinted: false))
        XCTAssertTrue(mixedPrinter.lines.last?.hasSuffix(", dry-check") == true)
        let mixedReport = try String(contentsOf: mixed.report, encoding: .utf8)
        let named = mixedReport.components(separatedBy: "\n").filter { $0.hasPrefix("- `") }
        XCTAssertEqual(named.count, 1)
        XCTAssertTrue(named.first?.hasPrefix("- `OTHER/h-cvv`: shape sentence ") == true, "\(named)")
        asked = []
        let failedHead = environment(setup, printer: Printer(), head: nil, publicDocuments: { commit, date in
            asked.append([commit, date])
            return ["- Wording" + piece]
        })
        XCTAssertEqual(HeldOutCheck.run(failedHead), .checked(hashPrinted: false))
        XCTAssertEqual(asked, [[HeldOutCheck.unknownCommit, Self.today]])
        // On the console: the piece " hash withheld" is on the last line.
        let console = T.line("ORD-ID", "{DIGITS:4} hash withheld", id: "ORD-ID/h-console")
        let clash = try makeSetup(lines: Synthetic.lines + [console])
        let consolePrefix = HeldOutCheck.noticePrefix + "a console line would hold held-out text (document "
        assertRefused(clash, { self.environment($0, printer: $1) }, consolePrefix, prefixOnly: true,
                      notice: "a console line would hold held-out text")
        let partly: (String, String) -> [String]? = { _, _ in ["hash withheld"] }
        assertRefused(clash, { self.environment($0, printer: $1, publicDocuments: partly) }, consolePrefix,
                      prefixOnly: true, notice: "a console line would hold held-out text")
        let whole = Printer()
        let wholePublic: (String, String) -> [String]? = { _, _ in ["public: hash withheld"] }
        let wholeEnvironment = environment(clash, printer: whole, publicDocuments: wholePublic)
        XCTAssertEqual(HeldOutCheck.run(wholeEnvironment), .checked(hashPrinted: false))
        XCTAssertEqual(whole.lines.last, "HELDOUT-CHECK hash withheld: size-targets, ordinary-items, indentation")
    }

    /// Synthetic. The search for the colliding templates counts a literal piece that the public documents hold as
    /// public, as the dry check does: on a line that holds both a template's ID and its public piece, only the ID
    /// counts; with no public document, both do.
    func testTheCollidingTemplatesCountAPublicPieceAsPublic() throws {
        let piece = ": counts per category only"
        let file = T.read([T.line("ORD-ID", "{DIGITS:7}" + piece, id: "ORD-ID/h-wording")], split: .heldOut)
        XCTAssertEqual(file.errors, [])
        let documents = ["heading\n- Wording" + piece + " beside ORD-ID/h-wording"]
        let publicText = HeldOutPrivacy.PublicText(documents: ["- Wording" + piece])
        let check = HeldOutPrivacy.check(documents: documents, items: [], templates: file.templates, outputs: [],
                                         publicText: publicText)
        XCTAssertEqual(check.findings, [.init(document: 0, line: 1, kind: .templateID)])
        var expected = [Int](repeating: 0, count: HeldOutPrivacy.Kind.allCases.count)
        expected[HeldOutPrivacy.Kind.templateID.rawValue] = 1
        let colliding = HeldOutCheck.collidingTemplates(documents: documents, findings: check.findings, items: [],
                                                        templates: file.templates, publicText: publicText)
        XCTAssertEqual(colliding.map(\.template.id), ["ORD-ID/h-wording"])
        XCTAssertEqual(colliding.first?.counts, expected)
        let strict = HeldOutCheck.collidingTemplates(documents: documents, findings: check.findings, items: [],
                                                     templates: file.templates, publicText: .none)
        expected[HeldOutPrivacy.Kind.literalPiece.rawValue] = 1
        XCTAssertEqual(strict.first?.counts, expected)
    }

    /// Synthetic; mocked. The public documents are laid out at most once per check, and only when a check needs them:
    /// once for a delivery without errors, whose privacy checks run; never for a delivery with errors whose console
    /// lines hold no literal piece; and once for one whose console lines hold a piece, which they then make public.
    /// When they cannot be laid out where they are needed, the check refuses with a notice.
    func testThePublicDocumentsAreLaidOutOnlyWhenACheckNeedsThem() throws {
        var calls = 0
        let counted: (String, String) -> [String]? = { _, _ in
            calls += 1
            return ["public: hash withheld"]
        }
        let clean = try makeSetup()
        XCTAssertEqual(HeldOutCheck.run(environment(clean, printer: Printer(), publicDocuments: counted)),
                       .checked(hashPrinted: false))
        XCTAssertEqual(calls, 1)
        let broken = try makeSetup(lines: Synthetic.lines + [Synthetic.broken])
        calls = 0
        let brokenPrinter = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(broken, printer: brokenPrinter, publicDocuments: counted)),
                       .checked(hashPrinted: false))
        XCTAssertTrue(brokenPrinter.lines.contains("HELDOUT-CHECK privacy: not run (the file has errors)"))
        XCTAssertEqual(calls, 0)
        let console = T.line("ORD-ID", "{DIGITS:4} hash withheld", id: "ORD-ID/h-console")
        let both = try makeSetup(lines: Synthetic.lines + [Synthetic.broken, console])
        let consolePrefix = HeldOutCheck.noticePrefix + "a console line would hold held-out text (document "
        assertRefused(both, { self.environment($0, printer: $1) }, consolePrefix, prefixOnly: true,
                      notice: "a console line would hold held-out text")
        calls = 0
        let bothPrinter = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(both, printer: bothPrinter, publicDocuments: counted)),
                       .checked(hashPrinted: false))
        XCTAssertEqual(calls, 1)
        XCTAssertTrue(bothPrinter.lines.last?.hasPrefix("HELDOUT-CHECK hash withheld: errors, ") == true)
        // Not laid out where they are needed: a refusal with a notice; where they are not needed, nothing changes.
        let reason = "the public documents could not be laid out from the development split"
        let none: (String, String) -> [String]? = { _, _ in nil }
        for setup in [clean, both] {
            assertRefused(setup, { self.environment($0, printer: $1, publicDocuments: none) },
                          HeldOutCheck.noticePrefix + reason, notice: reason)
        }
        XCTAssertEqual(HeldOutCheck.run(environment(broken, printer: Printer(), publicDocuments: none)),
                       .checked(hashPrinted: false))
    }

    /// Synthetic; mocked git and date; the public documents laid out by the real function from a synthetic development
    /// split in a temporary stand-in repository. The dry check lays the documents out from the stand-in that masks
    /// every item as well as from the one that leaves every item as it is, so a literal piece equal to wording that
    /// only masked templates print is checked before the hash is recorded. A known gap with 10 templates prints "every
    /// one of 10 templates masked; closed only if…", which the development split (3 templates per gap) never prints:
    /// the check withholds the hash for the dry check and names that template, and only it, in the report. A piece
    /// equal to the covered wording "no template missed in 1 templates", which the development split's masked layout
    /// also prints, is public with the public documents, and a collision without them.
    func testWordingThatOnlyMaskedTemplatesPrintIsCheckedBeforeTheHash() throws {
        let claimed = " no template missed in 1 templates"
        let closed = "; closed only if this split was written after the fix"
        let claimedLine = T.line("ORD-ID", "{DIGITS:7}" + claimed, id: "ORD-ID/h-claimed")
        let moreSSN = ["delta", "echo", "foxtrot", "golf", "hotel", "india", "juliet"].map { word in
            T.line("GAP-ID-SSN", "ssn \(word): ⟦{SSN}⟧", id: "GAP-ID-SSN/h-\(word)", extra: Synthetic.one)
        }
        let lines = Synthetic.lines + moreSSN + [
            claimedLine,
            T.line("ORD-ID", "{DIGITS:7}" + closed, id: "ORD-ID/h-closed")
        ]
        let setup = try makeSetup(lines: lines)
        XCTAssertEqual(setup.file.errors, [])
        let root = try makePublicRoot(Synthetic.publicDevelopmentLines)
        let publicDocuments: (String, String) -> [String]? = { commit, date in
            HeldOutRun.publicDocuments(repositoryRoot: root, commit: commit, date: date)
        }
        let laidOut = try XCTUnwrap(publicDocuments(Self.commit, Self.today))
        XCTAssertTrue(laidOut.contains { HarnessFixtures.containsScalars($0, claimed) })
        XCTAssertFalse(laidOut.contains { HarnessFixtures.containsScalars($0, "closed only if") })
        let printer = Printer()
        let outcome = HeldOutCheck.run(environment(setup, printer: printer, publicDocuments: publicDocuments))
        XCTAssertEqual(outcome, .checked(hashPrinted: false))
        let privacy = try XCTUnwrap(printer.lines.first { $0.hasPrefix("HELDOUT-CHECK privacy: ") })
        XCTAssertEqual(privacy, "HELDOUT-CHECK privacy: control passes; dry check hits: 1")
        XCTAssertEqual(printer.lines.last, "HELDOUT-CHECK hash withheld: size-targets, ordinary-items, indentation, "
            + "dry-check")
        let generated = generate(lines, development: Synthetic.developmentLines)
        assertConsoleHoldsCountsOnly(printer.lines, templates: setup.file.templates, items: generated.items)
        let report = try String(contentsOf: setup.report, encoding: .utf8)
        let named = report.components(separatedBy: "\n").filter { $0.hasPrefix("- `") }
        XCTAssertEqual(named, ["- `ORD-ID/h-closed`: literal piece 1."])
        // The covered wording alone: public with the public documents, so the dry check passes; a collision, named in
        // the report, without them.
        let claimedOnly = try makeSetup(lines: Synthetic.lines + [claimedLine])
        let publicPrinter = Printer()
        let publicOutcome = HeldOutCheck.run(environment(claimedOnly, printer: publicPrinter,
                                                         publicDocuments: publicDocuments))
        XCTAssertEqual(publicOutcome, .checked(hashPrinted: false))
        XCTAssertTrue(publicPrinter.lines.contains("HELDOUT-CHECK privacy: control passes; dry check hits: 0"))
        XCTAssertEqual(publicPrinter.lines.last, "HELDOUT-CHECK hash withheld: size-targets, ordinary-items, "
            + "indentation")
        let strictPrinter = Printer()
        XCTAssertEqual(HeldOutCheck.run(environment(claimedOnly, printer: strictPrinter)), .checked(hashPrinted: false))
        XCTAssertTrue(strictPrinter.lines.last?.hasSuffix(", dry-check") == true)
        let strictReport = try String(contentsOf: claimedOnly.report, encoding: .utf8)
        let strictNamed = strictReport.components(separatedBy: "\n").filter { $0.hasPrefix("- `") }
        XCTAssertEqual(strictNamed.count, 1)
        XCTAssertTrue(strictNamed.first?.hasPrefix("- `ORD-ID/h-claimed`: literal piece ") == true, "\(strictNamed)")
    }

    func testTheReportEscapesLineBreaksAndControlCharacters() {
        XCTAssertEqual(HeldOutCheck.escaped("a\nb\tc\u{2028}d\u{85}e"), "a\\u{a}b\\u{9}c\\u{2028}d\\u{85}e")
        XCTAssertEqual(HeldOutCheck.escaped("ORD-ID/plain é"), "ORD-ID/plain é")
    }

    /// The check's source text names no redaction function or module and does not touch the held-out run log.
    func testTheChecksSourceNamesNoRedactorAndNoRunLog() throws {
        let folder = T.repositoryRoot.appendingPathComponent("Tests/RedactionBenchmarkTests")
        // Joined at run time, so that this file's own text holds none of them.
        let modules = ["Nexus" + "Capture", "Nexus" + "Intelligence"]
        let redaction = modules + [
            "Real" + "Paths", "Screen" + "Privacy", "Pro" + "mpt", "Transcript" + "Excerpt", "HeldOut" + "Scoring",
            "O" + "CR", "Harness" + ".score", "redactor" + "(for"
        ]
        let runLog = ["heldout" + "-runs", "relative" + "Path", "HeldOutLog" + ".append", "HeldOutLog" + ".parse"]
        let files = ["Harness/HeldOutCheck.swift", "HeldOutCheckRunTests.swift", "HeldOutCheckTests.swift"]
        for (index, file) in files.enumerated() {
            let source = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
            XCTAssertTrue(source.hasPrefix("// Copyright (c) 2026 Vineet Bhatt\n"), file)
            for name in redaction {
                XCTAssertFalse(source.contains(name), "\(file) names \(name)")
            }
            XCTAssertFalse(GeneratorImportTests.importedModules(source).contains(where: modules.contains), file)
            // The test file locates the real run log to check that it stays unchanged; the other two never name it.
            if index < 2 {
                for name in runLog {
                    XCTAssertFalse(source.contains(name), "\(file) names \(name)")
                }
            }
        }
        // Control: the same search finds the names where they are.
        let realPaths = try String(contentsOf: folder.appendingPathComponent("Harness/Real" + "Paths.swift"),
                                   encoding: .utf8)
        XCTAssertTrue(redaction.filter { realPaths.contains($0) }.count >= 4)
        let heldOut = try String(contentsOf: folder.appendingPathComponent("Harness/HeldOut.swift"), encoding: .utf8)
        XCTAssertTrue(heldOut.contains("HeldOut" + "Scoring"))
        XCTAssertTrue(heldOut.contains("HeldOutLog" + ".append"))
    }

    func testTheOptInCheckSkipsWithoutItsVariable() throws {
        let variable = HeldOutCheckRunTests.modeVariable
        XCTAssertEqual(variable, "NEXUS_BENCH_HELDOUT_CHECK")
        XCTAssertEqual(
            [HeldOutCheck.templatesVariable, HeldOutCheck.seedVariable, HeldOutCheck.reportVariable,
             HeldOutCheck.previousVariable],
            [variable + "_TEMPLATES", variable + "_SEED", variable + "_REPORT", variable + "_PREVIOUS"]
        )
        let off: [[String: String]] = [
            [:], [variable: ""], [variable: "0"], [variable: "true"], [variable: " 1"], [variable: "1 "],
            [variable: "01"], [HeldOutRunTests.modeVariable: "1"], [HeldOutCheck.templatesVariable: "1"]
        ]
        for environment in off {
            XCTAssertFalse(HeldOutCheckRunTests.isEnabled(environment))
            XCTAssertThrowsError(try HeldOutCheckRunTests.requireEnabled(environment)) { error in
                XCTAssertTrue(error is XCTSkip)
            }
        }
        XCTAssertTrue(HeldOutCheckRunTests.isEnabled([variable: "1"]))
        XCTAssertNoThrow(try HeldOutCheckRunTests.requireEnabled([variable: "1"]))
    }

    // MARK: - Helpers

    /// The rows with a size target: every covered row, known gap and ordinary category of Appendix A.
    private static var targetRowCounts: (all: Int, covered: Int, knownGap: Int, ordinary: Int) {
        let covered = Categories.covered.count + Categories.covered.filter(Categories.hasTwoRows).count
        let knownGap = Categories.knownGap.count
        let ordinary = Categories.ordinary.count
        return (covered + knownGap + ordinary, covered, knownGap, ordinary)
    }

    /// A mutable copy of `HeldOutCheck.Facts`, for changing one field at a time.
    private struct MutableFacts {
        var errors: Int
        var unmetTargets: Int?
        var ordinaryItems: Int?
        var unindentedCategories: Int?
        var emailSharesNotMet: Int?
        var controlPasses: Bool?
        var dryCollisions: Int?
        var treeClean: Bool?
        var commitKnown: Bool

        init(_ facts: HeldOutCheck.Facts) {
            errors = facts.errors
            unmetTargets = facts.unmetTargets
            ordinaryItems = facts.ordinaryItems
            unindentedCategories = facts.unindentedCategories
            emailSharesNotMet = facts.emailSharesNotMet
            controlPasses = facts.controlPasses
            dryCollisions = facts.dryCollisions
            treeClean = facts.treeClean
            commitKnown = facts.commitKnown
        }

        var made: HeldOutCheck.Facts {
            HeldOutCheck.Facts(
                errors: errors,
                unmetTargets: unmetTargets,
                ordinaryItems: ordinaryItems,
                unindentedCategories: unindentedCategories,
                emailSharesNotMet: emailSharesNotMet,
                controlPasses: controlPasses,
                dryCollisions: dryCollisions,
                treeClean: treeClean,
                commitKnown: commitKnown
            )
        }
    }

    private static func text(_ lines: [String]) -> String {
        lines.joined(separator: "\n") + "\n"
    }

    /// Error counts by rule in the order each first appears, as the console writes them.
    private func ruleCounts(_ errors: [TemplateError]) -> String {
        var rules: [TemplateRule] = []
        for error in errors where !rules.contains(error.rule) {
            rules.append(error.rule)
        }
        return rules.map { rule in
            "\(rule.rawValue) \(errors.filter { $0.rule == rule }.count)"
        }.joined(separator: ", ")
    }

    private func generate(_ lines: [String], development: [String]) -> CorpusResult {
        let file = TemplateFile.read(Data(Self.text(lines).utf8), split: .heldOut)
        let developmentFile = TemplateFile.read(Data(Self.text(development).utf8), split: .development)
        return CorpusGenerator.generate(
            file,
            split: .heldOut,
            seed: 7,
            development: developmentFile.templates,
            fixture: .none
        )
    }

    /// A temporary stand-in repository root holding `developmentLines` as its development templates and a one-line
    /// project-source fixture, at their fixed places, for `HeldOutRun.publicDocuments`.
    private func makePublicRoot(_ developmentLines: [String]) throws -> URL {
        let root = temporary.appendingPathComponent("public-root-" + UUID().uuidString, isDirectory: true)
        let templatesURL = root.appendingPathComponent(HeldOutRunTests.developmentTemplatesPath)
        let fixtureURL = root.appendingPathComponent(Fixture.relativePath)
        for folder in [templatesURL, fixtureURL].map({ $0.deletingLastPathComponent() }) {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try Data(Self.text(developmentLines).utf8).write(to: templatesURL)
        try Data("let total = items.count\n".utf8).write(to: fixtureURL)
        return root
    }

    private func makeSetup(
        lines: [String] = Synthetic.lines,
        developmentLines: [String] = Synthetic.developmentLines
    ) throws -> Setup {
        let folder = temporary.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let root = folder.appendingPathComponent("repo", isDirectory: true)
        let exchange = folder.appendingPathComponent("exchange", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: exchange, withIntermediateDirectories: true)
        let developmentData = Data(Self.text(developmentLines).utf8)
        let development = root.appendingPathComponent("dev-templates.jsonl")
        try developmentData.write(to: development)
        let deliveryData = Data(Self.text(lines).utf8)
        let templates = exchange.appendingPathComponent("heldout-templates.jsonl")
        try deliveryData.write(to: templates)
        let developmentFile = TemplateFile.read(developmentData, split: .development)
        XCTAssertEqual(developmentFile.errors, [])
        return Setup(
            root: root,
            development: development,
            exchange: exchange,
            templates: templates,
            report: exchange.appendingPathComponent("check-report.md"),
            file: TemplateFile.read(deliveryData, split: .heldOut),
            developmentFile: developmentFile
        )
    }

    private func environment(
        _ setup: Setup,
        printer: Printer,
        /// nil uses the setup's value; `.some(nil)` leaves the variable unset.
        templatesPath: String?? = nil,
        seed: String?? = nil,
        reportPath: String?? = nil,
        previousPath: String? = nil,
        status: String? = "",
        head: String? = HeldOutCheckTests.commit + "\n",
        today: String = HeldOutCheckTests.today,
        /// nil keeps the environment's default, no public document.
        publicDocuments: ((String, String) -> [String]?)? = nil
    ) -> HeldOutCheck.Environment {
        var made = HeldOutCheck.Environment(
            repositoryRoot: setup.root,
            developmentTemplates: setup.development,
            templatesPath: templatesPath ?? setup.templates.path,
            seed: seed ?? Synthetic.seed,
            reportPath: reportPath ?? setup.report.path,
            previousPath: previousPath,
            git: { query in
                switch query {
                case .statusPorcelain:
                    return status
                case .head:
                    return head
                }
            },
            today: { today },
            output: { printer.lines.append($0) }
        )
        if let publicDocuments {
            made.publicDocuments = publicDocuments
        }
        return made
    }

    /// Runs the check and asserts that it refused with `expected` (or a message starting with it), printed that one
    /// line and nothing else, and put no temporary path in the message. With no `notice`, it wrote no report; with
    /// one, the report file holds exactly the refusal notice with that reason, which this then removes.
    private func assertRefused(
        _ setup: Setup,
        _ make: (Setup, Printer) -> HeldOutCheck.Environment,
        _ expected: String,
        prefixOnly: Bool = false,
        notice: String? = nil,
        line: UInt = #line
    ) {
        let printer = Printer()
        let outcome = HeldOutCheck.run(make(setup, printer))
        guard case .refused(let message) = outcome else {
            XCTFail("expected a refusal, got \(outcome)", line: line)
            return
        }
        XCTAssertTrue(prefixOnly ? message.hasPrefix(expected) : message == expected, message, line: line)
        XCTAssertEqual(printer.lines, [message], line: line)
        XCTAssertFalse(message.contains(temporary.lastPathComponent), line: line)
        XCTAssertFalse(message.contains("/h-"), line: line)
        guard let notice else {
            XCTAssertFalse(FileManager.default.fileExists(atPath: setup.report.path), "a report was written",
                           line: line)
            return
        }
        let written = try? String(contentsOf: setup.report, encoding: .utf8)
        XCTAssertEqual(written, HeldOutCheck.refusalNotice(notice), line: line)
        XCTAssertFalse(written?.contains("/") ?? true, "the notice holds a path or an ID", line: line)
        try? FileManager.default.removeItem(at: setup.report)
    }

    /// Every line starts `HELDOUT-CHECK ` and holds no template ID (searched for each), and the strict privacy check
    /// finds no item text, span, shape or literal piece in it.
    private func assertConsoleHoldsCountsOnly(
        _ lines: [String],
        templates: [Template],
        items: [CorpusItem],
        line: UInt = #line
    ) {
        XCTAssertFalse(lines.isEmpty, line: line)
        for text in lines {
            XCTAssertTrue(text.hasPrefix(HeldOutCheck.linePrefix), line: line)
            XCTAssertFalse(text.contains("/"), "a console line holds a slash", line: line)
            for template in templates {
                XCTAssertFalse(HarnessFixtures.containsScalars(text, template.id), line: line)
            }
            XCTAssertFalse(HarnessFixtures.containsScalars(text, Synthetic.overlapID), line: line)
        }
        let check = HeldOutPrivacy.check(documents: lines, items: items, templates: templates, outputs: [])
        XCTAssertEqual(check.findings, [], line: line)
    }
}
