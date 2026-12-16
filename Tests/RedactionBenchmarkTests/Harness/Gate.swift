// Copyright (c) 2026 Vineet Bhatt
// The regression gate's comparison and its write mode (harness step 4; PROTOCOL.md, "The harness and the regression
// gate"; owner decision 2 of 2026-12-16). Its messages name paths, item IDs, span indices, categories, states and
// approvals' transitions, never a value or an approval's reason. The run that writes a new baseline, behind an
// explicit environment variable, is step 5's.

/// What the gate found for one record of one path.
struct GateEntry: Equatable {
    enum Verdict: Equatable {
        /// A gated record got worse; it fails the gate.
        case regression
        /// A gated record got worse and an approval covers that transition; it does not fail.
        case approvedRegression
        /// A gated record got better; it never fails.
        case improvement
        /// A record the gate does not gate on this path changed: POL-CARD-ROW-LIKE on every path, a policy item on
        /// the prompt paths, a policy span on the text path. Listed, never failing.
        case notGated
        /// A new corpus version left out a gated record that was masked or kept; it fails.
        case removedFailing
        /// The same, and an approval covers its removal (`<from>->removed`).
        case removedApproved
        /// A new corpus version left out a record that was not gated, or neither masked nor kept. Listed only.
        case removedListed
        /// A new corpus version added a record. Listed only.
        case added

        var fails: Bool {
            self == .regression || self == .removedFailing
        }
    }

    let path: HarnessPath
    let kind: GateRecord.Kind
    let itemID: String
    let spanIndex: Int?
    /// The span's category, or the item's template category.
    let category: String
    let baseline: GateRecord.State?
    let current: GateRecord.State?
    let verdict: Verdict

    /// `<path> <itemID> <spanIndex|item>`.
    var reference: String {
        "\(path.name) \(itemID) " + (spanIndex.map { "\($0)" } ?? "item")
    }

    /// `<path> <itemID> <spanIndex|item> <category> <baseline> -> <current>`, a missing side written `none` or
    /// `removed`.
    var line: String {
        let before = baseline?.rawValue ?? "none"
        let after = current?.rawValue ?? GateText.removed
        return "\(reference) \(category) \(before) -> \(after)"
    }

    /// The same entry with another verdict.
    func with(_ verdict: Verdict) -> GateEntry {
        GateEntry(
            path: path,
            kind: kind,
            itemID: itemID,
            spanIndex: spanIndex,
            category: category,
            baseline: baseline,
            current: current,
            verdict: verdict
        )
    }
}

/// The gate's findings: an entry for every record that changed, was removed or was added, the approvals that covered
/// nothing, and the errors that make the comparison itself invalid.
struct GateResult {
    let entries: [GateEntry]
    /// Approvals that matched no failing change: listed, never an error. They stay in the approvals file as the
    /// owner's record.
    let unusedApprovals: [GateApproval]
    /// Paths missing, versions that disagree, or records that differ although the corpus is the same.
    let errors: [String]

    var passes: Bool {
        errors.isEmpty && !entries.contains { $0.verdict.fails }
    }

    var failing: [GateEntry] {
        entries.filter { $0.verdict.fails }
    }

    func entries(_ verdict: GateEntry.Verdict) -> [GateEntry] {
        entries.filter { $0.verdict == verdict }
    }

    /// Nil when the gate passes. Otherwise each failing record per path, then the errors, then the counts, and the
    /// other findings as counts plus IDs.
    var failureMessage: String? {
        guard !passes else {
            return nil
        }
        let failing = self.failing
        var lines = ["The redaction gate failed."]
        for path in HarnessPath.gated {
            let onPath = failing.filter { $0.path == path }
            lines.append("path \(path.name): failing \(onPath.count)")
            lines += onPath.map(\.line)
        }
        if !errors.isEmpty {
            lines.append("Errors:")
            lines += errors
        }
        return (lines + [summary]).joined(separator: "\n")
    }

