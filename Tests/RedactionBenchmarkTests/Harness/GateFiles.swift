// Copyright (c) 2026 Vineet Bhatt
// The regression gate's records, its baseline file and its approvals file (harness step 4; PROTOCOL.md, "The harness
// and the regression gate"; owner decision 2 of 2026-12-16). A record holds an item ID, a span index, a category and
// an outcome or status, as the scoring gives them: never a value. What the checks guarantee: every category, a span's
// and an item ID's prefix alike, is a registered one (an Appendix A category, OTHER or SRC-FIXTURE); an item ID is
// that category, a template name in the template-ID alphabet and an instance number, or SRC-FIXTURE#n; every other
// field is a number or a fixed word. The template name is limited to its alphabet only, so these checks cannot tell a
// value written there from a name: the reviewed template IDs keep values out of it. A parse error names the line
// number only.

/// One record of a gated path.
struct GateRecord: Equatable {
    enum Kind: String, CaseIterable {
        /// A secret span's outcome: `S <itemID> <spanIndex> <category> <outcome>`.
        case secretSpan = "S"
        /// An ordinary item's status, the fixture's included: `O <itemID> <kept|altered>`.
        case ordinaryItem = "O"
        /// A policy-dependent item's status: `P <itemID> <kept|altered>`.
        case policyItem = "P"
        /// A policy span's outcome: `Q <itemID> <spanIndex> <category> <outcome>`.
        case policySpan = "Q"

        var isSpan: Bool {
            self == .secretSpan || self == .policySpan
        }
    }

    /// A span's outcome or an item's status, as the files write it.
    enum State: String, CaseIterable {
        case masked
        case partly
        case exposed
        case kept
        case altered

        init(_ outcome: SpanOutcome) {
            switch outcome {
            case .masked:
                self = .masked
            case .partlyExposed:
                self = .partly
            case .exposed:
                self = .exposed
            }
        }

        init(altered: Bool) {
            self = altered ? .altered : .kept
        }

        var isSpanOutcome: Bool {
            self == .masked || self == .partly || self == .exposed
        }

        /// Worse is higher: masked < partly < exposed, and kept < altered.
        var rank: Int {
            switch self {
            case .masked, .kept:
                return 0
            case .partly, .altered:
                return 1
            case .exposed:
                return 2
            }
        }

        /// The best state of its kind: masked for a span, kept for an item.
        var isBest: Bool {
            rank == 0
        }
    }

    /// A record's identity within one path: its kind, item ID and span index.
    struct Key: Hashable {
        let kind: Kind
        let itemID: ScalarString
        let spanIndex: Int?
    }

    let kind: Kind
    let itemID: String
    /// The span's position among its item's spans, from 0; nil for an item record.
    let spanIndex: Int?
    /// The span's own category, its tag's or its template's; nil for an item record.
    let category: String?
    let state: State

    init(kind: Kind, itemID: String, spanIndex: Int?, category: String?, state: State) {
        precondition(GateText.isItemID(itemID), "an item ID of a registered category, in the ID alphabet")
        if kind.isSpan {
            precondition((spanIndex ?? -1) >= 0, "a span record has a span index")
            let registered = category.map(GateText.isRegisteredCategory) ?? false
            precondition(registered, "a span record has a registered category")
            precondition(state.isSpanOutcome, "a span record has an outcome")
        } else {
            precondition(spanIndex == nil && category == nil, "an item record has no span index or category")
            precondition(!state.isSpanOutcome, "an item record has a status")
        }
        self.kind = kind
        self.itemID = itemID
        self.spanIndex = spanIndex
        self.category = category
        self.state = state
    }

    var key: Key {
        Key(kind: kind, itemID: ScalarString(itemID), spanIndex: spanIndex)
    }

    /// The category of the item's template: the item ID up to its first `/`, or up to its `#` for a fixture item.
    /// Template IDs start with their category and a `/` (TEMPLATE_FORMAT.md, "Fields").
    var templateCategory: String {
        GateText.templateCategory(of: itemID)
    }

    /// The span's category, or the item's template category for an item record.
    var displayCategory: String {
        category ?? templateCategory
    }

    /// The span index, or `item` for an item record.
    var position: String {
        spanIndex.map { "\($0)" } ?? "item"
    }

    /// The record's line in the baseline file.
    var line: String {
        if let spanIndex, let category {
            return "\(kind.rawValue) \(itemID) \(spanIndex) \(category) \(state.rawValue)"
        }
        return "\(kind.rawValue) \(itemID) \(state.rawValue)"
    }

