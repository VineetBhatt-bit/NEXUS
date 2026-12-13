// Copyright (c) 2026 Vineet Bhatt
// A template's skeleton (TEMPLATE_FORMAT.md, "Skeleton"): its category and row, with every placeholder replaced by
// its class name, CAT tags kept whole, every space, tab and line break removed, and everything else kept.

enum Skeleton {
    /// The skeleton as text. Literal braces are written doubled, so they cannot be mistaken for a placeholder.
    static func text(of template: Template) -> String {
        var output = template.category + "\u{1}" + (template.row?.rawValue ?? "") + "\u{1}"
        for part in template.item.parts {
            switch part {
            case .context(let segment):
                output += render(segment)
            case .span(let span):
                output += "\u{27E6}"
                if let tag = span.tag {
                    output += "{CAT:\(tag)}"
                }
                for segment in span.segments {
                    output += render(segment)
                }
                output += "\u{27E7}"
            }
        }
        return output
    }

    /// The skeleton as scalar values, for exact comparison (never Swift's canonically equivalent string equality).
    static func key(of template: Template) -> [UInt32] {
        text(of: template).unicodeScalars.map(\.value)
    }

    private static func render(_ segment: ItemSegment) -> String {
        switch segment {
        case .text(let text):
            var output = String.UnicodeScalarView()
            for scalar in text.unicodeScalars where scalar != " " && scalar != "\t" && scalar != "\n" {
                if scalar == "{" || scalar == "}" {
                    output.append(scalar)
                }
                output.append(scalar)
            }
            return String(output)
        case .value(let placeholder):
            return "{\(placeholder.className)}"
        }
    }
}
