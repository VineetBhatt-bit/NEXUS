// Copyright (c) 2026 Vineet Bhatt
// The held-out mode's strict privacy check and its control (harness step 7, spec §4). Held-out templates are private
// until the split is retired, so their IDs, shapes and literal markup are forbidden in the documents as well as the
// generated texts. A finding is reported by document and line index only.
//
// Deliberate departure from spec §4: the spec lists "each held-out item text, span text" with no length floor, but
// this check searches item texts and span texts only at 8 scalars or more, as the development check does. Shorter
// ones are counted, not searched, and the summary prints that count. The reason: the documents print counts, figures
// and fixed words, so a short held-out text (a 3-digit value, a 6-digit pin, a short word) would match them by chance
// and be a false finding. That finding comes after the run entry is appended, so it would fail the run and use up
// the split's only counted run. Runs of 8 scalars of longer spans, outputs and literal pieces of 8 or more scalars,
// and template IDs and shapes at any length, are searched as the spec says.
//
// Owner decision, 2026-12-18: a literal piece of template markup (literal text or a CHOICE option) that occurs inside
// one of the public documents is public, and is not searched for. The public documents are the documents a held-out
// run prints, laid out from public data only (HeldOutRun.publicDocuments: the development split, each of the dry
// check's two stand-in scorings, one that leaves every item as it is and one that masks every item whole, a
// provisional run log with the development hash and seed, and the run's commit and date, each rendered as run 1 and as
// run 2), so they hold the documents' fixed wording, the claim wording of masked and of unmasked templates included,
// and no held-out text. The reason: running the development templates as a held-out delivery left 9 collisions in 3
// templates, all ordinary prose (" of the ", " is the ", the CHOICE option "development") that equals the fixed
// wording by chance; the documents print that wording whatever the templates hold, so it reveals nothing, and each
// such collision would only cost the writer a rewrite. Only literal pieces are exempt: template IDs, shapes, item
// texts, span texts and runs, and outputs stay strict wherever they occur.

/// The strict privacy check (step 7 spec, §4). Unlike the development check, nothing held-out is public: every
/// held-out item text, span text and run of 8 scalars of a span of 8 or more scalars, every redactor output, template
/// ID, shape sentence and private literal piece of template markup is forbidden in every document. Item texts, span
/// texts, outputs and literal pieces are checked at 8 scalars or more, as the development check does, and shorter
/// ones are counted (for item and span texts this departs from spec §4 on purpose; see the file's header); template
/// IDs and shapes are checked at any length. Category IDs, OTHER-* IDs, fixed words and numbers are the only other
/// text a document holds, so a held-out text that collides with them makes the run fail safe. Placeholder arguments
/// other than CHOICE options, and literal text or CHOICE options inside a category ID or OTHER-* ID, are not private
/// pieces (see `literalPieces`): the documents print them whatever the templates hold. Nor is a literal piece of 8 or
/// more scalars that occurs inside a public document (`PublicText`), which is counted and not searched; nothing else
/// is exempt because the public documents hold it.
enum HeldOutPrivacy {
    static let length = 8

    enum Kind: Int, CaseIterable {
        case itemText
        case spanText
        case spanRun
        case output
        case templateID
        case shape
        case literalPiece

        /// The kinds the control looks for (spec §4).
        static let controlled: [Kind] = [.itemText, .spanRun, .templateID, .shape, .literalPiece]

        var name: String {
            switch self {
            case .itemText:
                return "item text"
            case .spanText:
                return "span text"
            case .spanRun:
                return "span run"
            case .output:
                return "redactor output"
            case .templateID:
                return "template ID"
            case .shape:
                return "shape sentence"
            case .literalPiece:
                return "literal piece"
            }
        }
    }

    /// A forbidden text found in a document, by 0-based document and line index.
    struct Finding: Hashable {
        let document: Int
        let line: Int
        let kind: Kind
    }

    struct Result {
        let documents: Int
        /// Findings in document, line and kind order, without repeats.
        let findings: [Finding]
        /// Texts checked, by `Kind.rawValue`.
        let checked: [Int]
        /// Item texts, span texts, outputs and literal pieces shorter than `length` scalars, counted and not checked.
        let shorterThanLength: Int
        /// Literal pieces of `length` or more scalars that occur inside a public document: public, counted and not
        /// checked.
        let publicPieces: Int

        /// The findings as document and line indices only, for a failure message.
        var indices: String {
            var seen = Set<[Int]>()
            var parts: [String] = []
            for finding in findings where seen.insert([finding.document, finding.line]).inserted {
                parts.append("document \(finding.document) line \(finding.line)")
            }
            return parts.joined(separator: "; ")
        }
    }

