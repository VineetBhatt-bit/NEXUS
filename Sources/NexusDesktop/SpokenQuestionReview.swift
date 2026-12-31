// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusCapture
import NexusIntelligence

/// A frozen copy of the spoken lines the user reviews before "Answer spoken question" sends
/// anything (DESK-R1). A pure value: it holds no capture or UI, so it can be tested directly.
///
/// The user sees the question that will be asked, the lines that will be sent as the
/// transcript, and the exact excerpt after redaction and fitting. Speech that arrives later
/// is never added; `newerSpeech(in:)` only counts it. The screen text shown at the freeze is kept
/// too, and a newer reading never replaces it (OCR-NOT-FROZEN).
struct SpokenQuestionReview: Equatable {
    /// Tells this review apart from a later one, so an answer is credited to the review it was for.
    let id = UUID()
    /// The frozen lines, oldest first. Lines without text are left out.
    let lines: [TranscriptLine]
    let frozenAt: Date
    /// The screen text the Live page showed when the review was frozen, or `.none`. Answering
    /// attaches this copy, never a newer reading, when "Attach this OCR text" is on (OCR-NOT-FROZEN).
    let screen: ScreenTextSnapshot
    /// The line the question comes from. It is always selected and never left out to fit.
    private(set) var anchor: TranscriptLine.ID
    private(set) var selected: Set<TranscriptLine.ID>
    /// The question the user can edit. It is sent redacted, as `sentQuestion`. It is redacted on
    /// its own, so a mask that depends on the neighbouring line applies to the excerpt only.
    ///
    /// The suggestion taken from a heard line has its chat-template and role markers replaced, as the
    /// excerpt has (`InjectionGuard`), so the editor shows exactly what is sent and a marker heard on
    /// system audio never goes out raw. What the user types is their request, like a typed question,
    /// and is sent as typed.
    var question: String {
        didSet {
            answeredAt = nil
        }
    }
    /// What will be sent as the transcript: the selected lines that fit, redacted and clipped.
    private(set) var excerpt = ""
    /// Selected lines dropped, oldest first, so the excerpt fits within 8,000 bytes.
    private(set) var leftOutToFit: Set<TranscriptLine.ID> = []
    /// Whether redaction replaced anything in the excerpt.
    private(set) var hasMaskedText = false
    /// When an answer to exactly this question and excerpt last arrived, or nil. Any edit clears it.
    private(set) var answeredAt: Date?

    /// Nil when no line has text. An unknown `anchor` falls back to the detected one. A repeated
    /// line ID keeps its first line.
    init?(lines: [TranscriptLine], anchor: TranscriptLine.ID? = nil, frozenAt: Date = Date(),
          screen: ScreenTextSnapshot = .none) {
        var seen: Set<TranscriptLine.ID> = []
        let spoken = lines.filter { line in
            let hasText = !line.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            return hasText && seen.insert(line.id).inserted
        }
        let chosen = anchor.flatMap { id in spoken.first { $0.id == id }?.id }
        guard let line = chosen ?? Self.detectedAnchor(in: spoken) else {
            return nil
        }
        self.lines = spoken
        self.frozenAt = frozenAt
        self.screen = screen
        self.anchor = line
        selected = Self.defaultSelection(anchor: line, in: spoken)
        question = Self.suggestion(spoken.first { $0.id == line }?.text ?? "")
        refresh()
    }

    /// The question as it will be sent.
    var sentQuestion: String {
        TranscriptExcerpt.redacted(question)
    }

    /// Whether there is a question and a transcript to send.
    var canSend: Bool {
        !sentQuestion.isEmpty && !excerpt.isEmpty
    }

    /// The newest line that sounds like a question from system audio (usually the interviewer),
    /// else the newest system-audio line, else the newest question-like line, else the newest.
    static func detectedAnchor(in lines: [TranscriptLine]) -> TranscriptLine.ID? {
        let system = lines.filter { $0.source == TranscriptLine.systemAudio }
        let question = { (line: TranscriptLine) in SpokenQuestion.resembles(line.text) }
        let line = system.last(where: question) ?? system.last ?? lines.last(where: question) ?? lines.last
        return line?.id
    }