    /// The counts, then the approved, improved, ungated, added and removed records as counts plus IDs, then the
    /// unused approvals by path, ID, position and transition, never their reasons.
    var summary: String {
        let listed: [(String, [GateEntry])] = [
            ("Approved regressions", entries(.approvedRegression)),
            ("Approved removals", entries(.removedApproved)),
            ("Improvements", entries(.improvement)),
            ("Changes not gated", entries(.notGated)),
            ("New records", entries(.added)),
            ("Removed records listed", entries(.removedListed))
        ]
        var counts = ["failing \(failing.count)"]
        counts += listed.map { "\($0.0.lowercased()) \($0.1.count)" }
        counts.append("unused approvals \(unusedApprovals.count)")
        counts.append("errors \(errors.count)")
        var lines = ["Counts: " + counts.joined(separator: ", ") + "."]
        for (title, group) in listed where !group.isEmpty {
            lines.append("\(title) (\(group.count)): " + group.map(\.reference).joined(separator: ", "))
        }
        if !unusedApprovals.isEmpty {
            let references = unusedApprovals.map(\.reference).joined(separator: ", ")
            lines.append("Unused approvals (\(unusedApprovals.count)): " + references)
        }
        return lines.joined(separator: "\n")
    }
}

/// The gate's write mode refused: the comparison failed. The message is `GateResult.failureMessage`.
struct GateFailure: Error, CustomStringConvertible {
    let message: String

    var description: String {
        message
    }
}

enum Gate {
    /// Compares the current run's records with the baseline's, path by path. A regression or a failing removal is
    /// approved only by an approval that names its path, item ID, span index (or `item`), baseline state and current
    /// state (`removed` for a removal). Approvals that cover nothing are returned as unused.
    static func compare(baseline: GateBaseline, current: GateBaseline, approvals: [GateApproval]) -> GateResult {
        var errors: [String] = []
        if baseline.protocolVersion != current.protocolVersion {
            errors.append("the baseline is for protocol \(baseline.protocolVersion), the run for protocol "
                + "\(current.protocolVersion)")
        }
        let sameCorpus = GateText.equal(baseline.corpusHash, current.corpusHash)
        if sameCorpus && baseline.corpusVersion != current.corpusVersion {
            errors.append("the corpus hash is the same, but the corpus version is \(baseline.corpusVersion) in the "
                + "baseline and \(current.corpusVersion) in the run")
        }
        if !sameCorpus && baseline.corpusVersion == current.corpusVersion {
            errors.append("the corpus hash differs, but both name corpus version \(current.corpusVersion)")
        }
        var entries: [GateEntry] = []
        for path in HarnessPath.gated {
            guard let old = baseline.records(for: path) else {
                errors.append("path \(path.name) is missing from the baseline")
                continue
            }
            guard let new = current.records(for: path) else {
                errors.append("path \(path.name) is missing from the run")
                continue
            }
            let comparison = comparePath(path, old: old, new: new, sameCorpus: sameCorpus)
            entries += comparison.entries
            errors += comparison.errors
        }
        var used = Array(repeating: false, count: approvals.count)
        entries = entries.map { entry in
            let approved: GateEntry.Verdict
            switch entry.verdict {
            case .regression:
                approved = .approvedRegression
            case .removedFailing:
                approved = .removedApproved
            default:
                return entry
            }
            let covering = approvals.indices.filter { index in
                approvals[index].covers(
                    path: entry.path,
                    itemID: entry.itemID,
                    spanIndex: entry.spanIndex,
                    before: entry.baseline,
                    after: entry.current
                )
            }
            guard !covering.isEmpty else {
                return entry
            }
            for index in covering {
                used[index] = true
            }
            return entry.with(approved)
        }
        let unused = approvals.indices.filter { !used[$0] }.map { approvals[$0] }
        return GateResult(entries: entries, unusedApprovals: unused, errors: errors)
    }

