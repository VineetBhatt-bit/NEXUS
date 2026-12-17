// Copyright (c) 2026 Vineet Bhatt
// The held-out run log's format (harness step 7, spec §1; PROTOCOL.md, "Held-out split", "Run log"): parsing,
// validation, the next entry and the append. It reads and writes only the URL its caller gives; the default tests
// (HeldOutTests) give temporary files, and only the opt-in HeldOutRunTests gives benchmarks/results/heldout-runs.md.
// A parse error names its line number only, never the line.

import Foundation

/// The run log, benchmarks/results/heldout-runs.md (PROTOCOL.md, "Run log"): a corpus section written by hand before
/// the first scoring, then one row per run. It is parsed strictly, by Unicode scalars, and any deviation is reported
/// by its line number only. Held-out mode never writes the corpus section; it only appends rows.
enum HeldOutLog {
    static let relativePath = "benchmarks/results/heldout-runs.md"
    static let cleanTree = "clean"
    static let firstLabel = "held-out"

    /// The lines before the corpus fields.
    static let head = [
        "# Held-out runs of the redaction benchmark",
        "",
        "## Corpus",
        "",
        "| Field | Value |",
        "|---|---|"
    ]

    /// The corpus fields, in order.
    static let fieldNames = [
        "Held-out corpus hash",
        "Seed",
        "Generator commit",
        "Templates skipped as overlapping the development split",
        "Writer fixes before the hash",
        "Recorded"
    ]

    /// The lines between the corpus fields and the run rows.
    static let runsHead = [
        "",
        "## Runs",
        "",
        "| Run | Date | Commit | Working tree | Corpus hash | Label | Paths |",
        "|---|---|---|---|---|---|---|"
    ]

    /// The corpus section's values.
    struct Corpus: Equatable {
        let hash: String
        let seed: UInt64
        let generatorCommit: String
        let skippedForOverlap: Int
        let writerFixes: Int
        let recorded: String
    }

    /// One run row. Its working tree is always `clean` and its label follows from its number.
    struct Run: Equatable {
        let number: Int
        let date: String
        let commit: String
        let corpusHash: String
        let paths: [HarnessPath]

        var label: String {
            HeldOutLog.label(run: number)
        }
    }

    struct Log: Equatable {
        let corpus: Corpus
        let runs: [Run]
    }

    /// A deviation from the format, named by its 1-based line number only.
    struct ParseError: Error, Equatable, CustomStringConvertible {
        let line: Int

        var description: String {
            "the run log does not parse at line \(line)"
        }
    }

    enum AppendError: Error, Equatable {
        /// The file is no longer the bytes the run parsed; nothing was written.
        case changedSinceRead
        /// The atomic write failed, so the file is as it was.
        case notWritten
        /// The file was written but does not read back as the parsed log with the run as its last row.
        case notConfirmed
    }

    /// Run 1 is `held-out`; every later run is `re-used, run k` (PROTOCOL.md, "Run log").
    static func label(run number: Int) -> String {
        number == 1 ? firstLabel : "re-used, run \(number)"
    }

    // MARK: Parsing

    static func parse(_ data: Data) throws -> Log {
        let lines = try scalarLines(data)
        var index = 0
        for text in head {
            try expect(lines, index, text)
            index += 1
        }
        var values: [String] = []
        for name in fieldNames {
            guard let value = fieldValue(lines, index, name) else {
                throw ParseError(line: index + 1)
            }
            values.append(value)
            index += 1
        }
        let corpus = try corpusSection(values, firstLine: head.count + 1)
        for text in runsHead {
            try expect(lines, index, text)
            index += 1
        }
        var runs: [Run] = []
        while index < lines.count {
            guard let run = runRow(lines[index], number: runs.count + 1, corpusHash: corpus.hash) else {
                throw ParseError(line: index + 1)
            }
            runs.append(run)
            index += 1
        }
        return Log(corpus: corpus, runs: runs)
    }

    /// The file's lines as scalars. A final LF must end the file, so the piece after it is empty; every other piece
    /// is a line, which must be valid UTF-8.
    private static func scalarLines(_ data: Data) throws -> [[Unicode.Scalar]] {
        var pieces = [UInt8](data).split(separator: 0x0A, omittingEmptySubsequences: false).map(Array.init)
        guard pieces.count >= 2, pieces.last?.isEmpty == true else {
            throw ParseError(line: max(1, pieces.count))
        }
        pieces.removeLast()
        var lines: [[Unicode.Scalar]] = []
        for (offset, piece) in pieces.enumerated() {
            let text = String(decoding: piece, as: UTF8.self)
            guard Array(text.utf8) == piece else {
                throw ParseError(line: offset + 1)
            }
            lines.append(Array(text.unicodeScalars))
        }
        return lines
    }

