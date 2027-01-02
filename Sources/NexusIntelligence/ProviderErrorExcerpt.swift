// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// A short, filtered excerpt of a cloud provider's error reply, shown with the HTTP status when a
/// cloud request is refused (INT-7).
///
/// The reply is untrusted text from the provider. It is only ever displayed, inside quotation marks,
/// in the failure message (`InferenceFailure.rejected`); it never goes into a prompt, an instruction,
/// an earlier turn, a file or a process argument. Only this module can make one, so every excerpt a
/// caller sees has been through `init?(body:knownSecrets:)`:
///
/// 1. At most `bodyByteLimit` bytes of the reply are read. Invalid UTF-8 becomes U+FFFD.
/// 2. A JSON object whose `error` holds a non-empty `message` string, the OpenAI-compatible shape that
///    Anthropic's and Gemini's error bodies share, gives that message; an `error` that is itself a
///    non-empty string gives that string. Any other reply is used as text.
/// 3. Each run of Unicode whitespace (the White_Space property: spaces, tabs and line breaks) becomes
///    one space, and the other control and format characters (Unicode Cc and Cf, such as NUL, ESC,
///    bidirectional overrides, zero-width characters and tag characters) are dropped, before any
///    filter runs, so an invisible character cannot split a secret to hide it. Foundation's whitespace
///    set is not used: it counts the zero-width space as whitespace.
/// 4. Every credential the request carried (`knownSecrets`) is masked wherever it appears, then the
///    prompt path's filter (`Prompt.redact`) masks the formats it knows. The stricter screen filter
///    is in NexusCapture, which this module does not depend on.
/// 5. Curly double quotes become straight ones, so the excerpt cannot close the quotation marks the
///    failure message puts around it.
/// 6. What is left is cut to `characterLimit` characters (whole grapheme clusters) and `scalarLimit`
///    scalars, with "…" when cut.
///
/// A reply with no letter or digit left, such as an empty body or binary noise, gives no excerpt.
public struct ProviderErrorExcerpt: Sendable, Equatable, CustomStringConvertible {
    /// How many bytes from the start of a refused cloud reply are read.
    static let bodyByteLimit = 16_384
    /// The most characters shown, before the ellipsis.
    static let characterLimit = 200
    /// The most Unicode scalars shown, before the ellipsis. A character can carry any number of
    /// combining marks, so counting characters alone does not bound the length.
    static let scalarLimit = 400
    /// Known credentials shorter than this are not searched for: a short value would mask ordinary words.
    static let shortestKnownSecret = 8

    /// The filtered text: at most `characterLimit` characters and an ellipsis. Untrusted: display it
    /// as quoted data only.
    public let text: String

    public var description: String {
        text
    }

    /// The excerpt of `body`, with every value in `knownSecrets` masked, or nil when nothing readable
    /// is left.
    init?(body: Data, knownSecrets: [String] = []) {
        guard !body.isEmpty else {
            return nil
        }
        let read = body.prefix(Self.bodyByteLimit)
        let raw = Self.message(in: read) ?? String(decoding: read, as: UTF8.self)
        var filtered = Self.cleaned(raw)
        // Each credential is cleaned as the text was, so it is found in the text as cleaned.
        for secret in knownSecrets.map(Self.cleaned) where secret.count >= Self.shortestKnownSecret {
            filtered = filtered.replacingOccurrences(of: secret, with: "[redacted]")
        }
        filtered = Prompt.redact(filtered)
        filtered = filtered.replacingOccurrences(of: "\u{201C}", with: "\"")
        filtered = filtered.replacingOccurrences(of: "\u{201D}", with: "\"")
        guard filtered.contains(where: { $0.isLetter || $0.isNumber }) else {
            return nil
        }
        text = Self.capped(filtered)
    }

    /// The error message of an OpenAI-compatible JSON error body, or nil.
    static func message(in body: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else {
            return nil
        }
        let error = object["error"]
        let nested = (error as? [String: Any])?["message"] as? String
        guard let message = nested ?? error as? String,
              !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return message
    }

    /// `text` on one line: each run of whitespace becomes one space, with none at either end, and
    /// the other control and format characters are dropped.
    static func cleaned(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        var spaceBefore = false
        for scalar in text.unicodeScalars {
            if scalar.properties.isWhitespace {
                spaceBefore = spaceBefore || !scalars.isEmpty
                continue
            }
            let category = scalar.properties.generalCategory
            if category == .control || category == .format {
                continue
            }
            if spaceBefore {
                scalars.append(" ")
                spaceBefore = false
            }
            scalars.append(scalar)
        }
        return String(scalars)
    }

    /// `text` cut to `characterLimit` whole characters and `scalarLimit` scalars, with an ellipsis
    /// when it was longer. A first character with more than `scalarLimit` scalars keeps only its
    /// base scalar.
    static func capped(_ text: String) -> String {
        var kept = ""
        var characters = 0
        var scalars = 0
        var cut = false
        for character in text {
            let size = character.unicodeScalars.count
            if characters == characterLimit || scalars + size > scalarLimit {
                cut = true
                break
            }
            kept.append(character)
            characters += 1
            scalars += size
        }
        guard cut else {
            return text
        }
        if kept.isEmpty, let first = text.unicodeScalars.first {
            kept.unicodeScalars.append(first)
        }
        return kept.trimmingCharacters(in: .whitespaces) + "…"
    }
}
