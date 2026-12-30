// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusIntelligence
import NexusStorage

/// How one completed run went, for the session report: the page that asked, the route its engine
/// reported, what that route sent, and its timing.
struct RunRecord: Equatable {
    let page: Page
    /// The route label the engine reported, such as "Ollama · <model>" or "<host> · <model>". It names
    /// the model.
    let label: String
    /// Whether the engine reported a local route. Nil when it reported no route.
    let isLocal: Bool?
    /// What the route sent besides the request itself (`InferenceRoute.sources`).
    let sources: Set<ContextSource>
    let firstTokenMS: Double?
    let elapsedMS: Double
    /// The answer's entry in the session, or nil for a rubric score, which makes none.
    let entryID: UUID?
}

/// A Markdown record of one session, which the user saves from the toolbar (`SessionReportButton`).
///
/// Pure: it reads only what it is given, so tests build it from fixed input. Every text that came from
/// a person or a model (questions, answers, practice replies, feedback, quotes, improvements and route
/// labels) is written as quoted plain text through `MarkdownText`, so it cannot add a link, an image, a
/// heading, HTML or any other structure, except that a renderer may still auto-link a bare e-mail
/// address, which then shows its own address. Routes are as the engine reported them, and a request shared
/// with a cloud provider is marked in its heading and says what it sent. Rubric levels appear only
/// with their grounded quotes, as the Mock page shows them (CLAUDE.md, "Practice rubric").
///
/// Provisional: the layout and every word wait for the owner's review.
struct SessionReport {
    /// When the report was made.
    var exported: Date
    /// The page shown when the report was made.
    var page: Page
    /// The Live page's interview mode when the report was made.
    var liveMode: InterviewMode
    /// The Mock studio's track when the report was made.
    var mockTrack: InterviewMode
    /// This session's answers, oldest first.
    var entries: [SessionEntry]
    /// How each answer went, by entry id.
    var records: [UUID: RunRecord]
    var mockReviews: [MockReview]
    var rubricReviews: [RubricReview]
    /// An answer or a score was still being generated. It is not in the report.
    var generating = false

    /// Whether there is nothing to report.
    var isEmpty: Bool {
        entries.isEmpty && mockReviews.isEmpty && rubricReviews.isEmpty
    }

    /// The name the save panel suggests, such as "NEXUS AI session 2026-12-30 1405.md".
    func fileName(in timeZone: TimeZone = .current) -> String {
        "NEXUS AI session " + Self.format(exported, "yyyy-MM-dd HHmm", in: timeZone) + ".md"
    }

    /// The answers listed under "Questions and answers": every entry but those a Mock review shows.
    var listedAnswers: [SessionEntry] {
        let reviewed = Set(mockReviews.compactMap { $0.run?.entryID })
        return entries.filter { !reviewed.contains($0.id) }
    }

    /// The whole report, ending with a line break. Times are written in `timeZone`.
    func markdown(in timeZone: TimeZone = .current) -> String {
        var lines = header(in: timeZone)
        lines += latency()
        let answers = listedAnswers
        if !answers.isEmpty {
            lines += ["## Questions and answers", ""]
            for (index, entry) in answers.enumerated() {
                lines += answerSection(entry, number: index + 1, in: timeZone)
            }
        }
        if !mockReviews.isEmpty {
            lines += ["## Mock reviews", ""]
            for (index, review) in mockReviews.enumerated() {
                lines += mockSection(review, number: index + 1)
            }
        }
        if !rubricReviews.isEmpty {
            lines += ["## Rubric estimates", ""]
            lines += ["Each level is the model's estimate, shown only with a quote of the answer's own words that "
                      + "grounds it. A criterion without one shows Not scored. The rubric is a draft.", ""]
            for (index, review) in rubricReviews.enumerated() {
                lines += rubricSection(review, number: index + 1)
            }
        }
        while lines.last == "" {
            lines.removeLast()
        }
        return lines.joined(separator: "\n") + "\n"
    }

    // MARK: Sections