    /// The anchor, up to two lines just before it and one just after, from the anchor's source
    /// only, so the candidate's own microphone speech is usually left out.
    static func defaultSelection(anchor: TranscriptLine.ID, in lines: [TranscriptLine]) -> Set<TranscriptLine.ID> {
        guard let index = lines.firstIndex(where: { $0.id == anchor }) else {
            return []
        }
        let source = lines[index].source
        var chosen: Set<TranscriptLine.ID> = [anchor]
        var before = index - 1
        while before >= 0 && index - before <= 2 && lines[before].source == source {
            chosen.insert(lines[before].id)
            before -= 1
        }
        if index + 1 < lines.count && lines[index + 1].source == source {
            chosen.insert(lines[index + 1].id)
        }
        return chosen
    }

    /// Ticks or unticks a line. The anchor stays ticked.
    mutating func setSelected(_ id: TranscriptLine.ID, _ isSelected: Bool) {
        guard id != anchor, lines.contains(where: { $0.id == id }) else {
            return
        }
        if isSelected {
            selected.insert(id)
        } else {
            selected.remove(id)
        }
        refresh()
    }

    /// Makes another line the question: it becomes the anchor, is ticked, and fills the editor.
    mutating func useAsQuestion(_ id: TranscriptLine.ID) {
        guard let line = lines.first(where: { $0.id == id }) else {
            return
        }
        anchor = id
        selected.insert(id)
        question = Self.suggestion(line.text)
        refresh()
    }

    /// The question suggested from a heard line: redacted, then its markers replaced. Redaction runs
    /// first, so a placeholder never uncovers part of a masked secret.
    static func suggestion(_ heard: String) -> String {
        InjectionGuard.neutralised(TranscriptExcerpt.redacted(heard))
    }

    /// Records that an answer arrived to a request that sent `sentQuestion` and `excerpt`, so the
    /// card offers to ask again. It counts only when the review still holds exactly that question
    /// and excerpt: an edit made while the answer ran leaves the review unanswered.
    mutating func markAnswered(sentQuestion: String, excerpt: String, at date: Date = Date()) {
        guard sentQuestion == self.sentQuestion, excerpt == self.excerpt else {
            return
        }
        answeredAt = date
    }

    /// How many lines in `current` hold speech the review does not: new lines, or lines whose
    /// text changed since the freeze. A line that only became final is not newer speech.
    func newerSpeech(in current: [TranscriptLine]) -> Int {
        let frozen = Dictionary(lines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return current.filter { line in
            guard !line.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return false
            }
            guard let old = frozen[line.id] else {
                return true
            }
            return old.text != line.text
        }.count
    }

    /// Recomputes what is sent: the anchor and as many of the newest other selected lines as fit
    /// within 8,000 bytes once redacted. Older selected lines are dropped first; the anchor never
    /// is, and `prepare` clips it if it alone is too long. The count is found by binary search,
    /// so a tick costs a few redactions rather than one per dropped line.
    private mutating func refresh() {
        let others = lines.filter { selected.contains($0.id) && $0.id != anchor }
        func text(keepingNewest count: Int) -> String {
            let keep = Set(others.suffix(count).map(\.id)).union([anchor])
            return lines.filter { keep.contains($0.id) }.map(\.rendered).joined(separator: "\n")
        }
        func fits(_ count: Int) -> Bool {
            TranscriptExcerpt.redacted(text(keepingNewest: count)).utf8.count <= TranscriptExcerpt.byteLimit
        }
        var count = others.count
        if !fits(count) {
            // Largest count known to fit (or none), and smallest known not to.
            var low = 0
            var high = count
            while high - low > 1 {
                let middle = (low + high) / 2
                if fits(middle) {
                    low = middle
                } else {
                    high = middle
                }
            }
            count = low
        }
        answeredAt = nil
        let keptIDs = Set(others.suffix(count).map(\.id)).union([anchor])
        leftOutToFit = selected.subtracting(keptIDs)
        excerpt = TranscriptExcerpt.prepare(text(keepingNewest: count))
        hasMaskedText = excerpt.contains("[redacted]")
    }
}
