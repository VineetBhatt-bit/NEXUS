// Copyright (c) 2026 Vineet Bhatt
// Generates a split's corpus from its template file (TEMPLATE_FORMAT.md, "Generation", "Item checks", "Errors and
// reports" and "Corpus hash"). Nothing here is written to disk; the corpus exists only in memory.

import CryptoKit
import Foundation

/// One item of the corpus, as the redaction paths receive it.
struct CorpusItem: Equatable {
    /// `<template id>#<k>`.
    let id: String
    let category: String
    let row: TemplateRow?
    let text: String
    let spans: [GeneratedSpan]
}

/// The reports that never stop the generator (TEMPLATE_FORMAT.md, "Errors and reports").
struct CorpusReport: Equatable {
    /// One category and row against Appendix A's targets.
    struct Target: Equatable {
        let category: String
        let row: TemplateRow?
        /// Templates, counting equal skeletons once.
        let templates: Int
        /// Secret spans of the category itself; tagged spans of other templates are not counted.
        let spans: Int
        let items: Int
        let meetsTarget: Bool
    }

    /// One category's upper-case EMAIL share.
    struct EmailShare: Equatable {
        let category: String
        let templates: Int
        let upperCase: Int

        var meetsShare: Bool {
            upperCase >= (templates + 4) / 5
        }
    }

    /// Failed attempts per item check for one template or category. Kept in arrays, in file order, so the report
    /// never depends on a hash-ordered collection.
    struct FailedAttempts: Equatable {
        let key: String
        var counts = Array(repeating: 0, count: ItemCheck.allCases.count)

        func count(_ check: ItemCheck) -> Int {
            counts[check.rawValue - 1]
        }
    }

    var failedAttemptsByTemplate: [FailedAttempts] = []
    var failedAttemptsByCategory: [FailedAttempts] = []

    func failedAttempts(template: String) -> FailedAttempts? {
        failedAttemptsByTemplate.first { $0.key == template }
    }

    func failedAttempts(category: String) -> FailedAttempts? {
        failedAttemptsByCategory.first { $0.key == category }
    }

    mutating func recordFailure(_ check: ItemCheck, template: String, category: String) {
        func add(_ key: String, to list: inout [FailedAttempts]) {
            if let index = list.firstIndex(where: { $0.key == key }) {
                list[index].counts[check.rawValue - 1] += 1
            } else {
                var entry = FailedAttempts(key: key)
                entry.counts[check.rawValue - 1] = 1
                list.append(entry)
            }
        }
        add(template, to: &failedAttemptsByTemplate)
        add(category, to: &failedAttemptsByCategory)
    }

    var targets: [Target] = []
    var ordinaryItems = 0
    var duplicateSkeletons: [[String]] = []
    var emailShares: [EmailShare] = []
    var fictionalNorthAmerican = 0
    var generatedNorthAmerican = 0
    var unindentedOrdinaryCategories: [String] = []
    var skippedForOverlap: [String] = []
}

struct CorpusResult {
    let items: [CorpusItem]
    let errors: [TemplateError]
    let report: CorpusReport
    /// The corpus hash, or nil when there is any error: a corpus with an error is never hashed or scored.
    let hash: String?
}

enum CorpusGenerator {
    static let maximumAttempts = 20

    /// The development split's seed (TEMPLATE_FORMAT.md, "Generation"). Owner decision, 2026-12-16: the first 8
    /// bytes, read big-endian, of the SHA-256 of the UTF-8 text `nexus-redaction-development-seed-v1`, approved
    /// before the development corpus was generated with it. CorpusVersionTests recomputes it and pins the corpus
    /// hash it gives.
    static let developmentSeed: UInt64 = 5_240_278_010_183_294_023