    private func header(in timeZone: TimeZone) -> [String] {
        var lines = ["# NEXUS AI session report", ""]
        lines.append("- Exported: " + Self.format(exported, "yyyy-MM-dd HH:mm xxx", in: timeZone))
        lines.append("- Page: " + page.rawValue)
        let livePage = page == .live || records.values.contains { $0.page == .live }
        if livePage {
            lines.append("- Live session mode: " + liveMode.rawValue)
        }
        if page == .mock || !mockReviews.isEmpty || !rubricReviews.isEmpty {
            lines.append("- Mock studio track: " + mockTrack.rawValue)
        }
        let answers = listedAnswers
        let answerRuns = answers.map { records[$0.id] }
        lines.append("- Answers: \(answers.count). Mock reviews: \(mockReviews.count). "
                     + "Rubric estimates: \(rubricReviews.count).")
        let mockRuns = mockReviews.map(\.run)
        let rubricRuns = rubricReviews.map(\.run)
        lines.append("- Shared with a cloud provider: answers \(Self.cloudCount(answerRuns)) of \(answers.count), "
                     + "Mock reviews \(Self.cloudCount(mockRuns)) of \(mockReviews.count), "
                     + "rubric estimates \(Self.cloudCount(rubricRuns)) of \(rubricReviews.count).")
        let unknown = (answerRuns + mockRuns + rubricRuns).filter { $0?.isLocal == nil }.count
        if unknown > 0 {
            lines.append("- Route not reported or not recorded: \(unknown).")
        }
        lines.append("")
        lines.append("Questions, answers and every other text from a person or a model are quoted as plain "
                     + "text, with Markdown characters escaped. Routes are as the inference engine reported them.")
        lines.append("")
        if generating {
            lines.append("An answer or a score was still being generated when this report was made. It is not "
                         + "included.")
            lines.append("")
        }
        return lines
    }

    private func latency() -> [String] {
        let first = entries.compactMap(\.firstTokenMS).sorted()
        let total = entries.map(\.elapsedMS).sorted()
        return [
            "## Latency",
            "",
            "Over this session's answers, as the Performance page measures them. Rubric scores are not included.",
            "",
            "- Answers: \(entries.count), of which \(first.count) have a first token",
            "- Time to first token: " + Self.percentiles(first),
            "- Total time: " + Self.percentiles(total),
            "",
        ]
    }

    private func answerSection(_ entry: SessionEntry, number: Int, in timeZone: TimeZone) -> [String] {
        let record = records[entry.id]
        var lines = ["### Answer \(number)" + Self.cloudMark(record), ""]
        lines.append("- Page: " + (record?.page.rawValue ?? "Not recorded"))
        lines.append("- Mode: " + MarkdownText.inline(entry.mode))
        lines.append("- Answered at: " + Self.format(entry.date, "HH:mm:ss", in: timeZone))
        lines.append("- Route: " + Self.routeName(record))
        lines.append("- Model: " + MarkdownText.inline(entry.model))
        lines.append("- Latency: " + Self.latency(first: entry.firstTokenMS, total: entry.elapsedMS))
        lines += Self.sharing(record)
        lines.append("")
        lines += Self.quoted("Question", entry.question)
        lines += Self.quoted("Answer", entry.answer)
        return lines
    }

    private func mockSection(_ review: MockReview, number: Int) -> [String] {
        var lines = ["### Mock review \(number)" + Self.cloudMark(review.run), ""]
        lines += Self.runLines(review.run)
        lines.append("")
        lines += Self.quoted("Interviewer's question", review.question)
        lines += Self.quoted("Your response", review.response)
        lines += Self.quoted("Feedback", review.feedback)
        return lines
    }

    private func rubricSection(_ review: RubricReview, number: Int) -> [String] {
        var lines = ["### Rubric estimate \(number)" + Self.cloudMark(review.run), ""]
        lines.append("- Track: " + review.track.rawValue)
        lines.append("- Rubric: " + RubricFamily(track: review.track).name + ", draft")
        lines += Self.runLines(review.run)
        lines.append("")
        lines += Self.quoted("Question", review.question)
        lines += Self.quoted("Your response", review.response)
        switch review.result {
        case .scored(let rows):
            for row in rows {
                lines += Self.criterionLines(row)
            }
        case .notScored(let problem):
            lines += Self.notScored("Whole answer", reason: problem.explanation)
        }
        return lines
    }

