// Copyright (c) 2026 Vineet Bhatt
// The held-out check (held-out writer plan, step 2): an opt-in check of the writer's delivery before its hash is
// recorded (PROTOCOL.md, "Held-out split", "Size, fixed now", "Tied to the generator" and "No overlap with
// development"; TEMPLATE_FORMAT.md, "Generation", "Item checks" and "Errors and reports", with "Held-out errors").
//
// It generates the held-out split from the delivery exactly as held-out mode does, and scores nothing: no redaction
// function is linked, called or named here, and HeldOutCheckTests reads this file's text to check it. It prints
// counts only, on lines that start `HELDOUT-CHECK `, and writes what the writer needs (each error's line, template
// ID, rule and detail; the rows below target; the redraws; the collisions; the changes since the previous delivery)
// to a report file in the writer's exchange folder, outside the repository. It never says which templates were
// skipped as overlapping the development split: their IDs are never listed as skipped, and where the report lists
// the writer's own IDs (changes, equal skeletons, collisions) a skipped template is listed like any other, since
// leaving it out would name it. It never reads or writes the held-out run log, and prints the corpus hash only when
// every condition of `unmet` holds.
//
// Privacy: before anything is written or printed, the console lines are checked with HeldOutPrivacy's strict check
// against the generated items and the delivery's templates, and the report against the generated item texts, span
// texts and span runs. Any finding refuses, with indices only. As in held-out mode, a literal piece of the delivery's
// markup that occurs inside a public document (laid out from the development split only; HeldOutRun.publicDocuments)
// is public: the dry check and the console check do not search for it (owner decision, 2026-12-18).
//
// The report file: the check replaces an existing file only when it is empty or starts with the report's heading
// line, so it never overwrites a file it did not write. A refusal while the inputs are checked touches no file; a
// refusal after that replaces the report with a short notice of fixed words (the heading and the reason), so that an
// earlier report is never read as the current one.

import CryptoKit
import Foundation

enum HeldOutCheck {
    static let linePrefix = "HELDOUT-CHECK "
    /// A refusal while the inputs are checked: the report file is not touched.
    static let refusalPrefix = linePrefix + "refused; no report was written and nothing else is printed: "
    /// A refusal once the inputs are valid: the report file now holds only the refusal notice.
    static let noticePrefix = linePrefix + "refused; the report holds only a refusal notice and nothing else is "
        + "printed: "
    /// A refusal once the inputs are valid, when the refusal notice could not be written either.
    static let noNoticePrefix = linePrefix + "refused; the refusal notice could not be written, so the report file "
        + "may hold an earlier report, and nothing else is printed: "
    /// The report's first line. An existing report file is replaced only when it is empty or starts with this line.
    static let reportHeading = "# Held-out check report"
    static let templatesVariable = "NEXUS_BENCH_HELDOUT_CHECK_TEMPLATES"
    static let seedVariable = "NEXUS_BENCH_HELDOUT_CHECK_SEED"
    static let reportVariable = "NEXUS_BENCH_HELDOUT_CHECK_REPORT"
    static let previousVariable = "NEXUS_BENCH_HELDOUT_CHECK_PREVIOUS"
    /// PROTOCOL.md, "Size, fixed now": the held-out split's ordinary items in all. Appendix A states no smaller count.
    static let ordinaryItemsNeeded = 1_000
    /// The commit the provisional run log of the dry check carries when git rev-parse HEAD fails.
    static let unknownCommit = String(repeating: "0", count: 40)

    struct Environment {
        let repositoryRoot: URL
        let developmentTemplates: URL
        /// The four variables as set, or nil when unset.
        let templatesPath: String?
        let seed: String?
        let reportPath: String?
        let previousPath: String?
        /// The standard output of git with the query's arguments in the repository root, or nil when it fails.
        let git: (HeldOutRun.GitQuery) -> String?
        /// Today's date, YYYY-MM-DD.
        let today: () -> String
        let output: (String) -> Void
        /// The public documents for the dry check's commit and today's date, or nil when they cannot be laid out,
        /// which refuses the check. A literal piece of the delivery's markup found in them is public, and neither the
        /// dry check nor the console check searches for it. The opt-in check gives
        /// `HeldOutRun.publicDocuments(repositoryRoot:commit:date:)`; the default, no document, leaves every piece to
        /// be searched, and the default tests give their own.
        var publicDocuments: (_ commit: String, _ date: String) -> [String]? = { _, _ in [] }
        /// A file's bytes, or nil when it cannot be read.
        var read: (URL) -> Data? = { url in
            try? Data(contentsOf: url)
        }
        /// Writes the report atomically; false when it could not be written.
        var write: (Data, URL) -> Bool = { data, url in
            (try? data.write(to: url, options: .atomic)) != nil
        }
    }

    enum Outcome: Equatable {
        /// Refused: the one refusal line was printed. A refusal while the inputs are checked writes nothing; a later
        /// one replaces the report with the refusal notice, so that an earlier report is never read as current.
        case refused(String)
        /// Checked: the report was written and the counts printed, with the hash or "hash withheld:".
        case checked(hashPrinted: Bool)
    }

    // MARK: - The conditions for printing the hash

    /// The conditions, by the fixed names the console and the report give them.
    enum Condition: Int, CaseIterable {
        case errors
        case targets
        case ordinaryItems
        case indentation
        case emailShares
        case privacyControl
        case dryCheck
        case cleanTree
        case commit

        var name: String {
            switch self {
            case .errors:
                return "errors"
            case .targets:
                return "size-targets"
            case .ordinaryItems:
                return "ordinary-items"
            case .indentation:
                return "indentation"
            case .emailShares:
                return "email-shares"
            case .privacyControl:
                return "privacy-control"
            case .dryCheck:
                return "dry-check"
            case .cleanTree:
                return "clean-tree"
            case .commit:
                return "head-commit"
            }
        }

