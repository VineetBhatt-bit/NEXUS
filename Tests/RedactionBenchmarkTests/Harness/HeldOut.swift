// Copyright (c) 2026 Vineet Bhatt
// Held-out mode of the redaction benchmark (harness step 7; PROTOCOL.md, "Held-out split" with "Run log",
// "Retirement" and "Opt-in"; TEMPLATE_FORMAT.md, "Kinds of template" and "Generation"): the order of a run. The run
// log's format is in HeldOutRunLog.swift, the claim wording, OTHER groups and documents in HeldOutReport.swift, and
// the strict privacy check in HeldOutPrivacy.swift.
//
// It links no redaction module and runs no git. The caller gives every URL, the git runner, today's date, the scorer
// and the printer, so the default tests (HeldOutTests) run it on temporary files with fakes, and only the opt-in
// HeldOutRunTests runs it on the real run log, with the app's redaction through RealPaths.
//
// Privacy: nothing here prints, writes or puts in a message a held-out template ID, shape, item, span, redactor output
// or piece of template markup. Refusals are fixed messages with counts and line numbers.
//
// The public documents (owner decision, 2026-12-18): the privacy check treats a literal piece of template markup that
// occurs inside a public document as public (HeldOutPrivacy.swift). `publicDocuments` lays those documents out from
// the development split, the run's commit and date only; its signature takes no held-out input. The control, the dry
// check and the check after scoring all use the same public documents.
//
// The stand-ins: the dry check and the public documents are laid out twice, once from a stand-in scoring that leaves
// every item as it is and once from one that masks every item whole, and the two layouts are concatenated. Some
// wording follows from the outcomes: the claim lines "no template missed in N templates", "no miss observed in N
// templates" and "every one of N templates masked; closed only if…" are printed only for masked templates, and
// "fails its documented claim" and "still open" only for unmasked ones. With one stand-in, a held-out literal piece
// equal to the other kind's wording would pass the dry check, would not be public, and would collide only in the
// check after scoring, failing the run after its entry and using up the split's only counted run.

import Foundation

// MARK: - Scoring

/// One path's scored items and the redactor's outputs, in corpus order.
struct HeldOutPathRun {
    let path: HarnessPath
    let items: [ScoredItem]
    let outputs: [String]
}

enum HeldOutScoring {
    /// Every path in harness order, scored with `Harness.score`, which sends each item through the path's redactor
    /// once, in corpus order; the outputs are kept for the privacy check, never printed.
    static func scoreAll(
        _ corpus: HarnessCorpus,
        redactor: (HarnessPath) -> (String) -> String
    ) -> [HeldOutPathRun] {
        HarnessPath.allCases.map { path in
            let redact = redactor(path)
            var outputs: [String] = []
            let items = Harness.score(corpus, path: path) { text in
                let output = redact(text)
                outputs.append(output)
                return output
            }
            return HeldOutPathRun(path: path, items: items, outputs: outputs)
        }
    }
}

// MARK: - The order of a run

/// The opt-in run's order (step 7 spec, §2). Any failure before the run entry is appended returns a fixed message and
/// appends nothing; once the entry is appended it stays, whatever happens next, because an aborted run still counts.
enum HeldOutRun {
    /// The two git commands a run needs. Their arguments are fixed; the runner puts `-C <repository root>` first and
    /// runs git without any inherited GIT_DIR, GIT_WORK_TREE, GIT_INDEX_FILE or GIT_CONFIG_PARAMETERS. The status
    /// lists every untracked file, whatever the configuration says, so no setting can make a dirty tree look clean.
    enum GitQuery: Equatable {
        case statusPorcelain
        case head

        var arguments: [String] {
            switch self {
            case .statusPorcelain:
                return ["-c", "status.showUntrackedFiles=all", "status", "--porcelain", "--untracked-files=all"]
            case .head:
                return ["rev-parse", "HEAD"]
            }
        }
    }