    /// One criterion: its level with the quote that grounds it and the improvement, or Not scored and
    /// why. A level is written only with its quote.
    private static func criterionLines(_ row: CriterionResult) -> [String] {
        switch row.outcome {
        case .scored(let score):
            var lines = ["#### " + MarkdownText.inline(row.criterion.name) + ": "
                         + MarkdownText.inline(score.level.name) + " (estimate)", ""]
            lines += quoted("Quote from the answer", score.evidence)
            lines += quoted("Improvement", score.improvement)
            return lines
        case .notScored(let problem):
            return notScored(row.criterion.name, reason: problem.explanation)
        }
    }

    private static func notScored(_ name: String, reason: String) -> [String] {
        ["#### " + MarkdownText.inline(name) + ": Not scored", "", MarkdownText.inline(reason), ""]
    }

    // MARK: Pieces

    /// The route, model, latency and cloud lines of a Mock review or a rubric score.
    private static func runLines(_ record: RunRecord?) -> [String] {
        guard let record else {
            return ["- Route: " + routeName(nil)]
        }
        var lines = ["- Route: " + routeName(record)]
        lines.append("- Model: " + MarkdownText.inline(record.label))
        lines.append("- Latency: " + latency(first: record.firstTokenMS, total: record.elapsedMS))
        lines += sharing(record)
        return lines
    }

    private static func routeName(_ record: RunRecord?) -> String {
        guard let record else {
            return "Not recorded"
        }
        switch record.isLocal {
        case .some(true):
            return "Local model"
        case .some(false):
            return "Cloud provider"
        case nil:
            return "Not reported by the inference engine"
        }
    }

    /// The heading's mark for a request shared with a cloud provider.
    private static func cloudMark(_ record: RunRecord?) -> String {
        record?.isLocal == false ? " · shared with a cloud provider" : ""
    }

    /// What a request shared with a cloud provider sent, or nothing for any other request.
    private static func sharing(_ record: RunRecord?) -> [String] {
        guard let record, record.isLocal == false else {
            return []
        }
        let sent = ContextSource.allCases.filter { record.sources.contains($0) }.map(\.sharingLabel)
        guard !sent.isEmpty else {
            return ["- Shared with the cloud provider: this request, with no other context."]
        }
        return ["- Shared with the cloud provider: this request, with " + list(sent) + "."]
    }

    private static func cloudCount(_ records: [RunRecord?]) -> Int {
        records.filter { $0?.isLocal == false }.count
    }

    /// A labelled block of quoted plain text, followed by a blank line.
    private static func quoted(_ label: String, _ text: String) -> [String] {
        let block = MarkdownText.quoted(text)
        return [label + ":", ""] + (block.isEmpty ? ["*(empty)*"] : block) + [""]
    }

    private static func latency(first: Double?, total: Double) -> String {
        let firstText = first.map { "first token " + milliseconds($0) + ", " } ?? "no first token, "
        return firstText + "total " + milliseconds(total)
    }

    private static func percentiles(_ sorted: [Double]) -> String {
        guard !sorted.isEmpty else {
            return "no samples"
        }
        return [50, 95, 99].map { percent in
            "p\(percent) " + milliseconds(percentile(sorted, percent) ?? 0)
        }.joined(separator: ", ")
    }

    /// The nearest-rank percentile of sorted values, as the Performance page computes it
    /// (`LibraryPanel.percentile`). Nil for no values.
    static func percentile(_ sorted: [Double], _ percent: Int) -> Double? {
        guard !sorted.isEmpty else {
            return nil
        }
        let rank = Int(ceil(Double(percent) * Double(sorted.count) / 100))
        return sorted[max(0, rank - 1)]
    }