    /// The check of `documents`. A literal piece of `length` or more scalars that `publicText` holds is public and
    /// is not searched for; the default, `PublicText.none`, holds nothing, so every piece is searched.
    static func check(
        documents: [String],
        items: [CorpusItem],
        templates: [Template],
        outputs: [[String]],
        publicText: PublicText = .none
    ) -> Result {
        var search = Search(documents: documents)
        var checked = [Int](repeating: 0, count: Kind.allCases.count)
        var shorter = 0
        var publicPieces = 0
        func find(_ needle: ArraySlice<UInt32>, _ kind: Kind, minimum: Int) {
            guard needle.count >= max(1, minimum) else {
                shorter += 1
                return
            }
            checked[kind.rawValue] += 1
            search.find(needle, kind)
        }
        for item in items {
            let scalars = item.text.unicodeScalars.map(\.value)
            find(scalars[...], .itemText, minimum: length)
            for span in item.spans {
                find(scalars[span.start..<span.end], .spanText, minimum: length)
                guard span.end - span.start >= length else {
                    continue
                }
                for start in span.start...(span.end - length) {
                    find(scalars[start..<start + length], .spanRun, minimum: length)
                }
            }
        }
        for pathOutputs in outputs {
            for output in pathOutputs {
                find(output.unicodeScalars.map(\.value)[...], .output, minimum: length)
            }
        }
        for template in templates {
            find(template.id.unicodeScalars.map(\.value)[...], .templateID, minimum: 1)
            if let shape = template.shape {
                find(shape.unicodeScalars.map(\.value)[...], .shape, minimum: 1)
            }
            for piece in literalPieces(template) {
                // Only a piece long enough to be searched can be public; a shorter one is counted as shorter.
                if piece.count >= length, publicText.holds(piece[...]) {
                    publicPieces += 1
                } else {
                    find(piece[...], .literalPiece, minimum: length)
                }
            }
        }
        let findings = search.findings.sorted { left, right in
            [left.document, left.line, left.kind.rawValue].lexicographicallyPrecedes(
                [right.document, right.line, right.kind.rawValue]
            )
        }
        return Result(
            documents: documents.count,
            findings: findings,
            checked: checked,
            shorterThanLength: shorter,
            publicPieces: publicPieces
        )
    }

    /// The IDs a held-out run's documents print whatever the templates hold: every Appendix A category ID (OTHER and
    /// SRC-FIXTURE included) and every OTHER-* ID, as Categories.swift lists them.
    static let printedIDs: [[UInt32]] = {
        let ids = Categories.covered + Categories.knownGap + Categories.ordinary + Categories.policy
            + [Categories.other, Categories.projectSource] + Categories.otherShapes
        return ids.map { $0.unicodeScalars.map(\.value) }
    }()

    /// Every private literal piece of a template's markup, of any length: each literal text segment, in context or in
    /// a span, and each CHOICE option. Three kinds of text are left out, because the documents print them whatever
    /// the templates hold, so they reveal nothing about the split, and searching for them would only refuse a
    /// realistic split (running the development templates as a held-out delivery found 64 such collisions in 31
    /// templates):
    /// - a placeholder argument other than a CHOICE option: a PHONE format or style, a length, a count, a NUM range, a
    ///   card network, layout or separator, an email ending, a country code. These are TEMPLATE_FORMAT.md's own
    ///   format vocabulary, checked against its fixed lists and number forms, and public whatever the writer writes;
    ///   the documents print several inside category IDs (IN-PREFIXED inside PII-PHONE-IN-PREFIXED);
    /// - a literal text segment or CHOICE option that occurs inside a printed ID (`printedIDs`), as PASSWORD occurs
    ///   inside CRED-EMAIL-PASSWORD;
    /// - a span's CAT tag, which is a category ID.
    /// Everything else stays private: other literal text and CHOICE options, and, in the check, template IDs, shapes,
    /// item texts, span texts and runs, and outputs.
    static func literalPieces(_ template: Template) -> [[UInt32]] {
        var pieces: [[UInt32]] = []
        func keep(_ text: String) {
            let scalars = text.unicodeScalars.map(\.value)
            if !printedIDs.contains(where: { holds($0, scalars) }) {
                pieces.append(scalars)
            }
        }
        func add(_ segment: ItemSegment) {
            switch segment {
            case .text(let text):
                keep(text)
            case .value(let placeholder):
                if case .choice(let options) = placeholder.valueClass {
                    options.forEach(keep)
                }
            }
        }
        for part in template.item.parts {
            switch part {
            case .context(let segment):
                add(segment)
            case .span(let span):
                span.segments.forEach(add)
            }
        }
        return pieces
    }