    /// Appends a run entry to the run log: the URL, the bytes read and the log they parsed as, as
    /// `HeldOutLog.append` takes them.
    typealias Appender = (HeldOutLog.Run, URL, Data, HeldOutLog.Log) throws -> HeldOutLog.Log

    struct Environment {
        let repositoryRoot: URL
        let runLog: URL
        let developmentTemplates: URL
        /// NEXUS_BENCH_HELDOUT_TEMPLATES as set, or nil when it is unset.
        let heldOutTemplatesPath: String?
        /// The standard output of git with the query's arguments in the repository root, or nil when it fails.
        let git: (GitQuery) -> String?
        /// Today's date, YYYY-MM-DD.
        let today: () -> String
        /// Scores the held-out corpus on every harness path, in harness order.
        let score: (HarnessCorpus) throws -> [HeldOutPathRun]
        let output: (String) -> Void
        /// The public documents for the run's HEAD commit and today's date, or nil when they cannot be laid out, which
        /// refuses the run before its entry. A literal piece of template markup found in them is public, and the
        /// privacy check does not search for it. The opt-in run gives `publicDocuments(repositoryRoot:commit:date:)`;
        /// the default, no document, leaves every piece to be searched, and the default tests give their own.
        var publicDocuments: (_ commit: String, _ date: String) -> [String]? = { _, _ in [] }
        /// `HeldOutLog.append`; the default tests give a fake that throws, to check each outcome.
        var append: Appender = { run, url, bytes, log in
            try HeldOutLog.append(run, to: url, readBytes: bytes, readLog: log)
        }
    }

    enum Outcome: Equatable {
        /// Refused before the run entry was appended: nothing was appended or printed.
        case refused(String)
        /// Failed after the run entry was appended: the entry stays, and nothing was printed.
        case failedAfterAppend(String)
        /// Appended, scored, checked and printed.
        case printed(run: Int)
    }

    struct Refusal: Error, Equatable {
        let message: String
    }

    static let refusalPrefix = "held-out mode refused; nothing was appended or printed: "