    private static func milliseconds(_ value: Double) -> String {
        String(format: "%.1f ms", value)
    }

    /// "a", "a and b", "a, b and c".
    private static func list(_ items: [String]) -> String {
        guard items.count > 1 else {
            return items.first ?? ""
        }
        return items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
    }

    private static func format(_ date: Date, _ pattern: String, in timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

/// Writes untrusted text into Markdown as plain text.
///
/// Each ASCII punctuation character that can start or shape Markdown, in CommonMark, GitHub or common
/// editors, is written after a backslash, which CommonMark allows before any ASCII punctuation: all of
/// them but the six that never do (" ' , ; ? /). So no link, image, heading, list, table, code, HTML,
/// entity, autolink, mention or emphasis can form, with one exception: GitHub-flavoured Markdown still
/// auto-links a bare e-mail address, whose visible text is then the address itself
/// (`testABareEmailAddressIsTheOnlyLinkAndShowsItsOwnAddress`). Control characters other than the tab, and the
/// bidirectional marks, embeddings, overrides and isolates, become U+FFFD, so they cannot hide or
/// reorder the text.
enum MarkdownText {
    static let escaped: Set<Unicode.Scalar> = Set("!#$%&()*+-.:<=>@[\\]^_`{|}~".unicodeScalars)
    static let replacement: Unicode.Scalar = "\u{FFFD}"
    private static let noBreakSpace = "\u{00A0}"

    /// One line for a list item or a heading: line breaks become spaces, and the ends are trimmed.
    static func inline(_ text: String) -> String {
        let joined = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        return escape(joined.trimmingCharacters(in: .whitespaces))
    }

    /// `text` as the lines of a block quote, each starting with ">", or no lines when it is blank.
    ///
    /// Every line break of the text (any `Character.isNewline`) starts a new quoted line, so no line
    /// can leave the quote. A line is joined to the next by a hard line break (a final backslash),
    /// so the text keeps its lines; a blank line stays a blank quoted line. Leading spaces and tabs
    /// become no-break spaces (a tab four), so an indented line keeps its indent and cannot start a
    /// code block. Trailing spaces and tabs, and blank lines at the start and the end, are dropped.
    static func quoted(_ text: String) -> [String] {
        var lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map {
            String($0)
        }
        while let first = lines.first, isBlank(first) {
            lines.removeFirst()
        }
        while let last = lines.last, isBlank(last) {
            lines.removeLast()
        }
        var result: [String] = []
        for (index, line) in lines.enumerated() {
            guard !isBlank(line) else {
                result.append(">")
                continue
            }
            let hardBreak = index + 1 < lines.count && !isBlank(lines[index + 1])
            result.append("> " + indented(line) + (hardBreak ? "\\" : ""))
        }
        return result
    }

    /// `text` with every character in `escaped` after a backslash, and hidden characters replaced.
    static func escape(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if isHidden(scalar) {
                result.append(replacement)
            } else {
                if escaped.contains(scalar) {
                    result.append("\\")
                }
                result.append(scalar)
            }
        }
        return String(result)
    }

    /// Controls other than the tab, and the bidirectional formatting characters.
    static func isHidden(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x09:
            return false
        case 0x00...0x1F, 0x7F...0x9F:
            return true
        case 0x061C, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069:
            return true
        default:
            return false
        }
    }

    private static func isBlank(_ line: String) -> Bool {
        line.allSatisfy { $0 == " " || $0 == "\t" }
    }

    /// The line, escaped, with its leading spaces and tabs as no-break spaces and its trailing ones dropped.
    private static func indented(_ line: String) -> String {
        let body = line.drop { $0 == " " || $0 == "\t" }
        var lead = ""
        for character in line[line.startIndex..<body.startIndex] {
            lead += character == "\t" ? String(repeating: noBreakSpace, count: 4) : noBreakSpace
        }
        var trimmed = body
        while let last = trimmed.last, last == " " || last == "\t" {
            trimmed.removeLast()
        }
        return lead + escape(String(trimmed))
    }
}