        /// What the condition asks, for the writer's report.
        var meaning: String {
            switch self {
            case .errors:
                return "the file has no error"
            case .targets:
                return "every covered row, known gap and ordinary category meets its Appendix A target"
            case .ordinaryItems:
                return "at least 1,000 ordinary items in all"
            case .indentation:
                return "every ordinary category has an item that starts with a space or tab"
            case .emailShares:
                return "every upper-case EMAIL share is met"
            case .privacyControl:
                return "the privacy check's control passes"
            case .dryCheck:
                return "no held-out text collides with the documents of a held-out run"
            case .cleanTree:
                return "the repository's working tree is clean (the owner's side)"
            case .commit:
                return "the repository's HEAD commit can be read (the owner's side)"
            }
        }
    }

    /// What the conditions are decided on. A nil value was not checked, and fails its condition.
    struct Facts: Equatable {
        let errors: Int
        /// Rows with a size target (covered, known-gap and ordinary) that do not meet it.
        let unmetTargets: Int?
        let ordinaryItems: Int?
        let unindentedCategories: Int?
        let emailSharesNotMet: Int?
        let controlPasses: Bool?
        let dryCollisions: Int?
        let treeClean: Bool?
        let commitKnown: Bool
    }

    /// The conditions that do not hold, in `Condition` order. The hash is printed only when there are none.
    static func unmet(_ facts: Facts) -> [Condition] {
        var unmet: [Condition] = []
        if facts.errors != 0 {
            unmet.append(.errors)
        }
        if facts.unmetTargets != 0 {
            unmet.append(.targets)
        }
        if (facts.ordinaryItems ?? 0) < ordinaryItemsNeeded {
            unmet.append(.ordinaryItems)
        }
        if facts.unindentedCategories != 0 {
            unmet.append(.indentation)
        }
        if facts.emailSharesNotMet != 0 {
            unmet.append(.emailShares)
        }
        if facts.controlPasses != true {
            unmet.append(.privacyControl)
        }
        if facts.dryCollisions != 0 {
            unmet.append(.dryCheck)
        }
        if facts.treeClean != true {
            unmet.append(.cleanTree)
        }
        if !facts.commitKnown {
            unmet.append(.commit)
        }
        return unmet
    }

    // MARK: - The check

    static func run(_ environment: Environment) -> Outcome {
        // 1. The inputs. A refusal here touches no file.
        let inputs: Inputs
        switch validatedInputs(environment) {
        case .success(let valid):
            inputs = valid
        case .failure(let refusal):
            let line = refusalPrefix + refusal.message
            environment.output(line)
            return .refused(line)
        }
        // From here on the report path is valid, so a refusal replaces the report with a notice of fixed words: its
        // reason, never a path or anything from the delivery.
        func refuse(_ message: String, notice reason: String) -> Outcome {
            let written = environment.write(Data(refusalNotice(reason).utf8), inputs.report)
            let line = (written ? noticePrefix : noNoticePrefix) + message
            environment.output(line)
            return .refused(line)
        }
        // Today's date and the files.
        let date = environment.today()
        guard HeldOutLog.isDate(date) else {
            let reason = "today's date is not a YYYY-MM-DD date"
            return refuse(reason, notice: reason)
        }
        guard let developmentData = environment.read(environment.developmentTemplates) else {
            let reason = "the development templates cannot be read"
            return refuse(reason, notice: reason)
        }
        let development = TemplateFile.read(developmentData, split: .development)
        guard development.errors.isEmpty, !development.templates.isEmpty else {
            return refuse("the development templates have \(development.errors.count) errors or no template",
                          notice: "the development templates have errors or no template")
        }
        guard let delivery = environment.read(inputs.templates) else {
            return refuse("\(templatesVariable) names a file that cannot be read",
                          notice: "the delivery cannot be read")
        }
        var previous: Data?
        if let url = inputs.previous {
            guard let data = environment.read(url) else {
                return refuse("\(previousVariable) names a file that cannot be read",
                              notice: "the previous delivery cannot be read")
            }
            previous = data
        }
        // 2. The split, generated as held-out mode generates it.
        let file = TemplateFile.read(delivery, split: .heldOut)
        let generated = CorpusGenerator.generate(
            file,
            split: .heldOut,
            seed: inputs.seed,
            development: development.templates,
            fixture: .none
        )
        // 3. Git, whose HEAD the dry check's provisional run log carries.
        let treeClean = environment.git(.statusPorcelain).map(\.isEmpty)
        let commit = environment.git(.head).flatMap(HeldOutRun.commitHash)
        // 4. Held-out mode's privacy checks, so that a clash goes back to the writer before the hash is recorded. A
        // literal piece that the public documents (for the provisional run log's commit and today's date) hold is
        // public, in these checks and in the console check below. Laying them out takes about as long as the dry
        // check's documents, so it is done once, and only when a check needs them: for the privacy checks, which run
        // on a delivery without errors, and otherwise only when the console check finds a literal piece, the one kind
        // of finding they can remove. The checks find what they would find with the documents laid out every time.
        var laidOut: HeldOutPrivacy.PublicText?
        func publicText() -> HeldOutPrivacy.PublicText? {
            if laidOut == nil, let documents = environment.publicDocuments(commit ?? unknownCommit, date) {
                laidOut = HeldOutPrivacy.PublicText(documents: documents)
            }
            return laidOut
        }
        let notLaidOut = "the public documents could not be laid out from the development split"
        var privacy: PrivacyFindings?
        if generated.errors.isEmpty, generated.hash != nil {
            guard let text = publicText() else {
                return refuse(notLaidOut, notice: notLaidOut)
            }
            privacy = privacyFindings(
                generated,
                file: file,
                seed: inputs.seed,
                commit: commit,
                date: date,
                publicText: text
            )
        }
        // 5. The changes since the previous delivery, and the conditions.
        let known = facts(generated, privacy: privacy, treeClean: treeClean, commit: commit)
        let summary = Summary(
            date: date,
            seed: inputs.seed,
            commit: commit,
            treeClean: treeClean,
            deliveryDigest: sha256(delivery),
            previousDigest: previous.map(sha256),
            generated: generated,
            privacy: privacy,
            changes: previous.map { changes(from: $0, to: delivery) },
            unmet: unmet(known)
        )
        // 6. Both texts are checked before the report is written or anything is printed.
        let lines = consoleLines(summary)
        let report = reportText(summary)
        let items = generated.items
        func checkConsole(_ text: HeldOutPrivacy.PublicText) -> HeldOutPrivacy.Result {
            HeldOutPrivacy.check(
                documents: lines,
                items: items,
                templates: file.templates,
                outputs: [],
                publicText: text
            )
        }
        var consoleCheck = checkConsole(laidOut ?? .none)
        if laidOut == nil, consoleCheck.findings.contains(where: { $0.kind == .literalPiece }) {
            guard let text = publicText() else {
                return refuse(notLaidOut, notice: notLaidOut)
            }
            consoleCheck = checkConsole(text)
        }
        guard consoleCheck.findings.isEmpty else {
            return refuse("a console line would hold held-out text (" + consoleCheck.indices + ")",
                          notice: "a console line would hold held-out text")
        }
        let reportCheck = HeldOutPrivacy.check(documents: [report], items: items, templates: [], outputs: [])
        guard reportCheck.findings.isEmpty else {
            return refuse("the report would hold generated text (" + reportCheck.indices + ")",
                          notice: "the report would hold generated text")
        }
        guard environment.write(Data(report.utf8), inputs.report) else {
            let reason = "the report could not be written"
            return refuse(reason, notice: reason)
        }
        for line in lines {
            environment.output(line)
        }
        return .checked(hashPrinted: summary.hashPrinted)
    }