    private static func expect(_ lines: [[Unicode.Scalar]], _ index: Int, _ text: String) throws {
        guard index < lines.count, lines[index].elementsEqual(text.unicodeScalars) else {
            throw ParseError(line: index + 1)
        }
    }

    /// The value of the line `| name | value |`, or nil when the line is not one or the value is empty.
    private static func fieldValue(_ lines: [[Unicode.Scalar]], _ index: Int, _ name: String) -> String? {
        guard index < lines.count else {
            return nil
        }
        let line = lines[index]
        let prefix = Array(("| " + name + " | ").unicodeScalars)
        let suffix = Array(" |".unicodeScalars)
        guard line.count > prefix.count + suffix.count, line.starts(with: prefix),
              line.suffix(suffix.count).elementsEqual(suffix) else {
            return nil
        }
        return string(line[prefix.count..<(line.count - suffix.count)])
    }

    private static func corpusSection(_ values: [String], firstLine: Int) throws -> Corpus {
        guard isLowerHex(values[0], count: 64) else {
            throw ParseError(line: firstLine)
        }
        guard decimal(values[1]), let seed = UInt64(values[1]) else {
            throw ParseError(line: firstLine + 1)
        }
        guard isLowerHex(values[2], count: 40) else {
            throw ParseError(line: firstLine + 2)
        }
        guard decimal(values[3]), let skipped = Int(values[3]) else {
            throw ParseError(line: firstLine + 3)
        }
        guard decimal(values[4]), let fixes = Int(values[4]) else {
            throw ParseError(line: firstLine + 4)
        }
        guard isDate(values[5]) else {
            throw ParseError(line: firstLine + 5)
        }
        return Corpus(
            hash: values[0],
            seed: seed,
            generatorCommit: values[2],
            skippedForOverlap: skipped,
            writerFixes: fixes,
            recorded: values[5]
        )
    }

    /// A run row with the expected number, label and corpus hash, written exactly as `row` writes it; nil otherwise.
    private static func runRow(_ line: [Unicode.Scalar], number: Int, corpusHash: String) -> Run? {
        let open = Array("| ".unicodeScalars)
        let close = Array(" |".unicodeScalars)
        guard line.count >= open.count + close.count, line.starts(with: open),
              line.suffix(close.count).elementsEqual(close) else {
            return nil
        }
        let inner = Array(line[open.count..<(line.count - close.count)])
        let cells = split(inner, by: Array(" | ".unicodeScalars)).map { string($0[...]) }
        guard cells.count == 7, decimal(cells[0]), Int(cells[0]) == number else {
            return nil
        }
        guard isDate(cells[1]), isLowerHex(cells[2], count: 40), same(cells[3], cleanTree) else {
            return nil
        }
        guard same(cells[4], corpusHash), same(cells[5], label(run: number)), let paths = pathList(cells[6]) else {
            return nil
        }
        let run = Run(number: number, date: cells[1], commit: cells[2], corpusHash: corpusHash, paths: paths)
        guard row(run).unicodeScalars.elementsEqual(line) else {
            return nil
        }
        return run
    }

    /// Path names joined by ", ": at least one, each a harness path, distinct and in the harness's order.
    private static func pathList(_ text: String) -> [HarnessPath]? {
        var paths: [HarnessPath] = []
        for part in split(Array(text.unicodeScalars), by: Array(", ".unicodeScalars)) {
            guard let path = HarnessPath(name: string(part[...])) else {
                return nil
            }
            paths.append(path)
        }
        let order = paths.compactMap { HarnessPath.allCases.firstIndex(of: $0) }
        guard !paths.isEmpty, zip(order, order.dropFirst()).allSatisfy({ $0 < $1 }) else {
            return nil
        }
        return paths
    }

    // MARK: Writing

    /// The row of `run`, without its LF.
    static func row(_ run: Run) -> String {
        let cells = [
            "\(run.number)",
            run.date,
            run.commit,
            cleanTree,
            run.corpusHash,
            label(run: run.number),
            pathNames(run.paths)
        ]
        return "| " + cells.joined(separator: " | ") + " |"
    }

    static func pathNames(_ paths: [HarnessPath]) -> String {
        paths.map(\.name).joined(separator: ", ")
    }

