// Copyright (c) 2026 Vineet Bhatt
//
// Prompt redaction tests. Unit tests of Prompt.redact, which masks the question, transcript,
// OCR text, profile and earlier turns before any request: nothing external is involved. Fake
// secrets are assembled by string concatenation, so secret scanners do not flag them.
import Foundation
import XCTest
@testable import NexusIntelligence

final class PromptRedactionTests: XCTestCase {
    private let awsKey = "AKIA" + "ABCDEFGHIJKLMNOP"
    private let jwt = "eyJhbGciOiJIUzI1NiJ9" + ".eyJzdWIiOiIxIn0" + ".abcDEF123"

    func testRunTogetherSecretsAreAllMasked() {
        // One pass of the old rules masked only the first of these: its match ended just before
        // the next key, hiding the word boundary that key needed.
        let chained = "System audio: the ids are " + String(repeating: awsKey, count: 4) + " ok"
        XCTAssertEqual(Prompt.redact(chained), "System audio: the ids are [redacted] ok")
        let long = String(repeating: awsKey, count: 40) + " ok"
        XCTAssertEqual(Prompt.redact(long), "[redacted] ok")
        // A different token glued to the keys needs a second pass.
        let mixed = awsKey + awsKey + "sk-" + "abcdefghijklmnop" + " and Bear" + "er abc.def"
        XCTAssertEqual(Prompt.redact(mixed), "[redacted][redacted] and [redacted]")
        let spaced = [awsKey, awsKey, awsKey].joined(separator: " ")
        XCTAssertEqual(Prompt.redact(spaced), "[redacted] [redacted] [redacted]")
    }

    func testSecretsNextToNonLatinTextAreMaskedAndAsciiNeighboursAreUnchanged() {
        let token = "sk-" + "abcdefghijklmnop"
        let pastWordBoundary: [(text: String, secret: String)] = [
            ("प्रश्न" + token, token),
            ("日本" + awsKey, awsKey),
            ("パスワード" + "pass" + "word: hunter22", "hunter22")
        ]
        for (text, secret) in pastWordBoundary {
            let masked = Prompt.redact(text)
            XCTAssertTrue(masked.hasSuffix("[redacted]"), text)
            XCTAssertFalse(masked.contains(secret), text)
        }
        // After an ASCII letter, digit or underscore, nothing changes.
        let ordinary = ["task-abcdefghijklmnop", "x" + token, "7" + token, "my" + "password: plain", "_" + awsKey]
        for text in ordinary {
            XCTAssertEqual(Prompt.redact(text), text)
        }
    }

    func testEmailMatchingIsLinearAndUnchanged() {
        // A long run of address characters with no "@" (a base64 blob on screen, say) used to
        // be rescanned from every position, which took quadratic time.
        let blob = String(repeating: "QUJDREVGR0hJSktMTU5PUA", count: 2_000)
        let start = ProcessInfo.processInfo.systemUptime
        XCTAssertEqual(Prompt.redact(blob), blob)
        XCTAssertLessThan(ProcessInfo.processInfo.systemUptime - start, 2, "44 KB took too long")
        // The matches are those a plain leftmost search finds, glued addresses included.
        let address = "first.last+tag" + "@" + "mail.example.org"
        XCTAssertEqual(Prompt.redact("Mail " + address + ", then call."), "Mail [redacted], then call.")
        XCTAssertEqual(Prompt.redact("x" + address), "[redacted]")
        XCTAssertEqual(Prompt.redact("(" + address + ")"), "([redacted])")
        XCTAssertEqual(Prompt.redact("user@localhost"), "user@localhost")
        let glued: [(String, String)] = [
            ("alice" + "@example.com-bob" + "@example.org", "[redacted][redacted]"),
            ("alice" + "@example.com_bob" + "@example.org", "[redacted][redacted]"),
            ("u0" + "@ex.comu1" + "@ex.comu2" + "@ex.com", "[redacted][redacted][redacted]"),
            ("x" + "@y.co.uk;z" + "@w.io", "[redacted];[redacted]"),
            ("a@b" + "@c.com", "a@[redacted]")
        ]
        for (text, masked) in glued {
            XCTAssertEqual(Prompt.redact(text), masked, text)
        }
    }

    func testBearerNeverSwallowsTheNextTranscriptLine() {
        let speech = "System audio: what is a bearer\nMicrophone: token rotation"
        XCTAssertEqual(Prompt.redact(speech), speech, "The next speaker label must survive")
        let typeSpeech = "System audio: what is a bearer\nSystem audio: it is a token type"
        XCTAssertEqual(Prompt.redact(typeSpeech), typeSpeech)
    }