    // MARK: - Inputs

    struct Inputs {
        let templates: URL
        let seed: UInt64
        let report: URL
        let previous: URL?
    }

    /// The four variables, checked in order (the delivery, the seed, the previous delivery, then the report, so that
    /// the report path is valid only once every input is); the first that is wrong refuses the check, by a message
    /// that names the variable and never the path.
    static func validatedInputs(_ environment: Environment) -> Result<Inputs, HeldOutRun.Refusal> {
        let root = environment.repositoryRoot
        let templates: URL
        switch HeldOutRun.templatesLocation(environment.templatesPath, root: root, variable: templatesVariable) {
        case .success(let url):
            templates = url
        case .failure(let refusal):
            return .failure(refusal)
        }
        let seed: UInt64
        switch seedValue(environment.seed) {
        case .success(let value):
            seed = value
        case .failure(let refusal):
            return .failure(refusal)
        }
        var previous: URL?
        if let path = environment.previousPath {
            guard !path.isEmpty else {
                return .failure(HeldOutRun.Refusal(message: "\(previousVariable) is set but empty; leave it unset "
                    + "when there is no previous delivery"))
            }
            switch HeldOutRun.templatesLocation(path, root: root, variable: previousVariable) {
            case .success(let url):
                previous = url
            case .failure(let refusal):
                return .failure(refusal)
            }
        }
        let report: URL
        switch reportLocation(environment.reportPath, root: root) {
        case .success(let url):
            report = url
        case .failure(let refusal):
            return .failure(refusal)
        }
        let reportIdentity = identity(report.path)
        let deliveries = [templates] + (previous.map { [$0] } ?? [])
        if let reportIdentity, deliveries.contains(where: { identity($0.path) == reportIdentity }) {
            return .failure(HeldOutRun.Refusal(message: "\(reportVariable) names the delivery or the previous "
                + "delivery; give the report a file of its own"))
        }
        return .success(Inputs(templates: templates, seed: seed, report: report, previous: previous))
    }

    /// The seed: a decimal numeral of ASCII digits with no sign, space or leading zero (`0` itself is one), not above
    /// UInt64.max.
    static func seedValue(_ text: String?) -> Result<UInt64, HeldOutRun.Refusal> {
        guard let text, !text.isEmpty else {
            return .failure(HeldOutRun.Refusal(message: "\(seedVariable) is not set"))
        }
        let scalars = Array(text.unicodeScalars)
        let digits = scalars.allSatisfy { ("0"..."9").contains($0) }
        guard digits, scalars.count == 1 || scalars[0] != "0" else {
            return .failure(HeldOutRun.Refusal(message: "\(seedVariable) is not a decimal numeral of digits only, "
                + "with no sign, space or leading zero"))
        }
        guard let value = UInt64(text) else {
            return .failure(HeldOutRun.Refusal(message: "\(seedVariable) is above \(UInt64.max)"))
        }
        return .success(value)
    }

    /// The report file: an absolute path whose folder exists and, after resolving symlinks, lies outside the
    /// repository. If the file exists, it is a regular file, not a symbolic link, with one hard link, and it is empty
    /// or starts with the report's heading line (an earlier report or refusal notice), so that the check never
    /// replaces a file it did not write. The path itself is never put in a message.
    static func reportLocation(_ path: String?, root: URL) -> Result<URL, HeldOutRun.Refusal> {
        func refuse(_ reason: String) -> Result<URL, HeldOutRun.Refusal> {
            .failure(HeldOutRun.Refusal(message: reportVariable + " " + reason))
        }
        guard let path, !path.isEmpty else {
            return refuse("is not set")
        }
        let scalars = Array(path.unicodeScalars)
        guard scalars.first == "/", let slash = scalars.lastIndex(of: "/") else {
            return refuse("is not an absolute path")
        }
        let name = String(String.UnicodeScalarView(scalars[(slash + 1)...]))
        guard !name.isEmpty, name != ".", name != ".." else {
            return refuse("does not end in a file name")
        }
        let folder = slash == 0 ? "/" : String(String.UnicodeScalarView(scalars[..<slash]))
        var isDirectory: ObjCBool = false
        guard let resolvedFolder = HeldOutRun.canonicalPath(folder),
              FileManager.default.fileExists(atPath: resolvedFolder, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return refuse("names a file whose folder does not exist")
        }
        guard let resolvedRoot = HeldOutRun.canonicalPath(root.path) else {
            return .failure(HeldOutRun.Refusal(message: "the repository root cannot be resolved"))
        }
        let file = (resolvedFolder as NSString).appendingPathComponent(name)
        guard !HeldOutRun.lies(file, inside: resolvedRoot) else {
            return refuse("names a file inside the repository; the report goes to the writer's folder, outside it")
        }
        var info = stat()
        if lstat(file, &info) == 0 {
            let type = info.st_mode & S_IFMT
            guard type != S_IFLNK else {
                return refuse("names a symbolic link; give a regular file or a new file name")
            }
            guard type == S_IFREG else {
                return refuse("names something that is not a regular file")
            }
            guard info.st_nlink == 1 else {
                return refuse("names a file with more than one hard link, and another link may lie inside the "
                    + "repository; give a file with one link")
            }
            // Read only now that it is known to be a regular file: opening a FIFO would block.
            let heading = Array((reportHeading + "\n").utf8)
            if info.st_size != 0 {
                guard let handle = FileHandle(forReadingAtPath: file) else {
                    return refuse("names a file that cannot be read")
                }
                defer {
                    try? handle.close()
                }
                let start = try? handle.read(upToCount: heading.count)
                guard let start, [UInt8](start) == heading else {
                    return refuse("names a file that is neither empty nor an earlier held-out check report; give a "
                        + "new file name, an empty file or an earlier report")
                }
            }
        } else if errno != ENOENT {
            return refuse("names a file that cannot be examined")
        }
        return .success(URL(fileURLWithPath: file))
    }

