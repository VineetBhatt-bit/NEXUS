// Copyright (c) 2026 Vineet Bhatt
// Reads a template file and checks every rule that does not need generated values
// (TEMPLATE_FORMAT.md, "Files", "Fields", "Item text", "Kinds of template" and "Errors and reports").

import Foundation

/// Which split a template file belongs to. Only the held-out file may use the category OTHER.
enum TemplateSplit: Equatable {
    case development
    case heldOut
}

enum TemplateRow: String, Equatable {
    case bare
    case assigned
}

/// One template that passed every check.
struct Template: Equatable {
    let line: Int
    let id: String
    let category: String
    let row: TemplateRow?
    let item: ParsedItem
    let instances: Int
    let source: String?
    let shape: String?
    let note: String?
}

/// One broken rule, with where it is.
struct TemplateError: Equatable, CustomStringConvertible {
    let line: Int
    let templateID: String?
    let rule: TemplateRule
    let detail: String

    var description: String {
        let id = templateID.map { " \($0)" } ?? ""
        return "line \(line)\(id): \(rule.rawValue): \(detail)"
    }
}

/// The templates of a file, and every error found in it. A file with any error makes no corpus.
struct TemplateFile {
    let templates: [Template]
    let errors: [TemplateError]

    private static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]

    /// Reads a template file's bytes.
    static func read(_ data: Data, split: TemplateSplit) -> TemplateFile {
        var lines = [UInt8](data).split(separator: 0x0A, omittingEmptySubsequences: false).map(Array.init)
        if lines.last?.isEmpty == true {
            lines.removeLast()
        }
        var errors: [TemplateError] = []
        var templates: [Template] = []
        // IDs are compared as scalars, never as canonically equivalent Swift strings.
        var firstLineOfID: [[UInt32]: Int] = [:]
        for (offset, original) in lines.enumerated() {
            let number = offset + 1
            var bytes = original
            var lineHasFileError = false
            func fail(_ rule: TemplateRule, _ detail: String) {
                errors.append(TemplateError(line: number, templateID: nil, rule: rule, detail: detail))
                lineHasFileError = true
            }
            if bytes.starts(with: byteOrderMark) {
                fail(.byteOrderMark, "the line starts with a byte-order mark")
                bytes.removeFirst(byteOrderMark.count)
            }
            if bytes.contains(0x0D) {
                fail(.carriageReturn, "a CR byte; lines end with LF only")
                bytes.removeAll { $0 == 0x0D }
            }
            // Foundation's UTF-8 decoding drops a leading BOM, so the line is decoded by hand and then checked
            // to give back exactly its bytes.
            let text = String(decoding: bytes, as: UTF8.self)
            guard Array(text.utf8) == bytes else {
                fail(.invalidUTF8, "the line is not valid UTF-8")
                continue
            }
            if text.unicodeScalars.allSatisfy({ $0 == " " || $0 == "\t" }) {
                continue
            }
            if text.unicodeScalars.first == "#" {
                continue
            }
            let result = TemplateLine.read(text, line: number, split: split)
            errors += result.errors
            var isDuplicate = false
            if let id = result.id {
                let key = id.unicodeScalars.map(\.value)
                if let earlier = firstLineOfID[key] {
                    let detail = "the ID \(id) is also on line \(earlier)"
                    errors.append(TemplateError(line: number, templateID: id, rule: .duplicateID, detail: detail))
                    isDuplicate = true
                } else {
                    firstLineOfID[key] = number
                }
            }
            // A template is kept only if its line broke no rule at all, the file rules included.
            if let template = result.template, !isDuplicate, !lineHasFileError {
                templates.append(template)
            }
        }
        return TemplateFile(templates: templates, errors: errors)
    }
}

/// Reads and checks one template line.
enum TemplateLine {
    static let fields: Set<String> = ["id", "category", "row", "item", "instances", "source", "shape", "note"]

    /// The template if the line has no error; every error; and the line's ID, when it has a string `id`.
    struct LineReading {
        let template: Template?
        let errors: [TemplateError]
        let id: String?
    }