    static func run(_ environment: Environment) -> Outcome {
        func refuse(_ message: String) -> Outcome {
            .refused(refusalPrefix + message)
        }
        // 1. A clean working tree, and its commit.
        guard let status = environment.git(.statusPorcelain) else {
            return refuse("git status could not be run")
        }
        guard status.isEmpty else {
            return refuse("the working tree is not clean (git status --porcelain printed something)")
        }
        guard let headOutput = environment.git(.head), let commit = commitHash(headOutput) else {
            return refuse("git rev-parse HEAD did not give a 40-digit lower-case hexadecimal commit")
        }
        let date = environment.today()
        guard HeldOutLog.isDate(date) else {
            return refuse("today's date is not a YYYY-MM-DD date")
        }
        // 2. The run log.
        guard let logBytes = try? Data(contentsOf: environment.runLog) else {
            return refuse("the run log is missing or cannot be read")
        }
        let log: HeldOutLog.Log
        do {
            log = try HeldOutLog.parse(logBytes)
        } catch {
            return refuse((error as? HeldOutLog.ParseError)?.description ?? "the run log does not parse")
        }
        // 3. The templates, and the held-out split generated from them.
        let templatesURL: URL
        switch templatesLocation(environment.heldOutTemplatesPath, root: environment.repositoryRoot) {
        case .success(let url):
            templatesURL = url
        case .failure(let refusal):
            return refuse(refusal.message)
        }
        guard let developmentData = try? Data(contentsOf: environment.developmentTemplates) else {
            return refuse("the development templates cannot be read")
        }
        let development = TemplateFile.read(developmentData, split: .development)
        guard development.errors.isEmpty, !development.templates.isEmpty else {
            return refuse("the development templates have \(development.errors.count) errors or no template")
        }
        guard let heldOutData = try? Data(contentsOf: templatesURL) else {
            return refuse("the held-out templates cannot be read")
        }
        let file = TemplateFile.read(heldOutData, split: .heldOut)
        let generated = CorpusGenerator.generate(
            file,
            split: .heldOut,
            seed: log.corpus.seed,
            development: development.templates,
            fixture: .none
        )
        guard generated.errors.isEmpty, let hash = generated.hash else {
            let count = generated.errors.count
            return refuse("the held-out file has errors; they go back to the writer (\(count) errors)")
        }
        // 4. The split must be the one the run log records.
        guard hash.unicodeScalars.elementsEqual(log.corpus.hash.unicodeScalars) else {
            return refuse("the generated held-out hash differs from the recorded hash: the generator or the file "
                + "changed, so the run would not be held-out (PROTOCOL.md, \"Tied to the generator\")")
        }
        let skipped = generated.report.skippedForOverlap.count
        guard skipped == log.corpus.skippedForOverlap else {
            return refuse("\(skipped) templates were skipped as overlapping the development split; the run log "
                + "records \(log.corpus.skippedForOverlap)")
        }
        let corpus = HarnessCorpus(generated: generated, templates: file.templates, fixtureLines: [])
        let items = corpus.items.map(\.corpusItem)
        // 4b. Before the entry is appended: the public documents, laid out from the development split, whose text
        // makes a literal piece public in every check of this run; the privacy check's control; and a dry check of the
        // documents' fixed text, laid out from both stand-in scorings (`dryCheck`).
        guard let publicDocuments = environment.publicDocuments(commit, date) else {
            return refuse("the public documents could not be laid out from the development split")
        }
        let publicText = HeldOutPrivacy.PublicText(documents: publicDocuments)
        let control = HeldOutPrivacy.control(items: items, templates: file.templates, publicText: publicText)
        guard control.passes else {
            return refuse("the privacy check's control did not find every kind it was given")
        }
        let dry = dryCheck(
            corpus: corpus,
            log: log,
            date: date,
            commit: commit,
            templates: file.templates,
            publicText: publicText
        )
        if let message = dry {
            return refuse(message)
        }
        // 5. The run entry, appended before any result exists.
        let entry = HeldOutLog.nextRun(after: log, date: date, commit: commit, paths: HarnessPath.allCases)
        do {
            _ = try environment.append(entry, environment.runLog, logBytes, log)
        } catch HeldOutLog.AppendError.changedSinceRead {
            return refuse("the run log changed after it was read")
        } catch HeldOutLog.AppendError.notWritten {
            return refuse("the run log could not be written")
        } catch {
            return .failedAfterAppend(afterAppend(entry) + "the run log does not read back with this run as its "
                + "last row; check it by hand before any other run")
        }
        // 6. Score, then 7. build the documents, check them, and print.
        let pathRuns: [HeldOutPathRun]
        do {
            pathRuns = try environment.score(corpus)
        } catch {
            return .failedAfterAppend(afterAppend(entry) + "scoring failed")
        }
        let complete = pathRuns.allSatisfy { $0.items.count == items.count && $0.outputs.count == items.count }
        guard pathRuns.map(\.path) == entry.paths, complete else {
            return .failedAfterAppend(afterAppend(entry) + "the scorer did not score every path the entry names")
        }
        let input = HeldOutReport.Input(
            run: entry,
            corpus: log.corpus,
            pathRuns: pathRuns,
            templates: file.templates,
            cardLike: cardLike(corpus)
        )
        let documents = HeldOutReport.documents(input)
        let check = HeldOutPrivacy.check(
            documents: documents,
            items: items,
            templates: file.templates,
            outputs: pathRuns.map(\.outputs),
            publicText: publicText
        )
        guard check.findings.isEmpty else {
            return .failedAfterAppend(afterAppend(entry) + "the documents hold held-out text, so nothing was "
                + "printed: " + check.indices)
        }
        for document in documents {
            environment.output(document)
        }
        environment.output(HeldOutPrivacy.summary(check, control))
        environment.output(HeldOutReport.marker(HeldOutReport.endMarker, run: entry))
        return .printed(run: entry.number)
    }