    /// The records of one path's scored items, in item order, each item's record before its spans' records.
    static func records(_ items: [ScoredItem]) -> [GateRecord] {
        var records: [GateRecord] = []
        for item in items {
            switch CellKind(category: item.templateCategory) {
            case .covered, .knownGap, .other:
                for (index, span) in item.spans.enumerated() {
                    let record = GateRecord(
                        kind: .secretSpan,
                        itemID: item.itemID,
                        spanIndex: index,
                        category: span.category,
                        state: State(span.outcome)
                    )
                    records.append(record)
                }
            case .ordinary:
                let record = GateRecord(
                    kind: .ordinaryItem,
                    itemID: item.itemID,
                    spanIndex: nil,
                    category: nil,
                    state: State(altered: item.altered)
                )
                records.append(record)
            case .policy:
                let itemRecord = GateRecord(
                    kind: .policyItem,
                    itemID: item.itemID,
                    spanIndex: nil,
                    category: nil,
                    state: State(altered: item.altered)
                )
                records.append(itemRecord)
                for (index, span) in item.spans.enumerated() {
                    let record = GateRecord(
                        kind: .policySpan,
                        itemID: item.itemID,
                        spanIndex: index,
                        category: span.category,
                        state: State(span.outcome)
                    )
                    records.append(record)
                }
            }
        }
        return records
    }
}

/// A gate file that cannot be read. It names a line number only, never the line's text.
enum GateFileError: Error, Equatable, CustomStringConvertible {
    case malformedLine(Int)
    /// The baseline file ends before its `protocol` and `corpus` lines.
    case missingHeader

    var description: String {
        switch self {
        case .malformedLine(let line):
            return "line \(line) is malformed"
        case .missingHeader:
            return "the protocol or corpus line is missing"
        }
    }
}

/// The baseline: the protocol version, the corpus version and hash, and the records of each gated path.
struct GateBaseline: Equatable {
    /// The protocol version this harness implements. Version 2 (2026-12-18) changed only Appendix A's public sources,
    /// so its scoring and its gate records are version 1's (PROTOCOL.md, "Version 2").
    static let currentProtocol = 2

    struct PathRecords: Equatable {
        let path: HarnessPath
        let records: [GateRecord]
    }

    let protocolVersion: Int
    let corpusVersion: Int
    let corpusHash: String
    /// Gated paths only, each at most once, in `HarnessPath.gated` order.
    let paths: [PathRecords]

    init(protocolVersion: Int = currentProtocol, corpusVersion: Int, corpusHash: String, paths: [PathRecords]) {
        precondition(protocolVersion >= 1 && corpusVersion >= 1, "versions start at 1")
        precondition(GateText.isHash(corpusHash), "a corpus hash is 64 lower-case hexadecimal digits")
        let order = paths.map { HarnessPath.gated.firstIndex(of: $0.path) ?? -1 }
        precondition(!order.contains(-1), "only gated paths have records")
        precondition(zip(order, order.dropFirst()).allSatisfy { $0 < $1 }, "gated paths once each, in order")
        self.protocolVersion = protocolVersion
        self.corpusVersion = corpusVersion
        self.corpusHash = corpusHash
        self.paths = paths
    }

    /// The baseline of a run: the records of each gated path's scored items. Paths are put in gated order.
    static func make(
        corpusVersion: Int,
        corpusHash: String,
        scored: [(path: HarnessPath, items: [ScoredItem])]
    ) -> GateBaseline {
        let ordered = scored.sorted { left, right in
            let leftIndex = HarnessPath.gated.firstIndex(of: left.path) ?? Int.max
            let rightIndex = HarnessPath.gated.firstIndex(of: right.path) ?? Int.max
            return leftIndex < rightIndex
        }
        let paths = ordered.map { PathRecords(path: $0.path, records: GateRecord.records($0.items)) }
        return GateBaseline(corpusVersion: corpusVersion, corpusHash: corpusHash, paths: paths)
    }

    func records(for path: HarnessPath) -> [GateRecord]? {
        paths.first { $0.path == path }?.records
    }

    // MARK: - The file