    static func read(_ text: String, line: Int, split: TemplateSplit) -> LineReading {
        let object: JSONObjectLine
        switch StrictJSONLine.parseObject(text) {
        case .success(let parsed):
            object = parsed
        case .failure(let failure):
            let error = TemplateError(line: line, templateID: nil, rule: rule(for: failure), detail: "\(failure)")
            return LineReading(template: nil, errors: [error], id: nil)
        }
        var reader = FieldReader(members: object.members, line: line)
        // The ID is read first, so that every later error on the line carries it.
        if case .string(let id)? = reader.value("id") {
            reader.templateID = id
        }
        for key in object.duplicateKeys {
            reader.fail(.duplicateKey, "the key \"\(key)\" appears twice")
        }
        if object.unpairedSurrogates > 0 {
            // The reader put U+FFFD where the surrogate was. Checking the line further would report that
            // stand-in as more mistakes, or match two different IDs, so the line's checks end here.
            if reader.templateID?.unicodeScalars.contains("\u{FFFD}") == true {
                reader.templateID = nil
            }
            reader.fail(.forbiddenCharacter, "an unpaired surrogate escape")
            return LineReading(template: nil, errors: reader.errors, id: nil)
        }
        for member in object.members where !fields.contains(member.key) {
            reader.fail(.unknownField, "unknown field \"\(member.key)\"")
        }
        let id = reader.string("id", required: true)
        let category = reader.string("category", required: true)
        let rowText = reader.string("row", required: false)
        let itemText = reader.string("item", required: true)
        let source = reader.string("source", required: false).flatMap { $0.isEmpty ? nil : $0 }
        let shapeText = reader.string("shape", required: false)
        let shape = shapeText.flatMap { $0.isEmpty ? nil : $0 }
        let note = reader.string("note", required: false)
        let instancesValue = reader.instances()

        if let id, let category {
            checkID(id, category: category, reader: &reader)
        }
        var kind: CategoryKind?
        var isOther = false
        var categoryKnown = false
        if let category {
            if category == Categories.other {
                isOther = true
                categoryKnown = true
                if split != .heldOut {
                    reader.fail(.otherOutsideHeldOut, "OTHER is allowed only in the held-out file")
                }
            } else if let known = Categories.kind(of: category) {
                kind = known
                categoryKnown = true
            } else {
                reader.fail(.unknownCategory, "\(category) is not a template category of Appendix A")
            }
        }
        var row: TemplateRow?
        if let category, categoryKnown {
            // Row and shape follow from the category, so they are not checked against an unknown one.
            row = checkRow(rowText, category: category, reader: &reader)
            checkSourceAndShape(
                source: source,
                shapeText: shapeText,
                kind: kind,
                isOther: isOther,
                reader: &reader
            )
        } else if let rowText, TemplateRow(rawValue: rowText) == nil {
            // Whether a row is needed depends on the category, but its value is wrong in any category.
            reader.fail(.rowValue, "`row` is `bare` or `assigned`")
        }
        if itemText?.isEmpty == true {
            reader.fail(.emptyField, "`item` is empty")
        }
        var parsed: ParsedItem?
        if let itemText, !itemText.isEmpty {
            let reading = ItemMarkup.parse(itemText)
            for issue in reading.issues {
                reader.fail(issue.rule, issue.detail)
            }
            if reading.hasInvalidPlaceholder, let partial = reading.item {
                // The stand-ins keep the item's shape, so the rules that do not depend on them still run.
                let context = TemplateRules.Context(
                    category: category ?? "",
                    kind: kind,
                    isOther: isOther,
                    hasRow: rowText != nil
                )
                for issue in TemplateRules.checkWithInvalidPlaceholders(partial, in: context) {
                    reader.fail(issue.rule, issue.detail)
                }
            } else {
                parsed = reading.item
            }
        }
        var instances = 1
        if let parsed {
            let defaultInstances = parsed.hasValuePlaceholder ? 6 : 1
            instances = instancesValue ?? defaultInstances
            if instances > 1 && !parsed.hasValuePlaceholder {
                reader.fail(.instances, "a template with no placeholder makes identical items, so instances is 1")
            }
            let issues: [ItemIssue]
            if let category, categoryKnown {
                let context = TemplateRules.Context(
                    category: category,
                    kind: kind,
                    isOther: isOther,
                    hasRow: rowText != nil
                )
                issues = TemplateRules.check(parsed, in: context)
            } else {
                issues = TemplateRules.checkOutsideSpans(parsed)
            }
            for issue in issues {
                reader.fail(issue.rule, issue.detail)
            }
        }
        guard reader.errors.isEmpty, let id, let category, let parsed else {
            return LineReading(template: nil, errors: reader.errors, id: reader.templateID)
        }
        let template = Template(
            line: line,
            id: id,
            category: category,
            row: row,
            item: parsed,
            instances: instances,
            source: source,
            shape: shape,
            note: note
        )
        return LineReading(template: template, errors: [], id: id)
    }

    private static func rule(for failure: JSONLineError) -> TemplateRule {
        switch failure {
        case .syntax:
            return .jsonSyntax
        case .notAnObject, .trailingText:
            return .notOneObject
        }
    }