    private static func afterAppend(_ entry: HeldOutLog.Run) -> String {
        "held-out run \(entry.number) failed after its run-log entry was appended; the entry stays, because an aborted "
            + "run still counts: "
    }

    /// The commit in `git rev-parse HEAD`'s output: 40 lower-case hexadecimal digits and at most one LF.
    static func commitHash(_ output: String) -> String? {
        var scalars = Array(output.unicodeScalars)
        if scalars.last == "\n" {
            scalars.removeLast()
        }
        let text = String(String.UnicodeScalarView(scalars))
        return HeldOutLog.isLowerHex(text, count: 40) ? text : nil
    }

    private static func cardLike(_ corpus: HarnessCorpus) -> Report.CardLikeFigures {
        let rows = corpus.items.map { (category: $0.corpusItem.category, text: $0.corpusItem.text) }
        return (CardLike.corpusShare(rows), CardLike.exactShareCount())
    }

    /// The documents laid out from the two stand-in scorings (`standIns`: every item left as it is, and every item
    /// masked whole; no redactor, the app's or any other), checked like the real ones. A held-out text that collides
    /// with the documents' fixed words, category IDs, layout, or the wording that masked or unmasked outcomes print
    /// (the claim lines) is found here, before the entry is appended, rather than after it, when the run could only
    /// fail safe. Its numbers differ from the real run's, so the check after scoring still runs. Nil when it passes.
    /// Internal, with its two parts, so that the held-out check (HeldOutCheck.swift) runs the same check before the
    /// hash is recorded, laying out the documents once. A literal piece that `publicText` holds is public.
    static func dryCheck(
        corpus: HarnessCorpus,
        log: HeldOutLog.Log,
        date: String,
        commit: String,
        templates: [Template],
        publicText: HeldOutPrivacy.PublicText
    ) -> String? {
        let documents = dryDocuments(corpus: corpus, log: log, date: date, commit: commit, templates: templates)
        let check = dryFindings(documents, corpus: corpus, templates: templates, publicText: publicText)
        guard !check.findings.isEmpty else {
            return nil
        }
        return "held-out text collides with the documents' fixed text, so the run would fail safe after its entry: "
            + check.indices
    }

    /// The dry check's search: every held-out item, template ID, shape and literal piece against the documents, except
    /// the literal pieces that `publicText` holds.
    static func dryFindings(
        _ documents: [String],
        corpus: HarnessCorpus,
        templates: [Template],
        publicText: HeldOutPrivacy.PublicText
    ) -> HeldOutPrivacy.Result {
        HeldOutPrivacy.check(
            documents: documents,
            items: corpus.items.map(\.corpusItem),
            templates: templates,
            outputs: [],
            publicText: publicText
        )
    }

    /// The documents the dry check checks: those a run would print, laid out from each stand-in scoring in `standIns`
    /// order and concatenated, so the documents of the stand-in that leaves every item as it is come first, then those
    /// of the stand-in that masks every item whole: twice the documents a run prints. The held-out check also reads
    /// them, to say which kind of text and which template collide.
    static func dryDocuments(
        corpus: HarnessCorpus,
        log: HeldOutLog.Log,
        date: String,
        commit: String,
        templates: [Template]
    ) -> [String] {
        let entry = HeldOutLog.nextRun(after: log, date: date, commit: commit, paths: HarnessPath.allCases)
        let figures = cardLike(corpus)
        return standIns(corpus).flatMap { pathRuns in
            let input = HeldOutReport.Input(
                run: entry,
                corpus: log.corpus,
                pathRuns: pathRuns,
                templates: templates,
                cardLike: figures
            )
            return HeldOutReport.documents(input)
        }
    }