    /// True when `text` holds `piece` as consecutive scalars. An empty piece is held by any text.
    private static func holds(_ text: [UInt32], _ piece: [UInt32]) -> Bool {
        guard piece.count <= text.count else {
            return false
        }
        guard !piece.isEmpty else {
            return true
        }
        return (0...(text.count - piece.count)).contains { start in
            text[start..<(start + piece.count)].elementsEqual(piece)
        }
    }

    // MARK: Public text

    /// The public documents' text, indexed for the question whether a literal piece occurs inside one of them (owner
    /// decision, 2026-12-18; see the file's header). The documents must be laid out from public data only, as
    /// `HeldOutRun.publicDocuments` lays them out from the development split: whatever they hold is then public, and a
    /// literal piece they hold, such as " of the " or "development", is wording the held-out documents print
    /// whatever the templates hold. Each document is searched on its own, so a piece is never matched across two.
    struct PublicText {
        /// No public text: every literal piece is searched for.
        static let none = PublicText(documents: [])

        /// Each document's 8-scalar windows by hash.
        private let index: Search

        init(documents: [String]) {
            index = Search(documents: documents)
        }

        /// True when `piece` occurs as consecutive scalars inside one public document. A piece of `length` or more
        /// scalars is looked up by its first window and then compared in full; a shorter one, which the check never
        /// asks about, is compared at every offset.
        func holds(_ piece: ArraySlice<UInt32>) -> Bool {
            index.occurs(piece)
        }
    }

    /// The literal pieces of `template` that are not public: those shorter than `length` scalars, which the check
    /// counts and does not search, and those that `publicText` does not hold.
    static func privatePieces(_ template: Template, publicText: PublicText) -> [[UInt32]] {
        literalPieces(template).filter { piece in
            piece.count < length || !publicText.holds(piece[...])
        }
    }

    // MARK: Control

    /// Which kinds the control could take from the split, and which of them the check found.
    struct Control {
        let available: [Kind]
        let found: [Kind]

        var passes: Bool {
            !available.isEmpty && available == found
        }
    }

    /// The control (step 7 spec, §4), on documents that are never printed: from the split itself it takes an item
    /// text, a run of 8 scalars from inside a span longer than 8 scalars, a template ID, a shape sentence and a literal
    /// piece of 8 or more scalars that `publicText` does not hold, each that the split holds, puts each on the second
    /// line of its own document, and runs the check with the same public text, which must find each there as its own
    /// kind.
    static func control(items: [CorpusItem], templates: [Template], publicText: PublicText = .none) -> Control {
        var samples: [(kind: Kind, text: [UInt32])] = []
        if let item = items.first(where: { $0.text.unicodeScalars.count >= length }) {
            samples.append((.itemText, item.text.unicodeScalars.map(\.value)))
        }
        if let run = spanRun(items) {
            samples.append((.spanRun, run))
        }
        if let template = templates.first {
            samples.append((.templateID, template.id.unicodeScalars.map(\.value)))
        }
        if let shape = templates.lazy.compactMap(\.shape).first {
            samples.append((.shape, shape.unicodeScalars.map(\.value)))
        }
        let pieces = templates.lazy.flatMap(literalPieces)
        if let piece = pieces.first(where: { $0.count >= length && !publicText.holds($0[...]) }) {
            samples.append((.literalPiece, piece))
        }
        let documents = samples.map { sample -> String in
            var view = String.UnicodeScalarView()
            view.append(contentsOf: "control\n".unicodeScalars)
            view.append(contentsOf: sample.text.compactMap { Unicode.Scalar($0) })
            return String(view)
        }
        let result = check(
            documents: documents,
            items: items,
            templates: templates,
            outputs: [],
            publicText: publicText
        )
        var found: [Kind] = []
        for (index, sample) in samples.enumerated() {
            let hit = result.findings.contains { $0.document == index && $0.line == 1 && $0.kind == sample.kind }
            if hit {
                found.append(sample.kind)
            }
        }
        return Control(available: samples.map(\.kind), found: found)
    }