    func testBearerTokensAreMaskedAfterAnySpaceAndWhenWrapped() {
        let separators = [" ", "\t", "\u{A0}", "\u{3000}", "\u{2009}", "\u{202F}", "\n", "\r\n", " \n  "]
        for separator in separators {
            let header = "Authorization: Bear" + "er" + separator + jwt
            XCTAssertEqual(Prompt.redact(header), "Authorization: [redacted]", separator.debugDescription)
        }
        // The keyword rule runs first, so a value after "Bearer password=" is masked.
        XCTAssertEqual(Prompt.redact("Bear" + "er pass" + "word=hunter22"), "Bearer [redacted]")
    }

    func testAKeywordValueThatStartsWithBearerIsMasked() {
        let token = "9f8e7d6c5b4a" + "39281706f5e4d3c2"
        let inputs: [(String, String)] = [
            ("X-API-Key: Bear" + "er " + token, "X-[redacted]"),
            ("sec" + "ret: \"Bear" + "er " + token + "\"", "[redacted]\""),
            ("access_" + "token=Bear" + "er\n" + token, "[redacted]"),
            ("api_" + "key: Bear" + "er\u{A0}" + token, "[redacted]"),
            ("pass" + "word: Bear" + "er " + token, "[redacted]")
        ]
        for (text, masked) in inputs {
            XCTAssertEqual(Prompt.redact(text), masked, text.debugDescription)
        }
        // As before, the word after Bearer is taken as its value, and the rest of the sentence stays.
        let prose = "sec" + "ret: Bear" + "er tokens expire hourly"
        XCTAssertEqual(Prompt.redact(prose), "[redacted] expire hourly")
    }

    func testAKeywordAtTheEndOfATranscriptLineLeavesTheNextSpeakerLabel() {
        // The label is not a value: masking it would leave the value visible and merge two lines.
        let kept = [
            "System audio: type the sec" + "ret:\nMicrophone: okay",
            "System audio: set the api_" + "key=\nSystem audio: what is it set to",
            "Microphone: the pass" + "word:\r\nSystem audio: go on",
            "System audio: the access_" + "token:\n\nMicrophone: hold on",
            "System audio: the pass" + "word:  \n  Microphone: indented",
        ]
        for text in kept {
            XCTAssertEqual(Prompt.redact(text), text, text.debugDescription)
        }
        // A Bearer scheme at the line end does not take the label either.
        XCTAssertEqual(Prompt.redact("System audio: sec" + "ret: Bear" + "er\nMicrophone: okay"),
                       "System audio: [redacted]\nMicrophone: okay")
    }

    func testAKeywordValueOnTheNextLineIsStillMasked() {
        // Profile, OCR and typed text: a value on a later line without a speaker label is a value.
        let inputs: [(String, String)] = [
            ("pass" + "word:\n  hunter22", "[redacted]"),
            ("sec" + "ret=\n\"abc123\"", "[redacted]\""),
            ("api_" + "key:\r\n\n  k3y-v4lue rest", "[redacted] rest"),
            ("pass" + "word:\nSystem: admin", "[redacted] admin"),
            ("pass" + "word: hunter22", "[redacted]"),
            // Only a label exactly as a transcript line renders it is left: case and space count.
            ("access-" + "token=\nMicrophone:hunter22", "[redacted]"),
            ("pass" + "word:\nmicrophone: hunter22", "[redacted] hunter22"),
            ("sec" + "ret:\nSYSTEM AUDIO: hunter22", "[redacted] AUDIO: hunter22"),
        ]
        for (text, masked) in inputs {
            XCTAssertEqual(Prompt.redact(text), masked, text.debugDescription)
        }
    }

    func testAWrappedBearerValueIsMaskedOnlyWhenItIsLong() {
        // Pinned trade-off: Bearer crosses one line break only into a token of 20 or more
        // characters, so a speaker label on the next transcript line is never swallowed.
        let long = String(repeating: "a1", count: 10)
        let short = String(repeating: "a1", count: 9) + "a"
        XCTAssertEqual(Prompt.redact("Authorization: Bear" + "er\n" + long), "Authorization: [redacted]")
        XCTAssertEqual(Prompt.redact("Authorization: Bear" + "er\n" + short), "Authorization: Bearer\n" + short)
        XCTAssertEqual(Prompt.redact("Authorization: Bear" + "er\n\n" + jwt), "Authorization: Bearer\n\n" + jwt)
    }
}