    /// The dry check's two stand-in scorings, each of every path, in this order: one that leaves every item as it is,
    /// so that every span is exposed, and one that masks every item whole (its output is the mask string alone, which
    /// scoring replaces before it compares), so that every span is masked. No redactor runs, the app's or any other.
    /// Between them they print both kinds of the wording that follows from the outcomes, such as the claim lines of
    /// unmasked and of all-masked templates; one alone would leave the other kind out of the dry check and the public
    /// documents. Each is scored once.
    private static func standIns(_ corpus: HarnessCorpus) -> [[HeldOutPathRun]] {
        let unchanged = HeldOutScoring.scoreAll(corpus) { _ in { $0 } }
        let masked = HeldOutScoring.scoreAll(corpus) { _ in { _ in SpanScoring.maskString } }
        return [unchanged, masked]
    }

    // MARK: The public documents

    /// The documents a held-out run prints, laid out from public data only (owner decision, 2026-12-18): the
    /// development split as DevelopmentCorpus generates it (the development templates and the project-source fixture
    /// of the repository at `root`, with the development seed), scored with each of the dry check's two stand-ins
    /// (`standIns`: every item left as it is, then every item masked whole), with a provisional run log (the
    /// development hash and seed, `commit` as the generator commit, no template skipped, no writer fix, recorded on
    /// `date`). Each stand-in's scoring is rendered as run 1 (`held-out`) and again as run 2 (`re-used, run 2`), so
    /// that both labels' wording is held, and the two stand-ins' documents are concatenated: twenty documents in all,
    /// the unchanged stand-in's run 1 and run 2, then the masked stand-in's run 1 and run 2. Both stand-ins are needed
    /// because some wording, such as the claim lines, depends on whether templates were masked. Their text is the
    /// documents' fixed wording, category IDs, numbers, the development hash, `commit` and `date`, and nothing
    /// held-out, so a literal piece of template markup found in them is public (HeldOutPrivacy.PublicText).
    ///
    /// It takes no held-out input, by construction: it reads those two files at their fixed places in the repository,
    /// which the held-out templates never lie in, and nothing else, and it writes and caches nothing. Held-out mode
    /// and the held-out check give the commit and date of their dry check's run log. Nil when either file cannot be
    /// read, or the templates, the fixture or the generation have an error, or there is no template.
    static func publicDocuments(repositoryRoot root: URL, commit: String, date: String) -> [String]? {
        let templatesURL = root.appendingPathComponent(HeldOutRunTests.developmentTemplatesPath)
        let fixtureURL = root.appendingPathComponent(Fixture.relativePath)
        guard let templatesData = try? Data(contentsOf: templatesURL),
              let fixtureData = try? Data(contentsOf: fixtureURL) else {
            return nil
        }
        let file = TemplateFile.read(templatesData, split: .development)
        let fixture = Fixture.read(fixtureData)
        let seed = CorpusGenerator.developmentSeed
        let generated = CorpusGenerator.generate(
            file,
            split: .development,
            seed: seed,
            development: [],
            fixture: fixture
        )
        let clean = file.errors.isEmpty && fixture.errors.isEmpty && generated.errors.isEmpty
        guard clean, !file.templates.isEmpty, let hash = generated.hash else {
            return nil
        }
        let corpus = HarnessCorpus(generated: generated, templates: file.templates, fixtureLines: fixture.lines)
        let section = HeldOutLog.Corpus(
            hash: hash,
            seed: seed,
            generatorCommit: commit,
            skippedForOverlap: 0,
            writerFixes: 0,
            recorded: date
        )
        // Each stand-in is scored once, for both runs: only the run number and label differ between them.
        let figures = cardLike(corpus)
        var documents: [String] = []
        for pathRuns in standIns(corpus) {
            for number in 1...2 {
                let run = HeldOutLog.Run(
                    number: number,
                    date: date,
                    commit: commit,
                    corpusHash: hash,
                    paths: HarnessPath.allCases
                )
                let input = HeldOutReport.Input(
                    run: run,
                    corpus: section,
                    pathRuns: pathRuns,
                    templates: file.templates,
                    cardLike: figures
                )
                documents += HeldOutReport.documents(input)
            }
        }
        return documents
    }