    /// A run of 8 scalars that starts 1 scalar into the first span longer than 8 scalars, so that it is a run and not
    /// the span's whole text.
    private static func spanRun(_ items: [CorpusItem]) -> [UInt32]? {
        for item in items {
            let scalars = item.text.unicodeScalars.map(\.value)
            for span in item.spans where span.end - span.start > length {
                return Array(scalars[(span.start + 1)..<(span.start + 1 + length)])
            }
        }
        return nil
    }

    /// The summary printed after a passing check: counts and fixed words only.
    static func summary(_ result: Result, _ control: Control) -> String {
        let counts = Kind.allCases.map { "\(result.checked[$0.rawValue]) \($0.name)s" }
        let missing = Kind.controlled.filter { !control.available.contains($0) }.map(\.name)
        return "Privacy check: \(result.documents) documents checked against " + counts.joined(separator: ", ")
            + "; \(result.publicPieces) literal pieces found in the public documents (laid out from the development "
            + "split) counted, not checked"
            + "; \(result.shorterThanLength) texts shorter than \(length) scalars counted, not checked; findings "
            + "\(result.findings.count). Control: the check found \(control.found.count) of the "
            + "\(control.available.count) kinds taken from the split ("
            + control.found.map(\.name).joined(separator: ", ") + "); kinds the split does not hold: "
            + (missing.isEmpty ? "none" : missing.joined(separator: ", ")) + "."
    }

    /// Each document's 8-scalar windows by hash, and the findings so far.
    fileprivate struct Search {
        let documents: [[UInt32]]
        /// Each document's line start offsets, ascending.
        let lineStarts: [[Int]]
        let positions: [UInt64: [(document: Int, offset: Int)]]
        private(set) var findings = Set<Finding>()

        init(documents: [String]) {
            let scalarDocuments = documents.map { $0.unicodeScalars.map(\.value) }
            var positions: [UInt64: [(document: Int, offset: Int)]] = [:]
            for (document, scalars) in scalarDocuments.enumerated() where scalars.count >= HeldOutPrivacy.length {
                for offset in 0...(scalars.count - HeldOutPrivacy.length) {
                    let window = scalars[offset..<offset + HeldOutPrivacy.length]
                    positions[HeldOutPrivacy.hash(window), default: []].append((document, offset))
                }
            }
            self.documents = scalarDocuments
            self.positions = positions
            lineStarts = scalarDocuments.map { scalars in
                [0] + scalars.indices.filter { scalars[$0] == 0x0A }.map { $0 + 1 }
            }
        }

        mutating func find(_ needle: ArraySlice<UInt32>, _ kind: Kind) {
            if needle.count >= HeldOutPrivacy.length {
                let first = HeldOutPrivacy.hash(needle.prefix(HeldOutPrivacy.length))
                for position in positions[first] ?? [] where matches(needle, position.document, position.offset) {
                    record(position.document, position.offset, kind)
                }
                return
            }
            for (document, scalars) in documents.enumerated() where scalars.count >= needle.count {
                for offset in 0...(scalars.count - needle.count) where matches(needle, document, offset) {
                    record(document, offset, kind)
                }
            }
        }

        /// True when `needle` occurs in one document; records nothing.
        func occurs(_ needle: ArraySlice<UInt32>) -> Bool {
            if needle.count >= HeldOutPrivacy.length {
                let first = HeldOutPrivacy.hash(needle.prefix(HeldOutPrivacy.length))
                return (positions[first] ?? []).contains { matches(needle, $0.document, $0.offset) }
            }
            return documents.indices.contains { document in
                let count = documents[document].count
                guard count >= needle.count else {
                    return false
                }
                return (0...(count - needle.count)).contains { matches(needle, document, $0) }
            }
        }

        private func matches(_ needle: ArraySlice<UInt32>, _ document: Int, _ offset: Int) -> Bool {
            let scalars = documents[document]
            let end = offset + needle.count
            return end <= scalars.count && scalars[offset..<end].elementsEqual(needle)
        }

        private mutating func record(_ document: Int, _ offset: Int, _ kind: Kind) {
            let starts = lineStarts[document]
            var low = 0
            var high = starts.count - 1
            while low < high {
                let middle = (low + high + 1) / 2
                if starts[middle] <= offset {
                    low = middle
                } else {
                    high = middle - 1
                }
            }
            findings.insert(Finding(document: document, line: low, kind: kind))
        }
    }

    /// FNV-1a over the scalar values.
    private static func hash(_ scalars: ArraySlice<UInt32>) -> UInt64 {
        var value: UInt64 = 0xcbf2_9ce4_8422_2325
        for scalar in scalars {
            value = (value ^ UInt64(scalar)) &* 0x0000_0100_0000_01b3
        }
        return value
    }
}