    /// The device and inode of the file at `path`, or nil when it cannot be examined.
    private static func identity(_ path: String) -> [Int64]? {
        var info = stat()
        guard stat(path, &info) == 0 else {
            return nil
        }
        return [Int64(info.st_dev), Int64(bitPattern: UInt64(info.st_ino))]
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Privacy

    /// The privacy control and the dry document check, as held-out mode runs them before its run entry.
    struct PrivacyFindings {
        let controlPasses: Bool
        /// The dry check's findings, in document, line and kind order.
        let collisions: [HeldOutPrivacy.Finding]
        /// The colliding templates in file order, each with its findings by `HeldOutPrivacy.Kind.rawValue`. A
        /// template skipped as overlapping the development split is listed like any other and never marked as
        /// skipped: held-out mode checks its ID, shape and markup too, so the writer must be able to find it.
        let byTemplate: [(id: String, counts: [Int])]
    }

    /// Nil when the delivery has errors: then no item is kept, and there is nothing to check. A literal piece that
    /// `publicText` holds is public, in the control, the dry check and the search for the colliding templates.
    static func privacyFindings(
        _ generated: CorpusResult,
        file: TemplateFile,
        seed: UInt64,
        commit: String?,
        date: String,
        publicText: HeldOutPrivacy.PublicText
    ) -> PrivacyFindings? {
        guard generated.errors.isEmpty, let hash = generated.hash else {
            return nil
        }
        let corpus = HarnessCorpus(generated: generated, templates: file.templates, fixtureLines: [])
        let control = HeldOutPrivacy.control(items: generated.items, templates: file.templates, publicText: publicText)
        // The provisional run log: the corpus section as it would be recorded now, with no run.
        let runCommit = commit ?? unknownCommit
        let section = HeldOutLog.Corpus(
            hash: hash,
            seed: seed,
            generatorCommit: runCommit,
            skippedForOverlap: generated.report.skippedForOverlap.count,
            writerFixes: 0,
            recorded: date
        )
        let log = HeldOutLog.Log(corpus: section, runs: [])
        // HeldOutRun.dryCheck's two parts, so that the documents, laid out from both stand-in scorings (the one that
        // leaves every item as it is takes about a minute on a corpus the development split's size), are laid out once
        // and also say which templates collide.
        let documents = HeldOutRun.dryDocuments(
            corpus: corpus,
            log: log,
            date: date,
            commit: runCommit,
            templates: file.templates
        )
        let check = HeldOutRun.dryFindings(documents, corpus: corpus, templates: file.templates, publicText: publicText)
        guard !check.findings.isEmpty else {
            return PrivacyFindings(controlPasses: control.passes, collisions: [], byTemplate: [])
        }
        let colliding = collidingTemplates(
            documents: documents,
            findings: check.findings,
            items: generated.items,
            templates: file.templates,
            publicText: publicText
        )
        return PrivacyFindings(
            controlPasses: control.passes,
            collisions: check.findings,
            byTemplate: colliding.map { ($0.template.id, $0.counts) }
        )
    }

    /// The templates whose text the check finds, each with its findings by `HeldOutPrivacy.Kind.rawValue`, in file
    /// order. Each document line with a finding becomes a piece: the line from its start, with enough of what follows
    /// to hold any forbidden text that starts on it. A template is checked on its own, with its own items, against
    /// the pieces that hold the first 8 scalars of one of its texts (all of them when its ID or shape is shorter), and
    /// only what it starts on a piece's first line is counted, so that each document line counts once per kind. A
    /// literal piece that `publicText` holds is public here as in the dry check.
    static func collidingTemplates(
        documents: [String],
        findings: [HeldOutPrivacy.Finding],
        items: [CorpusItem],
        templates: [Template],
        publicText: HeldOutPrivacy.PublicText
    ) -> [(template: Template, counts: [Int])] {
        let length = HeldOutPrivacy.length
        let markupByTemplate = templates.map { HeldOutPrivacy.privatePieces($0, publicText: publicText) }
        var longest = items.map { $0.text.unicodeScalars.count }.max() ?? 0
        for (template, markup) in zip(templates, markupByTemplate) {
            longest = max(longest, template.id.unicodeScalars.count, template.shape?.unicodeScalars.count ?? 0)
            for piece in markup {
                longest = max(longest, piece.count)
            }
        }
        var pieces: [String] = []
        var seen = Set<[Int]>()
        for finding in findings where seen.insert([finding.document, finding.line]).inserted {
            let scalars = Array(documents[finding.document].unicodeScalars)
            var start = 0
            var line = 0
            while line < finding.line, let newline = scalars[start...].firstIndex(of: "\n") {
                start = newline + 1
                line += 1
            }
            let lineEnd = scalars[start...].firstIndex(of: "\n") ?? scalars.count
            let end = min(scalars.count, lineEnd + longest)
            pieces.append(String(String.UnicodeScalarView(scalars[start..<end])))
        }
        // Each window of 8 scalars, by its FNV-1a hash, to the pieces that hold it. A hash shared by two windows
        // only adds a piece to check; it never leaves one out.
        func key(_ window: ArraySlice<UInt32>) -> UInt64 {
            var value: UInt64 = 0xcbf2_9ce4_8422_2325
            for scalar in window {
                value = (value ^ UInt64(scalar)) &* 0x0000_0100_0000_01b3
            }
            return value
        }
        var piecesByWindow: [UInt64: Set<Int>] = [:]
        for (index, piece) in pieces.enumerated() {
            let scalars = piece.unicodeScalars.map(\.value)
            if scalars.count >= length {
                for start in 0...(scalars.count - length) {
                    piecesByWindow[key(scalars[start..<(start + length)]), default: []].insert(index)
                }
            }
        }
        var itemsByTemplate: [ScalarString: [CorpusItem]] = [:]
        for item in items {
            itemsByTemplate[ScalarString(HarnessCorpus.templateID(of: item.id)), default: []].append(item)
        }
        var colliding: [(template: Template, counts: [Int])] = []
        for (template, markup) in zip(templates, markupByTemplate) {
            let own = itemsByTemplate[ScalarString(template.id)] ?? []
            var hit = Set<Int>()
            func look(_ text: ArraySlice<UInt32>) {
                if text.count >= length, let indices = piecesByWindow[key(text.prefix(length))] {
                    hit.formUnion(indices)
                }
            }
            let named = [template.id] + (template.shape.map { [$0] } ?? [])
            let short = named.contains { $0.unicodeScalars.count < length }
            for text in named {
                look(text.unicodeScalars.map(\.value)[...])
            }
            for piece in markup {
                look(piece[...])
            }
            for item in own {
                let scalars = item.text.unicodeScalars.map(\.value)
                look(scalars[...])
                for span in item.spans where span.end - span.start >= length {
                    for start in span.start...(span.end - length) {
                        look(scalars[start..<(start + length)])
                    }
                }
            }
            let candidates = short ? Array(pieces.indices) : hit.sorted()
            guard !candidates.isEmpty else {
                continue
            }
            let check = HeldOutPrivacy.check(
                documents: candidates.map { pieces[$0] },
                items: own,
                templates: [template],
                outputs: [],
                publicText: publicText
            )
            var counts = [Int](repeating: 0, count: HeldOutPrivacy.Kind.allCases.count)
            for finding in check.findings where finding.line == 0 {
                counts[finding.kind.rawValue] += 1
            }
            if counts.contains(where: { $0 > 0 }) {
                colliding.append((template, counts))
            }
        }
        return colliding
    }

    // MARK: - Changes since the previous delivery

    struct Changes: Equatable {
        /// Template IDs, in the delivery's order; removed ones in the previous delivery's order.
        var added: [String] = []
        var removed: [String] = []
        var changed: [String] = []
        var unchanged: [String] = []
        /// Template lines with no readable string `id`, in the delivery and in the previous delivery.
        var withoutIDNow = 0
        var withoutIDBefore = 0
    }

    /// The two deliveries compared by template ID. A template is changed when its line's JSON object differs: by
    /// key, by Unicode scalars and by number literal as written, but not by member order or the spaces between
    /// tokens. A line whose ID is on an earlier line too is left out.
    static func changes(from previous: Data, to current: Data) -> Changes {
        let before = lineObjects(previous)
        let now = lineObjects(current)
        var result = Changes()
        for id in now.order {
            if let old = before.objects[id] {
                if old == now.objects[id] {
                    result.unchanged.append(id.text)
                } else {
                    result.changed.append(id.text)
                }
            } else {
                result.added.append(id.text)
            }
        }
        result.removed = before.order.filter { now.objects[$0] == nil }.map(\.text)
        result.withoutIDNow = now.withoutID
        result.withoutIDBefore = before.withoutID
        return result
    }

    private struct LineObjects {
        var order: [ScalarString] = []
        var objects: [ScalarString: [UInt32]] = [:]
        var withoutID = 0
    }

    /// Each template line's object in a canonical form, by its ID. The lines are split at LF, a byte-order mark is
    /// removed only at the start of the file, and every CR is removed; blank lines and lines that start with `#` are
    /// skipped. A byte-order mark anywhere else stays, so that line has no readable ID (TemplateFile reports any
    /// byte-order mark as an error).
    private static func lineObjects(_ data: Data) -> LineObjects {
        var result = LineObjects()
        var lines = [UInt8](data).split(separator: 0x0A, omittingEmptySubsequences: false).map(Array.init)
        if lines.last?.isEmpty == true {
            lines.removeLast()
        }
        for (index, original) in lines.enumerated() {
            var bytes = original
            if index == 0 && bytes.starts(with: [0xEF, 0xBB, 0xBF]) {
                bytes.removeFirst(3)
            }
            bytes.removeAll { $0 == 0x0D }
            let text = String(decoding: bytes, as: UTF8.self)
            let isBlank = text.unicodeScalars.allSatisfy { $0 == " " || $0 == "\t" }
            if Array(text.utf8) == bytes && (isBlank || text.unicodeScalars.first == "#") {
                continue
            }
            guard Array(text.utf8) == bytes, case .success(let object) = StrictJSONLine.parseObject(text),
                  case .string(let id)? = object.members.first(where: { same($0.key, "id") })?.value else {
                result.withoutID += 1
                continue
            }
            let key = ScalarString(id)
            guard result.objects[key] == nil else {
                continue
            }
            var canonical: [UInt32] = []
            append(.object(object.members), to: &canonical)
            result.order.append(key)
            result.objects[key] = canonical
        }
        return result
    }

    /// A JSON value as scalars, with lengths and type marks so that the form is unambiguous, and an object's members
    /// sorted by key.
    private static func append(_ value: JSONValue, to out: inout [UInt32]) {
        func text(_ string: String) {
            let scalars = string.unicodeScalars.map(\.value)
            out.append(UInt32(scalars.count))
            out += scalars
        }
        switch value {
        case .string(let string):
            out.append(1)
            text(string)
        case .number(let literal):
            out.append(2)
            text(literal)
        case .bool(let flag):
            out += [3, flag ? 1 : 0]
        case .null:
            out.append(4)
        case .array(let values):
            out += [5, UInt32(values.count)]
            for element in values {
                append(element, to: &out)
            }
        case .object(let members):
            out += [6, UInt32(members.count)]
            let sorted = members.sorted { left, right in
                left.key.unicodeScalars.map(\.value).lexicographicallyPrecedes(right.key.unicodeScalars.map(\.value))
            }
            for member in sorted {
                text(member.key)
                append(member.value, to: &out)
            }
        }
    }

    private static func same(_ left: String, _ right: String) -> Bool {
        left.unicodeScalars.elementsEqual(right.unicodeScalars)
    }

    // MARK: - What the check found

    struct Summary {
        let date: String
        let seed: UInt64
        /// HEAD, or nil when git rev-parse HEAD failed.
        let commit: String?
        /// Nil when git status failed.
        let treeClean: Bool?
        let deliveryDigest: String
        let previousDigest: String?
        let generated: CorpusResult
        let privacy: PrivacyFindings?
        let changes: Changes?
        let unmet: [Condition]

        var hashPrinted: Bool {
            unmet.isEmpty && generated.hash != nil
        }

        /// False when the file's errors stopped the generator before it made any item, so it reported nothing else.
        var reported: Bool {
            !generated.report.targets.isEmpty
        }
    }

    static func facts(
        _ generated: CorpusResult,
        privacy: PrivacyFindings?,
        treeClean: Bool?,
        commit: String?
    ) -> Facts {
        let report = generated.report
        let reported = !report.targets.isEmpty
        return Facts(
            errors: generated.errors.count,
            unmetTargets: reported ? targetRows(report).filter { !$0.meetsTarget }.count : nil,
            ordinaryItems: reported ? report.ordinaryItems : nil,
            unindentedCategories: reported ? report.unindentedOrdinaryCategories.count : nil,
            emailSharesNotMet: reported ? report.emailShares.filter { !$0.meetsShare }.count : nil,
            controlPasses: privacy?.controlPasses,
            dryCollisions: privacy?.collisions.count,
            treeClean: treeClean,
            commitKnown: commit != nil
        )
    }

    /// The generator's rows that have a size target: every covered, known-gap and ordinary category and row of
    /// Appendix A, absent ones included (the generator lists those with zero counts, unmet).
    static func targetRows(_ report: CorpusReport) -> [CorpusReport.Target] {
        report.targets.filter { target in
            let kind = Categories.kind(of: target.category)
            return kind == .covered || kind == .knownGap || kind == .ordinary
        }
    }

    /// Error counts by rule, in the order each rule first appears.
    private static func ruleCounts(_ errors: [TemplateError]) -> [(rule: TemplateRule, count: Int)] {
        var counts: [(rule: TemplateRule, count: Int)] = []
        for error in errors {
            if let index = counts.firstIndex(where: { $0.rule == error.rule }) {
                counts[index].count += 1
            } else {
                counts.append((error.rule, 1))
            }
        }
        return counts
    }

    /// Failed attempts per item check, summed over `entries`.
    private static func redrawTotals(_ entries: [CorpusReport.FailedAttempts]) -> [Int] {
        ItemCheck.allCases.map { check in
            entries.reduce(0) { $0 + $1.count(check) }
        }
    }

    // MARK: - The console

    /// Counts and fixed words only, one line per group, each starting `HELDOUT-CHECK `. No path, template ID, shape,
    /// item or category ID. The words are kept short and plain, because the strict check refuses a line that holds
    /// any of the delivery's literal pieces or CHOICE options of 8 or more scalars that the public documents do not
    /// hold; one they hold, such as `development`, is public.
    static func consoleLines(_ summary: Summary) -> [String] {
        let report = summary.generated.report
        let errors = summary.generated.errors
        var lines: [String] = []
        var errorLine = "errors: \(errors.count)"
        if !errors.isEmpty {
            errorLine += " (by rule: " + ruleCounts(errors).map { "\($0.rule.rawValue) \($0.count)" }
                .joined(separator: ", ") + ")"
        }
        lines.append(errorLine)
        if summary.reported {
            let rows = targetRows(report)
            let unmet = rows.filter { !$0.meetsTarget }
            func count(_ kind: CategoryKind) -> Int {
                unmet.filter { Categories.kind(of: $0.category) == kind }.count
            }
            lines.append("size targets: \(rows.count - unmet.count) of \(rows.count) rows met; not met: covered "
                + "\(count(.covered)), known gap \(count(.knownGap)), ordinary \(count(.ordinary))")
            lines.append("ordinary items: \(report.ordinaryItems), need \(ordinaryItemsNeeded); ordinary rows with no "
                + "indented item: \(report.unindentedOrdinaryCategories.count)")
            let notMet = report.emailShares.filter { !$0.meetsShare }.count
            let northAmerican = report.fictionalNorthAmerican + report.generatedNorthAmerican
            lines.append("email shares not met: \(notMet) of \(report.emailShares.count); equal-skeleton groups: "
                + "\(report.duplicateSkeletons.count); fictional NANP numbers: \(report.fictionalNorthAmerican) of "
                + "\(northAmerican)")
            let totals = redrawTotals(report.failedAttemptsByCategory)
            let byCheck = totals.map(String.init).joined(separator: ", ")
            lines.append("redraws: \(totals.reduce(0, +)) (by item check 1-7: " + byCheck + ")")
            lines.append("skipped for overlap: \(report.skippedForOverlap.count) (IDs not given)")
        } else {
            lines.append("not checked: targets, totals, redraws, overlap (the file has errors)")
        }
        if let privacy = summary.privacy {
            lines.append("privacy: control " + (privacy.controlPasses ? "passes" : "fails") + "; dry check hits: "
                + "\(privacy.collisions.count)")
        } else {
            lines.append("privacy: not run (the file has errors)")
        }
        if let changes = summary.changes {
            lines.append("changes: added \(changes.added.count), removed \(changes.removed.count), changed "
                + "\(changes.changed.count), same \(changes.unchanged.count), no ID \(changes.withoutIDNow)")
        } else {
            lines.append("changes: no earlier file given")
        }
        let tree: String
        switch summary.treeClean {
        case .some(true):
            tree = "clean"
        case .some(false):
            tree = "dirty"
        case .none:
            tree = "unknown (status failed)"
        }
        let head = summary.commit == nil ? "unknown (rev-parse failed)" : "read"
        lines.append("git: tree " + tree + "; HEAD " + head)
        lines.append("report written")
        if summary.hashPrinted, let hash = summary.generated.hash, let commit = summary.commit {
            let names = HeldOutLog.fieldNames
            let fields = [
                names[0] + " " + hash,
                names[1] + " \(summary.seed)",
                names[2] + " " + commit,
                names[3] + " \(report.skippedForOverlap.count)"
            ]
            lines.append("hash printed for the run log's corpus section: " + fields.joined(separator: "; "))
        } else {
            lines.append("hash withheld: " + summary.unmet.map(\.name).joined(separator: ", "))
        }
        return lines.map { linePrefix + $0 }
    }

    // MARK: - The report

    /// The writer-facing report: plain UTF-8 Markdown in a fixed order, file order first and then Appendix A's
    /// category order. It holds the writer's own template IDs, rules and markup, and never says which were skipped.
    static func reportText(_ summary: Summary) -> String {
        var lines = [reportHeading, ""]
        lines += header(summary)
        lines += errorSection(summary)
        lines += targetSection(summary)
        lines += totalSection(summary)
        lines += redrawSection(summary)
        lines += privacySection(summary)
        lines += changeSection(summary)
        lines += ["## Skipped templates", ""]
        if summary.reported {
            let count = summary.generated.report.skippedForOverlap.count
            lines.append("\(count) templates were skipped as overlapping the development split; their IDs are not "
                + "given.")
        } else {
            lines.append("Not checked: the file's errors stop the generator before it makes any item.")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// What replaces the report when the check refuses after its inputs are valid: the heading, so that the next run
    /// may replace it, and the fixed reason. No date, path, count or text from the delivery.
    static func refusalNotice(_ reason: String) -> String {
        reportHeading + "\n\nThe check refused, so this file holds no result. Reason: " + reason + ".\n"
    }

    private static func header(_ summary: Summary) -> [String] {
        let commit = summary.commit.map { "`\($0)`" } ?? "unknown: git rev-parse HEAD failed"
        let previous = summary.previousDigest.map { "`\($0)`" } ?? "no previous delivery was given"
        let hash = summary.hashPrinted
            ? "printed for the owner; every condition holds"
            : "withheld: " + summary.unmet.map(\.name).joined(separator: ", ")
        var lines = [
            "- Date: \(summary.date)",
            "- Seed: \(summary.seed)",
            "- Generator commit: " + commit,
            "- SHA-256 of the delivery's bytes: `\(summary.deliveryDigest)`",
            "- SHA-256 of the previous delivery's bytes: " + previous,
            "- Corpus hash: " + hash
        ]
        lines += summary.unmet.map { "  - " + $0.name + ": " + $0.meaning }
        return lines + [""]
    }

    private static func errorSection(_ summary: Summary) -> [String] {
        let errors = summary.generated.errors
        var lines = ["## Errors", ""]
        guard !errors.isEmpty else {
            return lines + ["No errors.", ""]
        }
        lines.append("\(errors.count) errors, in file order. Each goes back to the writer and is fixed before the "
            + "hash is recorded (TEMPLATE_FORMAT.md, \"Held-out errors\").")
        lines.append("")
        for error in errors {
            let id = error.templateID.map { "`" + escaped($0) + "`" } ?? "no template ID"
            lines.append("- line \(error.line), " + id + ", \(error.rule.rawValue): " + escaped(error.detail))
        }
        return lines + [""]
    }

    private static func targetSection(_ summary: Summary) -> [String] {
        var lines = ["## Targets not met", ""]
        guard summary.reported else {
            return lines + ["Not checked: the file's errors stop the generator before it makes any item.", ""]
        }
        lines.append("Appendix A's targets: 5 templates and 30 spans for each covered row, 3 templates for each known "
            + "gap, 30 items for each ordinary category. Templates with equal skeletons count once, and only a "
            + "template's own untagged spans count. A category with no template is listed with zeros.")
        lines.append("")
        let unmet = targetRows(summary.generated.report).filter { !$0.meetsTarget }
        guard !unmet.isEmpty else {
            return lines + ["Every row meets its target.", ""]
        }
        for target in unmet {
            let row = target.row.map { ", \($0.rawValue)" } ?? ""
            let goal: String
            switch Categories.kind(of: target.category) {
            case .covered:
                goal = "5 templates and 30 spans"
            case .knownGap:
                goal = "3 templates"
            default:
                goal = "30 items"
            }
            lines.append("- " + target.category + row + ": templates \(target.templates), spans \(target.spans), "
                + "items \(target.items); target " + goal)
        }
        return lines + [""]
    }

    private static func totalSection(_ summary: Summary) -> [String] {
        var lines = ["## Totals", ""]
        guard summary.reported else {
            return lines + ["Not checked: the file's errors stop the generator before it makes any item.", ""]
        }
        let report = summary.generated.report
        lines.append("- Ordinary items in all: \(report.ordinaryItems); at least 1,000 are needed (PROTOCOL.md, "
            + "\"Size, fixed now\").")
        let unindented = report.unindentedOrdinaryCategories
        lines.append("- Ordinary categories without an item that starts with a space or tab: \(unindented.count)"
            + (unindented.isEmpty ? "." : ": " + unindented.joined(separator: ", ") + "."))
        let shares = inAppendixOrder(report.emailShares.filter { !$0.meetsShare }, category: \.category)
        let shareList = shares.map { share in
            "\(share.category) \(share.upperCase) of \(share.templates) templates, at least "
                + "\((share.templates + 4) / 5) needed"
        }
        lines.append("- Upper-case EMAIL shares not met: \(shares.count) of \(report.emailShares.count) categories"
            + (shares.isEmpty ? "." : ": " + shareList.joined(separator: "; ") + "."))
        let groups = report.duplicateSkeletons
        let groupList = groups.map { group in
            group.map { "`" + escaped($0) + "`" }.joined(separator: ", ")
        }
        lines.append("- Groups of templates with equal skeletons, each group counted as one template: "
            + "\(groups.count)" + (groups.isEmpty ? "." : ": " + groupList.joined(separator: "; ") + "."))
        let northAmerican = report.fictionalNorthAmerican + report.generatedNorthAmerican
        lines.append("- Fictional North American numbers: \(report.fictionalNorthAmerican) of \(northAmerican).")
        return lines + [""]
    }

    private static func redrawSection(_ summary: Summary) -> [String] {
        var lines = ["## Redraws", ""]
        guard summary.reported else {
            return lines + ["Not checked: the file's errors stop the generator before it makes any item.", ""]
        }
        let report = summary.generated.report
        lines.append("Failed attempts per item check, nonzero only. A failed attempt is redrawn and is not an error; "
            + "a template whose item fails all 20 attempts is.")
        lines.append("")
        func entry(_ key: String, _ attempts: CorpusReport.FailedAttempts) -> String? {
            let parts = ItemCheck.allCases.filter { attempts.count($0) > 0 }.map { "\($0.name) \(attempts.count($0))" }
            return parts.isEmpty ? nil : "- " + key + ": " + parts.joined(separator: ", ")
        }
        let byTemplate = report.failedAttemptsByTemplate.compactMap { entry("`" + escaped($0.key) + "`", $0) }
        let categories = inAppendixOrder(report.failedAttemptsByCategory, category: \.key)
        let byCategory = categories.compactMap { entry($0.key, $0) }
        guard !byTemplate.isEmpty else {
            return lines + ["No failed attempts.", ""]
        }
        lines += ["### By template", ""] + byTemplate + ["", "### By category", ""] + byCategory
        return lines + [""]
    }

    private static func privacySection(_ summary: Summary) -> [String] {
        var lines = ["## Privacy collisions", ""]
        guard let privacy = summary.privacy else {
            return lines + ["Not run: the delivery has errors, so no item was kept.", ""]
        }
        lines.append("The privacy check's control " + (privacy.controlPasses ? "passes." : "fails."))
        guard !privacy.collisions.isEmpty else {
            return lines + ["The dry document check found no collision.", ""]
        }
        lines.append("")
        lines.append("The dry document check found \(privacy.collisions.count) collisions: held-out text that the "
            + "documents of a held-out run would also hold, which would make that run refuse. Change the text of "
            + "each template below.")
        lines.append("")
        var kinds = [Int](repeating: 0, count: HeldOutPrivacy.Kind.allCases.count)
        for finding in privacy.collisions {
            kinds[finding.kind.rawValue] += 1
        }
        lines.append("- By kind: " + counted(kinds) + ".")
        for (id, counts) in privacy.byTemplate {
            lines.append("- `" + escaped(id) + "`: " + counted(counts) + ".")
        }
        return lines + [""]
    }

    /// Nonzero counts by kind, in `HeldOutPrivacy.Kind` order.
    private static func counted(_ counts: [Int]) -> String {
        HeldOutPrivacy.Kind.allCases.filter { counts[$0.rawValue] > 0 }
            .map { "\($0.name) \(counts[$0.rawValue])" }
            .joined(separator: ", ")
    }

    private static func changeSection(_ summary: Summary) -> [String] {
        var lines = ["## Changes since the previous delivery", ""]
        guard let changes = summary.changes else {
            return lines + ["No previous delivery was given.", ""]
        }
        lines.append("By template ID. A template is changed when its line's JSON object differs.")
        lines.append("")
        let classes = [
            ("Added", changes.added),
            ("Removed", changes.removed),
            ("Changed", changes.changed),
            ("Unchanged", changes.unchanged)
        ]
        for (name, ids) in classes {
            let list = ids.map { "`" + escaped($0) + "`" }.joined(separator: ", ")
            lines.append("- \(name) (\(ids.count))" + (ids.isEmpty ? "." : ": " + list + "."))
        }
        lines.append("- Lines without a readable ID: \(changes.withoutIDNow) in this delivery, "
            + "\(changes.withoutIDBefore) in the previous one.")
        return lines + [""]
    }

    /// The text with every control character, U+2028 and U+2029 written as `\u{…}`, so that each entry of the report
    /// stays on its line.
    static func escaped(_ text: String) -> String {
        var view = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            let control = scalar.properties.generalCategory == .control
            if control || scalar == "\u{2028}" || scalar == "\u{2029}" {
                view.append(contentsOf: "\\u{\(String(scalar.value, radix: 16))}".unicodeScalars)
            } else {
                view.append(scalar)
            }
        }
        return String(view)
    }

    /// `values` in Appendix A's category order (covered, known gap, ordinary, policy-dependent, then OTHER, then any
    /// other), keeping their order within a category.
    static func inAppendixOrder<Value>(_ values: [Value], category: (Value) -> String) -> [Value] {
        let order = Categories.covered + Categories.knownGap + Categories.ordinary + Categories.policy
            + [Categories.other]
        func rank(_ value: Value) -> Int {
            let name = category(value)
            return order.firstIndex { same($0, name) } ?? order.count
        }
        let ranked = values.enumerated().map { (rank: rank($0.element), offset: $0.offset, value: $0.element) }
        let sorted = ranked.sorted { left, right in
            left.rank != right.rank ? left.rank < right.rank : left.offset < right.offset
        }
        return sorted.map(\.value)
    }
}
