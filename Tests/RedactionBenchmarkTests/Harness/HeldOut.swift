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
        // 4b. Before the entry is appended: the privacy check's control, and a dry check of the documents' fixed text.
        let control = HeldOutPrivacy.control(items: items, templates: file.templates)
        guard control.passes else {
            return refuse("the privacy check's control did not find every kind it was given")
        }
        if let message = dryCheck(corpus: corpus, log: log, date: date, commit: commit, templates: file.templates) {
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
            outputs: pathRuns.map(\.outputs)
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

    /// The documents laid out from a stand-in scoring that leaves every item as it is (no redactor, the app's or any
    /// other), checked like the real ones. A held-out text that collides with the documents' fixed words, category
    /// IDs or layout is found here, before the entry is appended, rather than after it, when the run could only fail
    /// safe. Its numbers differ from the real run's, so the check after scoring still runs. Nil when it passes.
    /// Internal, with its two parts, so that the held-out check (HeldOutCheck.swift) runs the same check before the
    /// hash is recorded, laying out the documents once.
    static func dryCheck(
        corpus: HarnessCorpus,
        log: HeldOutLog.Log,
        date: String,
        commit: String,
        templates: [Template]
    ) -> String? {
        let documents = dryDocuments(corpus: corpus, log: log, date: date, commit: commit, templates: templates)
        let check = dryFindings(documents, corpus: corpus, templates: templates)
        guard !check.findings.isEmpty else {
            return nil
        }
        return "held-out text collides with the documents' fixed text, so the run would fail safe after its entry: "
            + check.indices
    }

    /// The dry check's search: every held-out item, template ID, shape and literal piece against the documents.
    static func dryFindings(
        _ documents: [String],
        corpus: HarnessCorpus,
        templates: [Template]
    ) -> HeldOutPrivacy.Result {
        HeldOutPrivacy.check(
            documents: documents,
            items: corpus.items.map(\.corpusItem),
            templates: templates,
            outputs: []
        )
    }

    /// The documents the dry check checks: those a run would print, from the stand-in scoring that leaves every item
    /// as it is. The held-out check also reads them, to say which kind of text and which template collide.
    static func dryDocuments(
        corpus: HarnessCorpus,
        log: HeldOutLog.Log,
        date: String,
        commit: String,
        templates: [Template]
    ) -> [String] {
        let entry = HeldOutLog.nextRun(after: log, date: date, commit: commit, paths: HarnessPath.allCases)
        let pathRuns = HeldOutScoring.scoreAll(corpus) { _ in { $0 } }
        let input = HeldOutReport.Input(
            run: entry,
            corpus: log.corpus,
            pathRuns: pathRuns,
            templates: templates,
            cardLike: cardLike(corpus)
        )
        return HeldOutReport.documents(input)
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