    /// The baseline file: UTF-8, LF line ends, records in the stored order.
    static func render(_ baseline: GateBaseline) -> String {
        var lines = [
            "# The redaction benchmark's regression gate baseline",
            "# (PROTOCOL.md, \"The harness and the regression gate\").",
            "# Records by item ID and span index, never a value.",
            "# S secret span, O ordinary item, P policy item, Q policy span.",
            "protocol \(baseline.protocolVersion)",
            "corpus \(baseline.corpusVersion) \(baseline.corpusHash)"
        ]
        for pathRecords in baseline.paths {
            lines.append("path \(pathRecords.path.name)")
            lines += pathRecords.records.map(\.line)
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Reads a baseline file. Any line that is not a comment, the header, a gated path or a well-formed record
    /// unique within its path is an error naming that line's number, and so is any line holding U+000D, a comment
    /// included: the file's lines end with LF only.
    static func parse(_ text: String) throws -> GateBaseline {
        var protocolVersion: Int?
        var corpus: (version: Int, hash: String)?
        var paths: [PathRecords] = []
        var currentPath: HarnessPath?
        var currentRecords: [GateRecord] = []
        var currentKeys = Set<GateRecord.Key>()
        for (offset, line) in GateText.lines(text).enumerated() {
            let number = offset + 1
            guard !line.unicodeScalars.contains("\r") else {
                throw GateFileError.malformedLine(number)
            }
            if line.unicodeScalars.first == "#" {
                continue
            }
            let fields = GateText.fields(line)
            if protocolVersion == nil {
                guard fields.count == 2, GateText.equal(fields[0], "protocol"),
                      let version = GateText.number(fields[1]), version >= 1 else {
                    throw GateFileError.malformedLine(number)
                }
                protocolVersion = version
                continue
            }
            if corpus == nil {
                guard fields.count == 3, GateText.equal(fields[0], "corpus"), let version = GateText.number(fields[1]),
                      version >= 1, GateText.isHash(fields[2]) else {
                    throw GateFileError.malformedLine(number)
                }
                corpus = (version, fields[2])
                continue
            }
            if GateText.equal(fields[0], "path") {
                guard fields.count == 2, let path = HarnessPath(name: fields[1]), path.isGated else {
                    throw GateFileError.malformedLine(number)
                }
                let index = HarnessPath.gated.firstIndex(of: path) ?? 0
                if let currentPath {
                    guard index > HarnessPath.gated.firstIndex(of: currentPath) ?? Int.max else {
                        throw GateFileError.malformedLine(number)
                    }
                    paths.append(PathRecords(path: currentPath, records: currentRecords))
                }
                currentPath = path
                currentRecords = []
                currentKeys = []
                continue
            }
            guard currentPath != nil, let record = GateText.record(fields),
                  currentKeys.insert(record.key).inserted else {
                throw GateFileError.malformedLine(number)
            }
            currentRecords.append(record)
        }
        guard let protocolVersion, let corpus else {
            throw GateFileError.missingHeader
        }
        if let currentPath {
            paths.append(PathRecords(path: currentPath, records: currentRecords))
        }
        return GateBaseline(
            protocolVersion: protocolVersion,
            corpusVersion: corpus.version,
            corpusHash: corpus.hash,
            paths: paths
        )
    }
}

/// One approved regression or removal, bound to one transition:
/// `<date> <path> <itemID> <spanIndex|item> <from>-><to> <reason...>`. It covers a record only when the path, the
/// item ID, the span index (or `item`), the baseline's state and the current state all match, so once a new baseline
/// records the approved state the approval matches nothing, and a further regression of the same record needs an
/// approval of its own.
struct GateApproval: Equatable {
    let date: String
    let path: HarnessPath
    let itemID: String
    /// The span index, or nil for `item`.
    let spanIndex: Int?
    /// The baseline's state.
    let from: GateRecord.State
    /// The current state, or nil for `removed`.
    let to: GateRecord.State?
    /// Free text, kept for the record and never printed by the gate.
    let reason: String

    /// Whether this approval covers the change from `before` to `after` (nil: removed) of the record of `itemID`
    /// and `spanIndex` on `path`.
    func covers(
        path: HarnessPath,
        itemID: String,
        spanIndex: Int?,
        before: GateRecord.State?,
        after: GateRecord.State?
    ) -> Bool {
        self.path == path
            && GateText.equal(self.itemID, itemID)
            && self.spanIndex == spanIndex
            && from == before
            && to == after
    }

    /// `<path> <itemID> <spanIndex|item> <from>-><to>`: the approval without its date and reason, which the gate
    /// never prints.
    var reference: String {
        let position = spanIndex.map { "\($0)" } ?? "item"
        let after = to?.rawValue ?? GateText.removed
        return "\(path.name) \(itemID) \(position) \(from.rawValue)->\(after)"
    }
}

enum GateApprovals {
    /// Reads an approvals file. Lines starting with `#` and blank lines are skipped. Any other line needs a date
    /// (YYYY-MM-DD), a gated path, an item ID, a span index or `item`, a transition and a reason; otherwise it is an
    /// error naming its line number. The transition is `<from>-><to>`: for a span index, from masked, partly or
    /// exposed to another of those or `removed`; for `item`, from kept or altered to the other or `removed`. A line
    /// holding U+000D, a comment included, is an error too.
    static func parse(_ text: String) throws -> [GateApproval] {
        var approvals: [GateApproval] = []
        for (offset, line) in GateText.lines(text).enumerated() {
            let number = offset + 1
            guard !line.unicodeScalars.contains("\r") else {
                throw GateFileError.malformedLine(number)
            }
            if line.unicodeScalars.first == "#" || line.unicodeScalars.allSatisfy({ $0 == " " || $0 == "\t" }) {
                continue
            }
            let parts = line.unicodeScalars.split(separator: " ", maxSplits: 5, omittingEmptySubsequences: false)
            guard parts.count == 6 else {
                throw GateFileError.malformedLine(number)
            }
            let date = String(parts[0])
            let reason = String(parts[5])
            let hasReason = reason.unicodeScalars.contains { $0 != " " && $0 != "\t" }
            guard GateText.isDate(date), let path = HarnessPath(name: String(parts[1])), path.isGated,
                  GateText.isItemID(String(parts[2])), hasReason else {
                throw GateFileError.malformedLine(number)
            }
            var spanIndex: Int?
            let position = String(parts[3])
            if !GateText.equal(position, "item") {
                guard let index = GateText.number(position) else {
                    throw GateFileError.malformedLine(number)
                }
                spanIndex = index
            }
            guard let transition = GateText.transition(String(parts[4]), isSpan: spanIndex != nil) else {
                throw GateFileError.malformedLine(number)
            }
            let approval = GateApproval(
                date: date,
                path: path,
                itemID: String(parts[2]),
                spanIndex: spanIndex,
                from: transition.from,
                to: transition.to,
                reason: reason
            )
            approvals.append(approval)
        }
        return approvals
    }
}

/// The alphabets and pieces of the gate's files, all checked over Unicode scalars.
enum GateText {
    /// The word for a record that a new corpus version left out, in an approval's transition and a gate message.
    static let removed = "removed"

    /// The file's lines, split at U+000A only; a final line break ends the last line rather than starting another.
    static func lines(_ text: String) -> [String] {
        var pieces = text.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if pieces.last?.isEmpty == true {
            pieces.removeLast()
        }
        return pieces
    }

    /// A line split at single spaces; two spaces in a row make an empty field, which no rule accepts.
    static func fields(_ line: String) -> [String] {
        line.unicodeScalars.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
    }

    /// A record from its fields, or nil when they do not form one.
    static func record(_ fields: [String]) -> GateRecord? {
        guard let kind = GateRecord.Kind.allCases.first(where: { equal($0.rawValue, fields[0]) }),
              fields.count >= 3, isItemID(fields[1]) else {
            return nil
        }
        if kind.isSpan {
            guard fields.count == 5, let index = number(fields[2]), isRegisteredCategory(fields[3]),
                  let state = stateNamed(fields[4]), state.isSpanOutcome else {
                return nil
            }
            return GateRecord(kind: kind, itemID: fields[1], spanIndex: index, category: fields[3], state: state)
        }
        guard fields.count == 3, let state = stateNamed(fields[2]), !state.isSpanOutcome else {
            return nil
        }
        return GateRecord(kind: kind, itemID: fields[1], spanIndex: nil, category: nil, state: state)
    }

    /// Equality of Unicode scalars, never Swift's canonical equivalence.
    static func equal(_ left: String, _ right: String) -> Bool {
        left.unicodeScalars.elementsEqual(right.unicodeScalars)
    }

    /// The state a file writes as `text`.
    static func stateNamed(_ text: String) -> GateRecord.State? {
        GateRecord.State.allCases.first { equal($0.rawValue, text) }
    }

    /// An approval's `<from>-><to>`, or nil when it is not one. For a span both sides are span outcomes, for an item
    /// both are statuses; `to` may also be `removed` (nil), and it differs from `from`.
    static func transition(_ text: String, isSpan: Bool) -> (from: GateRecord.State, to: GateRecord.State?)? {
        let scalars = Array(text.unicodeScalars)
        let arrowStart = scalars.indices.dropLast().first { scalars[$0] == "-" && scalars[$0 + 1] == ">" }
        guard let arrow = arrowStart else {
            return nil
        }
        let fromText = String(String.UnicodeScalarView(scalars[..<arrow]))
        let toText = String(String.UnicodeScalarView(scalars[(arrow + 2)...]))
        guard let from = stateNamed(fromText), from.isSpanOutcome == isSpan else {
            return nil
        }
        if equal(toText, removed) {
            return (from, nil)
        }
        guard let to = stateNamed(toText), to.isSpanOutcome == isSpan, to != from else {
            return nil
        }
        return (from, to)
    }

    /// A decimal number of 1 to 9 ASCII digits with no leading zero, except 0 itself.
    static func number(_ text: String) -> Int? {
        let scalars = Array(text.unicodeScalars)
        guard (1...9).contains(scalars.count), scalars.allSatisfy(isDigit) else {
            return nil
        }
        if scalars.count > 1 && scalars[0] == "0" {
            return nil
        }
        return Int(text)
    }

    /// A category ID: upper-case ASCII letters, digits and `-`.
    static func isCategory(_ text: String) -> Bool {
        let scalars = text.unicodeScalars
        return !scalars.isEmpty && scalars.allSatisfy { ("A"..."Z").contains($0) || isDigit($0) || $0 == "-" }
    }

    /// A registered category: one Appendix A lists (`Categories.kind(of:)`), OTHER or SRC-FIXTURE. The check is a
    /// lookup in a closed list, so no other text passes it.
    static func isRegisteredCategory(_ text: String) -> Bool {
        guard isCategory(text) else {
            return false
        }
        if Categories.kind(of: text) != nil {
            return true
        }
        return equal(text, Categories.other) || equal(text, Categories.projectSource)
    }

    /// An item ID: `<category>/<rest>#<k>` with a registered category other than SRC-FIXTURE and the template ID
    /// alphabet, or `SRC-FIXTURE#<n>`, k and n from 1.
    static func isItemID(_ text: String) -> Bool {
        let scalars = Array(text.unicodeScalars)
        guard let hash = scalars.lastIndex(of: "#") else {
            return false
        }
        let instance = String(String.UnicodeScalarView(scalars[(hash + 1)...]))
        guard let number = number(instance), number >= 1 else {
            return false
        }
        let template = Array(scalars[..<hash])
        let category = Array(template.prefix { $0 != "/" })
        let categoryText = String(String.UnicodeScalarView(category))
        guard isRegisteredCategory(categoryText) else {
            return false
        }
        let isFixture = equal(categoryText, Categories.projectSource)
        if category.count == template.count {
            return isFixture
        }
        // SRC-FIXTURE has no templates, so its items have no template name.
        guard !isFixture else {
            return false
        }
        let rest = template[(category.count + 1)...]
        return !rest.isEmpty && rest.allSatisfy { scalar in
            ("A"..."Z").contains(scalar) || ("a"..."z").contains(scalar) || isDigit(scalar)
                || scalar == "-" || scalar == "." || scalar == "_" || scalar == "/"
        }
    }

    /// The template category in an item ID: everything before its first `/` or `#`.
    static func templateCategory(of itemID: String) -> String {
        let scalars = itemID.unicodeScalars.prefix { $0 != "/" && $0 != "#" }
        return String(String.UnicodeScalarView(scalars))
    }

    /// A SHA-256 in lower-case hexadecimal.
    static func isHash(_ text: String) -> Bool {
        let scalars = text.unicodeScalars
        return scalars.count == 64 && scalars.allSatisfy { isDigit($0) || ("a"..."f").contains($0) }
    }

    /// YYYY-MM-DD with a month from 01 to 12 and a day from 01 to 31.
    static func isDate(_ text: String) -> Bool {
        let scalars = Array(text.unicodeScalars)
        guard scalars.count == 10, scalars[4] == "-", scalars[7] == "-" else {
            return false
        }
        let digits = [0, 1, 2, 3, 5, 6, 8, 9]
        guard digits.allSatisfy({ isDigit(scalars[$0]) }) else {
            return false
        }
        let month = Int(String(String.UnicodeScalarView(scalars[5...6]))) ?? 0
        let day = Int(String(String.UnicodeScalarView(scalars[8...9]))) ?? 0
        return (1...12).contains(month) && (1...31).contains(day)
    }

    private static func isDigit(_ scalar: Unicode.Scalar) -> Bool {
        ("0"..."9").contains(scalar)
    }
}
