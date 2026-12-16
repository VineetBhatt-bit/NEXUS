// Copyright (c) 2026 Vineet Bhatt
// The failure list of one path and the shapes it names (harness step 5; PROTOCOL.md, "Reporting": development misses
// and alterations are listed by category and shape, and a value is never listed). A shape is template text: a span's
// markup with each placeholder written as its class and arguments. It is made from the template alone, never from a
// generated item, so it cannot hold a drawn value. A line holds a category, a row, a template ID or a fixture item ID,
// a shape and counts: never an item's text, a span's text or a redactor's output.

enum Shape {
    /// The span's markup on one line: its `CAT` tag, if any, then each literal piece as written and each placeholder
    /// as `{CLASS}` or `{CLASS:argument:...}`, literal braces doubled as the markup writes them. The result is escaped
    /// as the content of a JSON string (`\n`, `\t`, `\"`, `\\`), so it stays on one line and reads as the template
    /// file writes it.
    static func of(_ span: ItemSpan) -> String {
        var markup = ""
        if let tag = span.tag {
            markup += "{CAT:\(tag)}"
        }
        for segment in span.segments {
            markup += self.markup(segment)
        }
        return escaped(markup)
    }

    /// One segment's markup, unescaped. A CHOICE keeps its argument as written, its escapes and doubled braces
    /// included.
    static func markup(_ segment: ItemSegment) -> String {
        switch segment {
        case .text(let text):
            var output = String.UnicodeScalarView()
            for scalar in text.unicodeScalars {
                if scalar == "{" || scalar == "}" {
                    output.append(scalar)
                }
                output.append(scalar)
            }
            return String(output)
        case .value(let placeholder):
            guard !placeholder.arguments.isEmpty else {
                return "{\(placeholder.className)}"
            }
            return "{\(placeholder.className):" + placeholder.arguments.joined(separator: ":") + "}"
        }
    }

    /// The text with the escapes a JSON string needs: quote, backslash, and every scalar below U+0020.
    static func escaped(_ text: String) -> String {
        var result = ""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"":
                result += "\\\""
            case "\\":
                result += "\\\\"
            case "\n":
                result += "\\n"
            case "\t":
                result += "\\t"
            case "\r":
                result += "\\r"
            default:
                if scalar.value < 0x20 {
                    let digits = String(scalar.value, radix: 16)
                    result += "\\u" + String(repeating: "0", count: 4 - digits.count) + digits
                } else {
                    result.unicodeScalars.append(scalar)
                }
            }
        }
        return result
    }
}

enum FailureList {
    /// One template span: its template's ID and its position among the template's spans.
    private struct SpanKey: Hashable {
        let templateID: ScalarString
        let index: Int
    }

    /// Altered and all items of one template, or of one fixture line.
    private struct ItemCounts {
        var altered = 0
        var items = 0
    }

    /// The failure list of one path's scored items. First, for each secret category and row in the report's order,
    /// every template span that is not masked in all its instances:
    /// `<category> <row|-> <template ID> <shape> <masked>/<partly>/<exposed>`, the counts over that span's instances.
    /// A span is listed in its own category's cell, as the report counts it, so a tagged span is listed under its
    /// tag's category with its template's ID. Then, for each ordinary and policy category in the report's order,
    /// every template with an altered item: `<category> <template ID> <altered>/<items>`, and every altered
    /// project-source line by its item ID: `SRC-FIXTURE SRC-FIXTURE#<n> 1/1`. Within a cell, templates come in
    /// corpus order and spans by position. `templates` must hold the template of every non-fixture item.
    static func lines(_ items: [ScoredItem], templates: [Template]) -> [String] {
        var templateByID: [ScalarString: Template] = [:]
        for template in templates {
            templateByID[ScalarString(template.id)] = template
        }
        var spanOrder: [CellKey: [SpanKey]] = [:]
        var spanCounts: [CellKey: [SpanKey: OutcomeCounts]] = [:]
        var itemOrder: [CellKey: [ScalarString]] = [:]
        var itemCounts: [CellKey: [ScalarString: ItemCounts]] = [:]
        for item in items {
            for (index, span) in item.spans.enumerated() where span.kind == .secret {
                let cell = CellKey.of(category: span.category, templateRow: item.templateRow)
                let key = SpanKey(templateID: ScalarString(item.templateID), index: index)
                if spanCounts[cell]?[key] == nil {
                    spanOrder[cell, default: []].append(key)
                }
                spanCounts[cell, default: [:]][key, default: OutcomeCounts()].add(span.outcome)
            }
            let kind = CellKind(category: item.templateCategory)
            guard kind == .ordinary || kind == .policy else {
                continue
            }
            let cell = CellKey.of(category: item.templateCategory, templateRow: item.templateRow)
            let isFixture = ScalarString(item.templateCategory) == ScalarString(Categories.projectSource)
            let key = ScalarString(isFixture ? item.itemID : item.templateID)
            if itemCounts[cell]?[key] == nil {
                itemOrder[cell, default: []].append(key)
            }
            itemCounts[cell, default: [:]][key, default: ItemCounts()].items += 1
            if item.altered {
                itemCounts[cell, default: [:]][key, default: ItemCounts()].altered += 1
            }
        }
        var lines: [String] = []
        for cell in Report.sorted(Array(spanOrder.keys)) {
            for key in spanOrder[cell] ?? [] {
                guard let counts = spanCounts[cell]?[key], counts.masked < counts.total else {
                    continue
                }
                let shape = spanShape(key, templateByID)
                let row = cell.row?.rawValue ?? "-"
                let outcomes = "\(counts.masked)/\(counts.partlyExposed)/\(counts.exposed)"
                lines.append("\(cell.category.text) \(row) \(key.templateID.text) \(shape) \(outcomes)")
            }
        }
        for cell in Report.sorted(Array(itemOrder.keys)) {
            for key in itemOrder[cell] ?? [] {
                guard let counts = itemCounts[cell]?[key], counts.altered > 0 else {
                    continue
                }
                lines.append("\(cell.category.text) \(key.text) \(counts.altered)/\(counts.items)")
            }
        }
        return lines
    }

    private static func spanShape(_ key: SpanKey, _ templates: [ScalarString: Template]) -> String {
        guard let template = templates[key.templateID] else {
            preconditionFailure("no template for a scored span of \(key.templateID.text)")
        }
        let spans = template.item.spans
        precondition(key.index < spans.count, "a scored span the template does not have: \(key.templateID.text)")
        return Shape.of(spans[key.index])
    }
}
