// Copyright (c) 2026 Vineet Bhatt
// Makes one item from a template and its stream (TEMPLATE_FORMAT.md, "Generation", Stored item): the text the
// redaction paths receive, with span markers and CAT tags removed and PHONE heads written as context, and the
// spans as scalar offsets into that text.

/// A span of a generated item: scalar offsets into the stored text, the end exclusive.
struct GeneratedSpan: Equatable {
    enum Kind: String, Equatable {
        case secret
        case policy
    }

    let start: Int
    let end: Int
    let kind: Kind
    let category: String
}

/// One generated item, before the item checks.
struct GeneratedItem: Equatable {
    let scalars: [Unicode.Scalar]
    let spans: [GeneratedSpan]
    /// Where each JWT, JWT:unsecured and JWE value stands, for item check 5.
    let tokenValues: [Range<Int>]

    var text: String {
        String(String.UnicodeScalarView(scalars))
    }

    func text(of span: GeneratedSpan) -> String {
        String(String.UnicodeScalarView(scalars[span.start..<span.end]))
    }
}

enum ItemBuilder {
    /// One drawn piece of an item.
    private struct Piece {
        let head: [Unicode.Scalar]
        let text: [Unicode.Scalar]
        let isToken: Bool
    }

    /// Draws every placeholder from left to right and assembles the stored item.
    static func build(_ template: Template, stream: inout DrawStream) throws -> GeneratedItem {
        let isPolicy = Categories.kind(of: template.category) == .policy
        var scalars: [Unicode.Scalar] = []
        var spans: [GeneratedSpan] = []
        var tokenValues: [Range<Int>] = []

        func place(_ piece: Piece) {
            if piece.isToken {
                tokenValues.append(scalars.count..<scalars.count + piece.text.count)
            }
            scalars += piece.text
        }

        for part in template.item.parts {
            switch part {
            case .context(let segment):
                place(try draw(segment, stream: &stream))
            case .span(let span):
                // The span's values are drawn first, so that a PHONE head can be written before the span starts.
                var pieces: [Piece] = []
                for segment in span.segments {
                    pieces.append(try draw(segment, stream: &stream))
                }
                scalars += pieces.last(where: { !$0.head.isEmpty })?.head ?? []
                let start = scalars.count
                pieces.forEach(place)
                let kind: GeneratedSpan.Kind = isPolicy ? .policy : .secret
                let category = span.tag ?? template.category
                spans.append(GeneratedSpan(start: start, end: scalars.count, kind: kind, category: category))
            }
        }
        return GeneratedItem(scalars: scalars, spans: spans, tokenValues: tokenValues)
    }

    private static func draw(_ segment: ItemSegment, stream: inout DrawStream) throws -> Piece {
        switch segment {
        case .text(let text):
            return Piece(head: [], text: Array(text.unicodeScalars), isToken: false)
        case .value(let placeholder):
            let value = try ValueDrawer.draw(placeholder.valueClass, stream: &stream)
            let isToken: Bool
            switch placeholder.valueClass {
            case .jwt, .jwe:
                isToken = true
            default:
                isToken = false
            }
            let head = Array(value.head.unicodeScalars)
            return Piece(head: head, text: Array(value.text.unicodeScalars), isToken: isToken)
        }
    }
}