    /// Generates a split. For the held-out split, `development` is the development file's templates: a held-out
    /// template with the same skeleton as one of them is skipped and reported (PROTOCOL.md, "No overlap"). The
    /// development split ignores it. `fixture` is the project-source fixture as read, errors included; the held-out
    /// split takes `.none`. Both are always given, so no caller can leave them out by accident.
    static func generate(
        _ file: TemplateFile,
        split: TemplateSplit,
        seed: UInt64,
        development: [Template],
        fixture: FixtureFile
    ) -> CorpusResult {
        // A template file or fixture with an error makes no item.
        let readErrors = file.errors + fixture.errors
        guard readErrors.isEmpty else {
            return CorpusResult(items: [], errors: readErrors, report: CorpusReport(), hash: nil)
        }
        var report = CorpusReport()
        var errors: [TemplateError] = []
        if split == .heldOut && !fixture.lines.isEmpty {
            // The project-source fixture belongs to the development split only.
            let detail = "the held-out split has no project-source fixture"
            errors.append(TemplateError(line: 0, templateID: nil, rule: .argument, detail: detail))
        }
        if split == .heldOut && development.isEmpty {
            // Without the development templates, overlapping held-out templates could not be skipped.
            let detail = "the held-out split needs the development file's templates"
            errors.append(TemplateError(line: 0, templateID: nil, rule: .argument, detail: detail))
        }
        var items: [CorpusItem] = []
        var seen = Set<[UInt8]>()
        let developmentSkeletons = Set(development.map(Skeleton.key))
        var made: [Template] = []
        for template in file.templates {
            if split == .heldOut && developmentSkeletons.contains(Skeleton.key(of: template)) {
                report.skippedForOverlap.append(template.id)
                continue
            }
            made.append(template)
            instances: for itemNumber in 1...template.instances {
                var stream = DrawStream(split: split, seed: seed, templateID: template.id, itemNumber: itemNumber)
                var lastFailure: ItemCheck?
                var accepted: GeneratedItem?
                for _ in 1...maximumAttempts {
                    let item: GeneratedItem
                    do {
                        item = try ItemBuilder.build(template, stream: &stream)
                    } catch DrawError.unknownIbanCountry(let code) {
                        let detail = "IBAN:\(code) is not in the IBAN table"
                        errors.append(templateError(template, .argument, detail))
                        break instances
                    } catch {
                        let detail = "a placeholder could not be drawn"
                        errors.append(templateError(template, .argument, detail))
                        break instances
                    }
                    var failure = ItemChecks.firstFailure(item, template: template)
                    if failure == nil && seen.contains(Array(item.text.utf8)) {
                        failure = .noRepeat
                    }
                    if let failure {
                        report.recordFailure(failure, template: template.id, category: template.category)
                        lastFailure = failure
                        continue
                    }
                    accepted = item
                    break
                }
                guard let item = accepted else {
                    let reason = lastFailure?.name ?? "unknown"
                    let detail = "item \(itemNumber) failed all \(maximumAttempts) attempts; last: \(reason)"
                    errors.append(templateError(template, .itemCheck, detail))
                    continue
                }
                seen.insert(Array(item.text.utf8))
                let corpusItem = CorpusItem(
                    id: "\(template.id)#\(itemNumber)",
                    category: template.category,
                    row: template.row,
                    text: item.text,
                    spans: item.spans
                )
                items.append(corpusItem)
            }
        }
        fillReport(&report, templates: made, items: items, allTemplates: file.templates)
        // A corpus with any error is neither kept nor hashed.
        guard errors.isEmpty else {
            return CorpusResult(items: [], errors: errors, report: report, hash: nil)
        }
        let hash = corpusHash(items: items, split: split, seed: seed, fixtureLines: fixture.lines)
        return CorpusResult(items: items, errors: errors, report: report, hash: hash)
    }

    private static func templateError(_ template: Template, _ rule: TemplateRule, _ detail: String) -> TemplateError {
        TemplateError(line: template.line, templateID: template.id, rule: rule, detail: detail)
    }

    // MARK: - Reports