    // MARK: The templates' location

    /// The held-out templates file: an absolute path to an existing regular file that, after resolving symlinks, does
    /// not lie inside the repository root (PROTOCOL.md, "Kept private until retired") and has only one hard link. The
    /// path itself is never put in a message. Messages name `variable`; the held-out check gives its own variables.
    static func templatesLocation(
        _ path: String?,
        root: URL,
        variable: String = "NEXUS_BENCH_HELDOUT_TEMPLATES"
    ) -> Result<URL, Refusal> {
        guard let path, !path.isEmpty else {
            return .failure(Refusal(message: "\(variable) is not set"))
        }
        guard path.unicodeScalars.first == "/" else {
            return .failure(Refusal(message: "\(variable) is not an absolute path"))
        }
        guard let resolved = canonicalPath(path) else {
            return .failure(Refusal(message: "\(variable) does not name an existing file"))
        }
        // A regular file (S_ISREG), not a folder, FIFO, socket or device: reading a FIFO would block the run.
        var info = stat()
        guard stat(resolved, &info) == 0, info.st_mode & S_IFMT == S_IFREG else {
            return .failure(Refusal(message: "\(variable) does not name a regular file"))
        }
        guard let resolvedRoot = canonicalPath(root.path) else {
            return .failure(Refusal(message: "the repository root cannot be resolved"))
        }
        guard !lies(resolved, inside: resolvedRoot) else {
            return .failure(Refusal(message: "\(variable) names a file inside the repository; the "
                + "held-out templates stay outside it until the split is retired"))
        }
        guard let links = linkCount(resolved), links <= 1 else {
            return .failure(Refusal(message: "\(variable) names a file with more than one hard "
                + "link, and another link may lie inside the repository; give a file with one link"))
        }
        return .success(URL(fileURLWithPath: resolved))
    }

    /// The number of hard links to the file at `path` (st_nlink), or nil when it cannot be examined. A second link
    /// may lie inside the repository, where resolving symlinks cannot see it.
    static func linkCount(_ path: String) -> Int? {
        var info = stat()
        guard stat(path, &info) == 0 else {
            return nil
        }
        return Int(info.st_nlink)
    }

    /// The path with every symlink resolved (realpath(3)), or nil when it does not exist.
    static func canonicalPath(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else {
            return nil
        }
        defer {
            free(resolved)
        }
        return String(cString: resolved)
    }

    /// True when the resolved `path` lies inside the resolved `root`: by path components, or because one of its
    /// parent directories is the root's file (same device and inode), which a case-insensitive volume needs. If the
    /// root cannot be examined, the answer is true, which refuses the run.
    static func lies(_ path: String, inside root: String) -> Bool {
        let pathComponents = URL(fileURLWithPath: path).standardizedFileURL.pathComponents
        let rootComponents = URL(fileURLWithPath: root).standardizedFileURL.pathComponents
        if pathComponents.starts(with: rootComponents) {
            return true
        }
        guard let rootIdentity = identity(root) else {
            return true
        }
        var directory = (path as NSString).deletingLastPathComponent
        while true {
            if identity(directory) == rootIdentity {
                return true
            }
            if directory == "/" || directory.isEmpty {
                return false
            }
            directory = (directory as NSString).deletingLastPathComponent
        }
    }

    /// The device and inode of the file at `path`, or nil when it cannot be examined.
    private static func identity(_ path: String) -> [Int64]? {
        var info = stat()
        guard stat(path, &info) == 0 else {
            return nil
        }
        return [Int64(info.st_dev), Int64(bitPattern: UInt64(info.st_ino))]
    }
}