    /// The new baseline file, rendered from the current records, when the comparison passes after approvals.
    /// Otherwise it throws `GateFailure` with the failure message.
    static func updatedBaseline(
        baseline: GateBaseline,
        current: GateBaseline,
        approvals: [GateApproval]
    ) throws -> String {
        let result = compare(baseline: baseline, current: current, approvals: approvals)
        if let message = result.failureMessage {
            throw GateFailure(message: message)
        }
        return GateBaseline.render(current)
    }

    /// Whether a record of this kind and template category is gated on `path` (decision 2): every secret span and
    /// ordinary item; a POL-EXAMPLE-* item on the text path; a POL-EXAMPLE-* span on the prompt path's two
    /// functions. POL-CARD-ROW-LIKE is never gated.
    static func isGated(_ record: GateRecord, on path: HarnessPath) -> Bool {
        let isExample = ScalarString(record.templateCategory).hasPrefix("POL-EXAMPLE-")
        switch record.kind {
        case .secretSpan, .ordinaryItem:
            return true
        case .policyItem:
            return isExample && path == .text
        case .policySpan:
            return isExample && path.isPromptFunction
        }
    }

    /// One path's entries, failing changes and removals not yet checked against the approvals.
    private static func comparePath(
        _ path: HarnessPath,
        old: [GateRecord],
        new: [GateRecord],
        sameCorpus: Bool
    ) -> (entries: [GateEntry], errors: [String]) {
        var oldByKey: [GateRecord.Key: GateRecord] = [:]
        for record in old where oldByKey[record.key] == nil {
            oldByKey[record.key] = record
        }
        var newKeys = Set<GateRecord.Key>()
        for record in new {
            newKeys.insert(record.key)
        }
        var entries: [GateEntry] = []
        var onlyInOne: [String] = []
        var categoryChanged: [String] = []
        for record in new {
            guard let before = oldByKey[record.key] else {
                if sameCorpus {
                    onlyInOne.append(reference(path, record))
                } else {
                    entries.append(entry(path, record, before: nil, after: record.state, .added))
                }
                continue
            }
            if sameCorpus && !GateText.equal(before.displayCategory, record.displayCategory) {
                categoryChanged.append(reference(path, record))
            }
            guard before.state != record.state else {
                continue
            }
            let verdict: GateEntry.Verdict
            if !isGated(record, on: path) {
                verdict = .notGated
            } else if record.state.rank > before.state.rank {
                verdict = .regression
            } else {
                verdict = .improvement
            }
            entries.append(entry(path, record, before: before.state, after: record.state, verdict))
        }
        for record in old where !newKeys.contains(record.key) {
            if sameCorpus {
                onlyInOne.append(reference(path, record))
                continue
            }
            let verdict: GateEntry.Verdict
            if isGated(record, on: path) && record.state.isBest {
                verdict = .removedFailing
            } else {
                verdict = .removedListed
            }
            entries.append(entry(path, record, before: record.state, after: nil, verdict))
        }
        var errors: [String] = []
        if !onlyInOne.isEmpty {
            errors.append("path \(path.name): the corpus hash is the same, but \(onlyInOne.count) records are in "
                + "only one of the baseline and the run: " + onlyInOne.joined(separator: ", "))
        }
        if !categoryChanged.isEmpty {
            errors.append("path \(path.name): the corpus hash is the same, but \(categoryChanged.count) records "
                + "changed category: " + categoryChanged.joined(separator: ", "))
        }
        return (entries, errors)
    }

    private static func entry(
        _ path: HarnessPath,
        _ record: GateRecord,
        before: GateRecord.State?,
        after: GateRecord.State?,
        _ verdict: GateEntry.Verdict
    ) -> GateEntry {
        GateEntry(
            path: path,
            kind: record.kind,
            itemID: record.itemID,
            spanIndex: record.spanIndex,
            category: record.displayCategory,
            baseline: before,
            current: after,
            verdict: verdict
        )
    }

    private static func reference(_ path: HarnessPath, _ record: GateRecord) -> String {
        "\(path.name) \(record.itemID) \(record.position)"
    }
}