    private static func checkID(_ id: String, category: String, reader: inout FieldReader) {
        let prefix = Array((category + "/").unicodeScalars)
        let scalars = Array(id.unicodeScalars)
        guard scalars.starts(with: prefix) else {
            reader.fail(.idFormat, "the ID must start with \(category)/")
            return
        }
        let rest = scalars.dropFirst(prefix.count)
        let allowed = rest.allSatisfy { scalar in
            ("A"..."Z").contains(scalar) || ("a"..."z").contains(scalar) || ("0"..."9").contains(scalar)
                || scalar == "-" || scalar == "." || scalar == "_" || scalar == "/"
        }
        guard !rest.isEmpty, allowed else {
            reader.fail(.idFormat, "after \(category)/ the ID needs letters, digits, `-`, `.`, `_` or `/`")
            return
        }
    }

    private static func checkRow(_ text: String?, category: String, reader: inout FieldReader) -> TemplateRow? {
        let twoRows = Categories.hasTwoRows(category)
        guard let text else {
            if twoRows {
                reader.fail(.rowRequired, "\(category) is scored in two rows, so `row` is required")
            }
            return nil
        }
        guard twoRows else {
            reader.fail(.rowNotAllowed, "`row` is only for the TOK-, WEBHOOK- and PEM- categories with two rows")
            return nil
        }
        guard let row = TemplateRow(rawValue: text) else {
            reader.fail(.rowValue, "`row` is `bare` or `assigned`")
            return nil
        }
        return row
    }

    /// `shapeText` is the field as written, possibly empty; nil when the field is left out.
    private static func checkSourceAndShape(
        source: String?,
        shapeText: String?,
        kind: CategoryKind?,
        isOther: Bool,
        reader: inout FieldReader
    ) {
        if (kind == .covered || kind == .knownGap) && source == nil {
            reader.fail(.sourceRequired, "covered and known-gap templates need a non-empty `source`")
        }
        guard isOther else {
            if shapeText != nil {
                reader.fail(.shapeNotAllowed, "`shape` is only for OTHER templates")
            }
            return
        }
        guard let shape = shapeText, !shape.isEmpty else {
            reader.fail(.shapeRequired, "an OTHER template needs a non-empty `shape`")
            return
        }
        // "If an OTHER-* row of Appendix A fits, the sentence starts with that ID": a shape that starts with an
        // OTHER- word must name one of Appendix A's rows. The word ends at the first character no ID can hold.
        let isIDScalar: (Unicode.Scalar) -> Bool = { ("A"..."Z").contains($0) || ("0"..."9").contains($0) || $0 == "-" }
        let firstWord = String(String.UnicodeScalarView(shape.unicodeScalars.prefix(while: isIDScalar)))
        if firstWord.unicodeScalars.starts(with: "OTHER-".unicodeScalars) {
            let wordScalars = Array(firstWord.unicodeScalars)
            let known = Categories.otherShapes.contains { Array($0.unicodeScalars) == wordScalars }
            if !known {
                reader.fail(.shapeID, "\(firstWord) is not one of Appendix A's OTHER rows")
            }
        }
    }
}

/// Reads typed fields from a template's members and collects errors.
private struct FieldReader {
    let members: [JSONMember]
    let line: Int
    var templateID: String?
    var errors: [TemplateError] = []

    init(members: [JSONMember], line: Int) {
        self.members = members
        self.line = line
    }

    mutating func fail(_ rule: TemplateRule, _ detail: String) {
        errors.append(TemplateError(line: line, templateID: templateID, rule: rule, detail: detail))
    }

    func value(_ key: String) -> JSONValue? {
        members.first { $0.key == key }?.value
    }

    /// A string field, or nil when it is missing or not a string (each reported). An empty string is returned
    /// as it is: the caller decides, because only `item` must be non-empty.
    mutating func string(_ key: String, required: Bool) -> String? {
        guard let value = value(key) else {
            if required {
                fail(.missingField, "`\(key)` is required")
            }
            return nil
        }
        switch value {
        case .string(let text):
            return text
        case .null:
            fail(.nullValue, "`\(key)` is null; leave an optional field out instead")
            return nil
        default:
            fail(.fieldType, "`\(key)` must be a string")
            return nil
        }
    }

    /// `instances`: a JSON integer from 1 to 50 with no fraction or exponent, or nil when left out.
    mutating func instances() -> Int? {
        guard let value = value("instances") else {
            return nil
        }
        switch value {
        case .number(let literal):
            guard let count = Placeholders.wholeNumber(literal, allowZero: false), (1...50).contains(count) else {
                fail(.instances, "`instances` must be a whole number from 1 to 50, not \(literal)")
                return nil
            }
            return count
        case .null:
            fail(.nullValue, "`instances` is null; leave it out instead")
            return nil
        default:
            fail(.fieldType, "`instances` must be a number")
            return nil
        }
    }
}