    /// The next run's entry: numbered after the log's last row, with the corpus section's hash.
    static func nextRun(after log: Log, date: String, commit: String, paths: [HarnessPath]) -> Run {
        Run(number: log.runs.count + 1, date: date, commit: commit, corpusHash: log.corpus.hash, paths: paths)
    }

    /// The file's bytes with `run`'s row and an LF added at the end; the earlier bytes are kept as they are.
    static func appending(_ run: Run, to data: Data) -> Data {
        data + Data((row(run) + "\n").utf8)
    }

    /// Appends `run` to the log at `url` by writing the whole file atomically, after checking that the file still
    /// holds `readBytes`, which parsed as `readLog`. Then reads the file back and confirms that it is the earlier bytes
    /// plus exactly one row, which parses as `run` and is the last row. Returns the log read back.
    static func append(_ run: Run, to url: URL, readBytes: Data, readLog: Log) throws -> Log {
        guard let current = try? Data(contentsOf: url), current == readBytes else {
            throw AppendError.changedSinceRead
        }
        let appended = appending(run, to: readBytes)
        do {
            try appended.write(to: url, options: .atomic)
        } catch {
            throw AppendError.notWritten
        }
        guard let back = try? Data(contentsOf: url), back == appended, back.starts(with: readBytes),
              let log = try? parse(back), log.corpus == readLog.corpus, log.runs.count == readLog.runs.count + 1,
              log.runs.last == run else {
            throw AppendError.notConfirmed
        }
        return log
    }

    // MARK: Values

    /// The ISO date of `date` in the Gregorian calendar at `timeZone`, as YYYY-MM-DD.
    static func isoDate(_ date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        func padded(_ value: Int?, _ width: Int) -> String {
            let digits = String(value ?? 0)
            return String(repeating: "0", count: max(0, width - digits.count)) + digits
        }
        return padded(parts.year, 4) + "-" + padded(parts.month, 2) + "-" + padded(parts.day, 2)
    }

    /// True for YYYY-MM-DD naming a day of the Gregorian calendar, year 1 or later.
    static func isDate(_ text: String) -> Bool {
        let scalars = Array(text.unicodeScalars)
        guard scalars.count == 10, scalars[4] == "-", scalars[7] == "-" else {
            return false
        }
        let digitIndices = [0, 1, 2, 3, 5, 6, 8, 9]
        guard digitIndices.allSatisfy({ isDigit(scalars[$0]) }) else {
            return false
        }
        func number(_ range: Range<Int>) -> Int {
            range.reduce(0) { $0 * 10 + Int(scalars[$1].value) - 48 }
        }
        let year = number(0..<4)
        let month = number(5..<7)
        let day = number(8..<10)
        guard year >= 1, (1...12).contains(month), day >= 1 else {
            return false
        }
        return day <= daysIn(month: month, year: year)
    }

    private static func daysIn(month: Int, year: Int) -> Int {
        switch month {
        case 2:
            let leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
            return leap ? 29 : 28
        case 4, 6, 9, 11:
            return 30
        default:
            return 31
        }
    }

    /// True for exactly `count` scalars, each 0-9 or a-f.
    static func isLowerHex(_ text: String, count: Int) -> Bool {
        let scalars = Array(text.unicodeScalars)
        return scalars.count == count && scalars.allSatisfy { isDigit($0) || ("a"..."f").contains($0) }
    }

    /// True for a decimal numeral with no sign and no leading zero; `0` itself is one.
    private static func decimal(_ text: String) -> Bool {
        let scalars = Array(text.unicodeScalars)
        guard !scalars.isEmpty, scalars.allSatisfy(isDigit) else {
            return false
        }
        return scalars.count == 1 || scalars[0] != "0"
    }

    private static func isDigit(_ scalar: Unicode.Scalar) -> Bool {
        ("0"..."9").contains(scalar)
    }

    private static func same(_ left: String, _ right: String) -> Bool {
        left.unicodeScalars.elementsEqual(right.unicodeScalars)
    }

    private static func string(_ scalars: ArraySlice<Unicode.Scalar>) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    /// The scalars split at every occurrence of `separator`, from the left.
    private static func split(_ scalars: [Unicode.Scalar], by separator: [Unicode.Scalar]) -> [[Unicode.Scalar]] {
        var parts: [[Unicode.Scalar]] = []
        var current: [Unicode.Scalar] = []
        var index = 0
        while index < scalars.count {
            let end = index + separator.count
            if end <= scalars.count && scalars[index..<end].elementsEqual(separator) {
                parts.append(current)
                current = []
                index = end
            } else {
                current.append(scalars[index])
                index += 1
            }
        }
        parts.append(current)
        return parts
    }
}