    private static func fillReport(
        _ report: inout CorpusReport,
        templates: [Template],
        items: [CorpusItem],
        allTemplates: [Template]
    ) {
        // Every category and row of Appendix A, in its order, absent ones included, then OTHER if it is used.
        var groups: [(category: String, row: TemplateRow?)] = []
        for category in Categories.covered + Categories.knownGap + Categories.ordinary + Categories.policy {
            if Categories.hasTwoRows(category) {
                groups += [(category, .bare), (category, .assigned)]
            } else {
                groups.append((category, nil))
            }
        }
        if templates.contains(where: { $0.category == Categories.other }) {
            groups.append((Categories.other, nil))
        }
        for (category, row) in groups {
            let members = templates.filter { $0.category == category && $0.row == row }
            let skeletons = Set(members.map(Skeleton.key)).count
            let ids = Set(members.map(\.id))
            let groupItems = items.filter { item in ids.contains(String(item.id.prefix { $0 != "#" })) }
            let spans = groupItems.reduce(0) { total, item in
                total + item.spans.filter { $0.kind == .secret && $0.category == category }.count
            }
            let meets: Bool
            switch Categories.kind(of: category) {
            case .covered:
                meets = skeletons >= 5 && spans >= 30
            case .knownGap:
                meets = skeletons >= 3
            case .ordinary:
                meets = groupItems.count >= 30
            default:
                meets = true
            }
            let target = CorpusReport.Target(
                category: category,
                row: row,
                templates: skeletons,
                spans: spans,
                items: groupItems.count,
                meetsTarget: meets
            )
            report.targets.append(target)
        }
        report.ordinaryItems = items.filter { Categories.kind(of: $0.category) == .ordinary }.count

        var bySkeleton: [[UInt32]: [String]] = [:]
        var skeletonOrder: [[UInt32]] = []
        for template in allTemplates {
            let key = Skeleton.key(of: template)
            if bySkeleton[key] == nil {
                skeletonOrder.append(key)
            }
            bySkeleton[key, default: []].append(template.id)
        }
        report.duplicateSkeletons = skeletonOrder.compactMap { bySkeleton[$0] }.filter { $0.count > 1 }

        report.emailShares = emailShares(templates)
        for template in templates {
            let northAmerican = template.item.placeholders.filter { placeholder in
                if case .phone(let format, _) = placeholder.valueClass {
                    return [.nanp, .nanpSpaced, .nanpBare].contains(format)
                }
                return false
            }.count
            report.fictionalNorthAmerican += northAmerican * ((template.instances + 1) / 2)
            report.generatedNorthAmerican += northAmerican * (template.instances / 2)
        }
        report.unindentedOrdinaryCategories = Categories.ordinary.filter { category in
            !items.contains { item in
                let first = item.text.unicodeScalars.first
                return item.category == category && (first == " " || first == "\t")
            }
        }
    }

    /// For each span category that holds EMAIL, except GAP-EMAIL-MIXED-CASE: how many templates have an EMAIL span
    /// of it, and how many of those write the ending in upper case.
    private static func emailShares(_ templates: [Template]) -> [CorpusReport.EmailShare] {
        var order: [String] = []
        var templatesByCategory: [String: Set<String>] = [:]
        var upperByCategory: [String: Set<String>] = [:]
        for template in templates {
            for span in template.item.spans {
                let category = span.tag ?? template.category
                for case .value(let placeholder) in span.segments {
                    guard case .email(let ending) = placeholder.valueClass, category != "GAP-EMAIL-MIXED-CASE" else {
                        continue
                    }
                    if templatesByCategory[category] == nil {
                        order.append(category)
                    }
                    templatesByCategory[category, default: []].insert(template.id)
                    if TemplateRules.endingCase(ending) == .upper {
                        upperByCategory[category, default: []].insert(template.id)
                    }
                }
            }
        }
        return order.map { category in
            CorpusReport.EmailShare(
                category: category,
                templates: templatesByCategory[category]?.count ?? 0,
                upperCase: upperByCategory[category]?.count ?? 0
            )
        }
    }

    // MARK: - Corpus hash

    /// The SHA-256 of TEMPLATE_FORMAT.md's byte stream, in lower-case hexadecimal.
    static func corpusHash(items: [CorpusItem], split: TemplateSplit, seed: UInt64, fixtureLines: [String]) -> String {
        var data = Data()
        func u64(_ value: UInt64) {
            withUnsafeBytes(of: value.bigEndian) { data.append(contentsOf: $0) }
        }
        func str(_ text: String) {
            let bytes = Array(text.utf8)
            u64(UInt64(bytes.count))
            data.append(contentsOf: bytes)
        }
        str("nexus-redaction-corpus-v1")
        str(split == .development ? "development" : "held-out")
        u64(seed)
        u64(UInt64(items.count))
        for item in items {
            str(item.id)
            str(item.category)
            str(item.row?.rawValue ?? "")
            str(item.text)
            u64(UInt64(item.spans.count))
            for span in item.spans {
                u64(UInt64(span.start))
                u64(UInt64(span.end))
                str(span.kind.rawValue)
                str(span.category)
            }
        }
        u64(UInt64(fixtureLines.count))
        fixtureLines.forEach(str)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
