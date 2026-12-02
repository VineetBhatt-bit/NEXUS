// Copyright (c) 2026 Vineet Bhatt
//
// Transcript excerpt and prompt redaction tests (INFE-3, DESK-R1 step 1). Unit tests of pure
// functions and of the prompt builder: no model, network or capture is involved. Fake secrets
// are assembled by string concatenation, so secret scanners do not flag them.
import Foundation
import XCTest
@testable import NexusIntelligence

final class TranscriptExcerptTests: XCTestCase {
    private let marker = TranscriptExcerpt.omissionMarker
    private let limit = TranscriptExcerpt.byteLimit
    private let awsKey = "AKIA" + "ABCDEFGHIJKLMNOP"

    // MARK: Clipping

    func testPrepareKeepsTheNewestWholeLinesWithAMarker() {
        let all = lines(300)
        let text = all.joined(separator: "\n")
        XCTAssertGreaterThan(text.utf8.count, limit)

        let excerpt = TranscriptExcerpt.prepare(text)
        XCTAssertLessThanOrEqual(excerpt.utf8.count, limit)
        var kept = excerpt.components(separatedBy: "\n")
        XCTAssertEqual(kept.removeFirst(), marker)
        XCTAssertEqual(kept, Array(all.suffix(kept.count)), "Only whole lines, newest last")
        let oneMore = ([marker] + all.suffix(kept.count + 1)).joined(separator: "\n")
        XCTAssertGreaterThan(oneMore.utf8.count, limit, "As many lines as fit")

        let fits = lines(10).joined(separator: "\n")
        XCTAssertEqual(TranscriptExcerpt.prepare(fits), fits, "Speech that fits is unchanged")
        XCTAssertEqual(TranscriptExcerpt.prepare("  Microphone: short\n"), "Microphone: short")
        let exact = String(repeating: "a", count: limit)
        XCTAssertEqual(TranscriptExcerpt.newest(exact), exact, "Exactly the limit fits")
    }

    func testAnOverlongLineIsCutSafely() throws {
        let room = limit - marker.utf8.count - 1

        // No spaces: the cut falls on a Unicode scalar boundary inside multi-byte text.
        let packed = "System audio: " + String(repeating: "क्याहै", count: 600)
        let packedBytes = Array(packed.utf8)
        XCTAssertEqual(packedBytes[packedBytes.count - room] & 0xc0, 0x80, "Control: the cut point splits a scalar")
        let cut = TranscriptExcerpt.prepare(packed)
        let cutBody = try XCTUnwrap(body(of: cut))
        XCTAssertLessThanOrEqual(cut.utf8.count, limit)
        XCTAssertTrue(packedBytes.ends(with: cutBody), "The excerpt is the end of the line")
        XCTAssertFalse(cut.unicodeScalars.contains("\u{FFFD}"), "The cut split a Unicode scalar")
        XCTAssertGreaterThanOrEqual(cutBody.count, room - 3, "At most one partial scalar is dropped")

        // With a space within 64 bytes of the cut, the excerpt starts at a word.
        let words = "System audio: " + (0..<2_000).map { "w\($0)" }.joined(separator: " ")
        let wordBytes = Array(words.utf8)
        let before = wordBytes[wordBytes.count - room - 1]
        XCTAssertNotEqual(before, UInt8(ascii: " "), "Control: the cut point is not already at a word")
        let wordBody = try XCTUnwrap(body(of: TranscriptExcerpt.prepare(words)))
        XCTAssertTrue(wordBytes.ends(with: wordBody))
        XCTAssertEqual(wordBytes[wordBytes.count - wordBody.count - 1], UInt8(ascii: " "), "Cut after a space")
        XCTAssertGreaterThanOrEqual(wordBody.count, room - TranscriptExcerpt.spaceSearchBytes)
        let cutPoint = wordBytes.count - room
        let chosen = wordBytes.count - wordBody.count - 1
        XCTAssertLessThanOrEqual(cutPoint, chosen, "The excerpt never starts before the cut point")
        if cutPoint <= chosen {
            let skipped = wordBytes[cutPoint..<chosen]
            XCTAssertFalse(skipped.contains(UInt8(ascii: " ")), "The cut takes the first space after the cut point")
        }

        // A cut point that already starts a word is kept, even with a space just after it.
        let tail = " yy " + String(repeating: "y", count: room - 3)
        let atWord = "System audio: " + String(repeating: "x", count: 500) + tail
        let atWordBody = try XCTUnwrap(body(of: TranscriptExcerpt.prepare(atWord)))
        XCTAssertEqual(atWordBody.count, room)
        XCTAssertTrue(atWordBody.starts(with: Array("yy ".utf8)))
    }

    func testALongQuestionFollowedByAShortReplyIsKept() throws {
        // The question line is longer than the room, and a short reply follows it. Cutting only at
        // line starts would keep the reply alone and drop the question.
        let words = (0..<80).map { "word\($0)" }.joined(separator: " ")
        let question = "System audio: Could you explain " + words + " and how you would test it?"
        let replies = [
            "Microphone: Sure.",
            "Microphone: Okay, let me think.",
            "Microphone: Okay, let me think about that for a sec."
        ]
        XCTAssertEqual(replies.map(\.utf8.count), [17, 31, 52])
        for reply in replies {
            let text = [lines(20).joined(separator: "\n"), question, reply].joined(separator: "\n")
            for room in [125, 250, 500] {
                let excerpt = TranscriptExcerpt.prepare(text, limit: room)
                let label = "limit \(room), reply of \(reply.utf8.count) bytes"
                XCTAssertLessThanOrEqual(excerpt.utf8.count, room, label)
                XCTAssertTrue(excerpt.hasSuffix("how you would test it?\n" + reply), "\(label): \(excerpt)")
                XCTAssertGreaterThan(excerpt.utf8.count, room - TranscriptExcerpt.spaceSearchBytes - 16, label)
            }
        }
    }

    func testTheSpaceSearchStaysInsideTheLineItCuts() {
        // The end of the question has no space near the cut point, and the next line starts 30
        // bytes after it. A search that ran on would cut after the next line's speaker label.
        let reply = "Microphone: Let me think about those trade-offs for a moment."
        let question = "System audio: What does this identifier mean? " + String(repeating: "x", count: 60) + "?"
        let text = [lines(20).joined(separator: "\n"), question, reply].joined(separator: "\n")
        let bytes = Array(text.utf8)
        let newline = bytes.count - reply.utf8.count - 1
        let cutPoint = bytes.count - (125 - marker.utf8.count - 1)
        XCTAssertEqual(newline - cutPoint, 30, "Control: the next line starts 30 bytes after the cut point")
        let excerpt = TranscriptExcerpt.prepare(text, limit: 125)
        XCTAssertTrue(excerpt.hasSuffix("x?\n" + reply), excerpt)
    }

    func testShorteningAnExcerptAgainKeepsOneMarkerWithinEachLimit() {
        // The prompt shortens a prepared excerpt, which already starts with the marker, to
        // 8,000 / divisor bytes. Sizes just over each limit catch a marker left out of the count.
        let excerpt = TranscriptExcerpt.prepare(lines(300).joined(separator: "\n"))
        let newestLine = lines(1, from: 299)[0]
        for divisor in [1, 2, 4, 8, 16, 32, 64] {
            let room = limit / divisor
            let shorter = TranscriptExcerpt.prepare(excerpt, limit: room)
            XCTAssertLessThanOrEqual(shorter.utf8.count, room, "divisor \(divisor)")
            XCTAssertTrue(shorter.hasPrefix(marker + "\n"), "divisor \(divisor)")
            XCTAssertEqual(shorter.components(separatedBy: marker).count, 2, "One marker at divisor \(divisor)")
            XCTAssertTrue(shorter.hasSuffix(newestLine), "divisor \(divisor)")
            for extra in 1...(marker.utf8.count + 2) {
                let filler = String(repeating: "q", count: room + extra - marker.utf8.count - 1)
                let marked = marker + "\n" + filler
                XCTAssertLessThanOrEqual(TranscriptExcerpt.newest(marked, limit: room).utf8.count, room,
                                         "\(extra) bytes over \(room)")
            }
        }
        // A space as the very last byte is never a cut point, so the cut keeps some text.
        let trailing = String(repeating: "z", count: 100) + " "
        XCTAssertFalse(TranscriptExcerpt.newest(trailing, limit: 40).hasSuffix(marker + "\n"))
    }

    // MARK: Redaction

    func testSecretsAreMaskedBeforeTheCutAndOrdinarySpeechIsUnchanged() throws {
        let ordinary = """
        Microphone: let total = count + 1; token = next(); the secretary: Alice
        System audio: What is O(n log n)? Use a key-value store. Our password policy matters.
        """
        XCTAssertEqual(TranscriptExcerpt.prepare(ordinary), ordinary)

        let secrets = [
            "sk-" + "proj" + "abcdef123456",
            "hunter" + "22",
            "candidate" + "@" + "example.com",
            "abc" + ".def-ghi",
            "MIIabc" + "secretbody"
        ]
        let spoken = """
        System audio: The key is \(secrets[0]) and the pass\("word"): \(secrets[1]).
        Microphone: Mail \(secrets[2]) with the header Bear\("er") \(secrets[3]).
        System audio: -----BEGIN RSA \("PRIVATE") KEY-----
        \(secrets[4])
        -----END RSA \("PRIVATE") KEY-----
        """
        let masked = TranscriptExcerpt.prepare(spoken)
        for secret in secrets {
            XCTAssertFalse(masked.contains(secret), "Leaked \(secret)")
        }
        XCTAssertTrue(masked.contains("System audio: The key is [redacted]"), masked)

        // A cut before redaction would land inside this token and send its tail. Redacting
        // first replaces the whole token, so no part of it is sent.
        let token = "gh" + "p_" + String(repeating: "Ab1", count: 40)
        let straddle = "System audio: " + String(repeating: "x", count: 2_000) + " " + token + " "
            + String(repeating: "y", count: 7_852)
        let earliest = straddle.utf8.count - (limit - marker.utf8.count - 1)
        let tokenStart = 14 + 2_000 + 1
        XCTAssertEqual(earliest, tokenStart + 10, "Control: the cut point lies inside the token")
        let clippedFirst = TranscriptExcerpt.redacted(TranscriptExcerpt.newest(straddle))
        XCTAssertTrue(clippedFirst.contains("Ab1Ab1Ab1"), "Control: clipping first leaks the token's tail")
        let excerpt = TranscriptExcerpt.prepare(straddle)
        XCTAssertFalse(excerpt.contains("Ab1Ab1"), "Part of the token was sent")
        XCTAssertTrue(excerpt.contains("[redacted]"))

        // The same holds in the request the model receives.
        let evidence = try evidenceField(InterviewRequest(question: "Answer it.", transcript: straddle))
        XCTAssertFalse(evidence.isEmpty)
        XCTAssertFalse(evidence.contains("Ab1Ab1"))
        let newMatch = try evidenceField(InterviewRequest(question: "Answer it.", transcript: newMatchProbe()))
        XCTAssertEqual(newMatch, marker + "\n[redacted]", "A cut that starts a token is redacted too")
    }

    func testAnUnterminatedPrivateKeyHeaderMasksEverythingAfterIt() {
        // Pinned (INFE-4): the key pattern runs to the end of the text when there is no END
        // line, so later speech, the question included, is masked rather than sent.
        let question = "System audio: What is a heap?"
        let header = "Microphone: -----BEGIN RSA " + "PRIVATE" + " KEY-----"
        let excerpt = TranscriptExcerpt.prepare([header, "Microphone: MIIabc", question].joined(separator: "\n"))
        XCTAssertEqual(excerpt, "Microphone: [redacted]")
        XCTAssertFalse(excerpt.contains(question))
    }

    func testPrepareIsAFixedPointOnTheProbeCorpus() {
        let corpus: [(String, String)] = [
            ("300 lines", lines(300).joined(separator: "\n")),
            ("packed Hindi", "System audio: " + String(repeating: "क्याहै", count: 600)),
            ("words", "System audio: " + (0..<2_000).map { "w\($0)" }.joined(separator: " ")),
            ("emoji", "Microphone: " + String(repeating: "👩‍💻", count: 800)),
            ("a cut that starts a token", newMatchProbe()),
            ("four run-together key IDs", "System audio: the ids are " + String(repeating: awsKey, count: 4) + " ok"),
            ("run-together key IDs at the cut", keyIDsAtTheCut()),
            ("bearer across a line break", (lines(150) + ["System audio: what is a bearer", "Microphone: token"])
                .joined(separator: "\n")),
            ("blank lines", lines(150).joined(separator: "\n\n")),
            ("whitespace", "  \n "),
            ("empty", "")
        ]
        for (name, text) in corpus {
            let once = TranscriptExcerpt.prepare(text)
            XCTAssertEqual(TranscriptExcerpt.prepare(once), once, name)
            XCTAssertEqual(TranscriptExcerpt.redacted(once), once, "\(name): redaction changes the excerpt")
            XCTAssertEqual(TranscriptExcerpt.newest(once), once, name)
            XCTAssertLessThanOrEqual(once.utf8.count, limit, name)
            XCTAssertFalse(once.unicodeScalars.contains("\u{FFFD}"), name)
            XCTAssertFalse(once.contains("AKIA"), name)
        }
        XCTAssertEqual(TranscriptExcerpt.prepare(newMatchProbe()), marker + "\n[redacted]")
    }

    // MARK: The prompt (INFE-3)

    func testTheNewestQuestionSurvivesWhereTheOldClipDroppedIt() throws {
        // 6,000 bytes of older speech, the question, then 3,000 bytes of later speech. The old
        // clip kept the oldest two-thirds and the newest third, and lost the question between.
        let older = lines(bytes: 6_000, from: 0)
        let question = "System audio: How would you design a rate limiter for a public API?"
        let later = lines(bytes: 3_000, from: 1_000)
        let transcript = (older + [question] + later).joined(separator: "\n")
        XCTAssertFalse(Prompt.clipped(transcript, limit: 8_000).contains(question), "Control: the old clip loses it")

        let request = InterviewRequest(question: "Answer the spoken question.", transcript: transcript)
        let model = LocalModel(name: "m", size: 1, supportsVision: false)
        let window = try LocalBudget(model: model, requestedContext: 16_384, requestedOutput: 4_096, image: false)
        let small = try LocalBudget(model: model, requestedContext: 3_072, requestedOutput: 256, image: false)
        let newest = try XCTUnwrap(later.last)
        let cloud = try evidenceField(request, cloudScope: [.transcript])
        let local = try evidenceField(request, tokenBudget: window.inputTokens)
        let halved = try evidenceField(request, tokenBudget: small.inputTokens)
        XCTAssertLessThanOrEqual(halved.utf8.count, limit / 2, "Control: the small window halved it")
        for (route, evidence) in [("cloud", cloud), ("local", local), ("local, halved", halved)] {
            XCTAssertTrue(evidence.contains(question), route)
            XCTAssertTrue(evidence.hasPrefix(marker + "\n"), route)
            XCTAssertTrue(evidence.hasSuffix(newest), route)
        }
    }

    func testABudgetShortenedTranscriptKeepsItsNewestLines() throws {
        // A small window forces the prompt to shorten its references. The transcript keeps its
        // newest lines, and a question 2,000 bytes from the end survives.
        let question = "System audio: Why is a B-tree better than a binary tree on disk?"
        let later = lines(bytes: 2_000, from: 1_000)
        let all = lines(bytes: 7_000, from: 0) + [question] + later
        let request = InterviewRequest(question: "Answer the spoken question.", transcript: all.joined(separator: "\n"))
        let model = LocalModel(name: "m", size: 1, supportsVision: false)
        let small = try LocalBudget(model: model, requestedContext: 3_072, requestedOutput: 256, image: false)
        let evidence = try evidenceField(request, tokenBudget: small.inputTokens)

        XCTAssertLessThanOrEqual(evidence.utf8.count, limit / 2, "Control: the window halved it")
        XCTAssertGreaterThan(evidence.utf8.count, limit / 4, "Control: only once")
        XCTAssertTrue(evidence.hasPrefix(marker + "\n"))
        XCTAssertTrue(evidence.contains(question))
        XCTAssertTrue(evidence.hasSuffix(try XCTUnwrap(later.last)))
        XCTAssertFalse(evidence.contains("[… omitted …]"), "Shortened newest-first, not in the middle")
    }

    func testAShortenedExcerptIsRedactedAgain() throws {
        // The prompt shortens the excerpt to 4,000 bytes for a small window. That cut lands on
        // "sk-…" just after an "x", which no earlier pass masked, so the shorter excerpt must be
        // redacted again.
        var after = "s" + "k-" + "abcdefghijklmnop" + String(repeating: "q", count: 60)
        var index = 0
        while after.utf8.count < 3_950 {
            after += " v\(index)"
            index += 1
        }
        after += String(repeating: "z", count: 3_967 - after.utf8.count)
        let before = "System audio: " + (0..<1_500).map { "w\($0)" }.joined(separator: " ") + " x"
        let line = before + after
        let excerpt = TranscriptExcerpt.prepare(line)
        let cutOnly = TranscriptExcerpt.newest(excerpt, limit: limit / 2)
        XCTAssertTrue(cutOnly.hasPrefix(marker + "\n" + "sk-"), "Control: the 4,000-byte cut starts a token")

        let request = InterviewRequest(question: "Answer the spoken question.", transcript: line)
        var shortened: String?
        for budget in stride(from: 6_000, to: 500, by: -25) {
            let evidence = try evidenceField(request, tokenBudget: budget)
            if evidence.utf8.count <= limit / 2 {
                shortened = evidence
                break
            }
        }
        let evidence = try XCTUnwrap(shortened)
        XCTAssertGreaterThan(evidence.utf8.count, limit / 4, "Control: shortened once, to 4,000 bytes")
        XCTAssertFalse(evidence.contains("sk-"))
        XCTAssertTrue(evidence.hasPrefix(marker + "\n[redacted]"))
    }

    func testAMaskFromTheFirstCutSurvivesFurtherShortening() throws {
        // The 8,000-byte cut lands on "sk-…" just after an "x", so the first excerpt masks the
        // token. Speech follows it, so a small window shortens that excerpt further, and the rest
        // of the token must stay masked. Since the transcript shrinks last, cutting the raw
        // transcript again would pass too (a differential fuzz found no prompt it changes): this
        // pins the property, not the mechanism.
        let head = "System audio: then the key she read out was x"
        let speech = (0..<60).map { "System audio: line \($0) is about queues, stacks and heaps." }
        let tail = "\n" + speech.joined(separator: "\n")
        let room = limit - marker.utf8.count - 1
        let token = "s" + "k-" + String(repeating: "a", count: room - tail.utf8.count - 3)
        let transcript = head + token + tail
        XCTAssertEqual(transcript.utf8.count - room, head.utf8.count, "Control: the first cut lands on \"sk-\"")
        let screen = String(repeating: "OCR line with code: let value = compute(index) // 42\n", count: 400)
        let request = InterviewRequest(question: "Answer the spoken question.", mode: .live,
                                       screen: screen, transcript: transcript)
        var shortened = 0
        for budget in stride(from: 3_000, through: 900, by: -300) {
            let evidence = try evidenceField(request, tokenBudget: budget)
            XCTAssertFalse(evidence.contains(String(repeating: "a", count: 16)), "budget \(budget)")
            XCTAssertTrue(evidence.hasSuffix(speech[59]), "The newest speech is kept, budget \(budget)")
            if try Prompt.build(request, cloudScope: nil, tokenBudget: budget).transcriptShortened {
                shortened += 1
            }
        }
        XCTAssertGreaterThan(shortened, 2, "Control: the window shortens the transcript at several budgets")
    }

    func testATokenDenseTranscriptAtTheFloorIsStillAnswered() throws {
        // A model with a 2,048-token window leaves 896 tokens for input. Every reference is at
        // its smallest and the newest speech is Hindi, which costs more tokens per byte. The old
        // middle clip fitted this, so the newest-first excerpt must too.
        let hindiLine = "System audio: " + String(repeating: "क्या है ", count: 12)
        let spoken = (lines(bytes: 9_000, from: 0) + Array(repeating: hindiLine, count: 40)).joined(separator: "\n")
        let answer = String(repeating: "A heap is a tree. ", count: 30)
        let turns = (0..<4).map { InterviewTurn(question: "What is a heap number \($0)?", answer: answer) }
        let request = InterviewRequest(
            question: "Answer the interview question in the attached transcript.",
            mode: .live,
            history: turns,
            resume: String(repeating: " Worked on caching systems.", count: 40),
            screen: String(repeating: "func insert(_ value: Int) { heap.append(value) } ", count: 60),
            transcript: spoken
        )
        let evidence = try evidenceField(request, tokenBudget: 896)
        XCTAssertLessThanOrEqual(evidence.utf8.count, limit / 64, "Control: shortened past the others' floor")
        XCTAssertTrue(evidence.hasPrefix(marker + "\n"))
        XCTAssertFalse(evidence.unicodeScalars.contains("\u{FFFD}"))
        let newestLine = hindiLine.trimmingCharacters(in: .whitespaces)
        XCTAssertTrue(newestLine.hasSuffix(String(evidence.dropFirst(marker.count + 1))), "The newest speech")
    }

    func testHandoverProbeTableIsAnsweredNotRefused() throws {
        // The probes in HANDOVER.md that Codex's refusal failed. Each is answered, locally and
        // in the cloud, and shows what was masked or left out.
        let model = LocalModel(name: "m", size: 1, supportsVision: false)
        let wide = try LocalBudget(model: model, requestedContext: 16_384, requestedOutput: 4_096, image: false)
        let narrow = try LocalBudget(model: model, requestedContext: 4_096,
                                     requestedOutput: InferenceConfiguration.defaultLocalOutputTokens, image: false)
        let english9K = lines(bytes: 9_000, from: 0)
        let english5K = lines(bytes: 5_000, from: 0)
        let email = "candidate" + "@" + "example.com"
        let probes: [(name: String, transcript: String, window: LocalBudget)] = [
            ("9 KB of English, 16K window", english9K.joined(separator: "\n"), wide),
            ("bearer token", "System audio: How does a bearer token work?", wide),
            ("email address", "System audio: Send the slides to \(email) after the call.", wide),
            ("5 KB, 4K window", english5K.joined(separator: "\n"), narrow),
            ("short and clean", "System audio: What is a heap?", wide)
        ]
        var answered: [String: String] = [:]
        for probe in probes {
            let request = InterviewRequest(question: "Answer the spoken question.", transcript: probe.transcript)
            let cloud = try evidenceField(request, cloudScope: [.transcript])
            answered[probe.name] = try evidenceField(request, tokenBudget: probe.window.inputTokens)
            if probe.transcript.utf8.count < 1_000 {
                XCTAssertEqual(cloud, answered[probe.name], probe.name)
            }
        }
        XCTAssertEqual(answered["bearer token"], "System audio: How does a [redacted] work?")
        XCTAssertEqual(answered["email address"], "System audio: Send the slides to [redacted] after the call.")
        XCTAssertEqual(answered["short and clean"], "System audio: What is a heap?")
        XCTAssertTrue(answered["9 KB of English, 16K window"]?.hasSuffix(english9K.last ?? "-") == true)
        let narrowEvidence = try XCTUnwrap(answered["5 KB, 4K window"])
        XCTAssertTrue(narrowEvidence.hasPrefix(marker + "\n"), "Control: the 4K window shortened it")
        XCTAssertTrue(narrowEvidence.hasSuffix(english5K.last ?? "-"))
    }

    // MARK: Helpers

    /// `count` transcript lines of about 64 bytes, alternating sources, numbered from `first`.
    private func lines(_ count: Int, from first: Int = 0) -> [String] {
        (first..<(first + count)).map { index in
            let source = index.isMultiple(of: 2) ? "System audio" : "Microphone"
            return "\(source): line \(index) talks about queues, stacks and hash maps."
        }
    }

    /// Whole lines totalling at least `bytes` bytes with their line breaks.
    private func lines(bytes: Int, from first: Int) -> [String] {
        var result: [String] = []
        var total = 0
        var index = first
        while total < bytes {
            let line = lines(1, from: index)[0]
            result.append(line)
            total += line.utf8.count + 1
            index += 1
        }
        return result
    }

    /// An overlong line whose cut point falls on "sk-…" just after an "x", so the cut itself
    /// starts something the redactor matches.
    private func newMatchProbe() -> String {
        let head = "System audio: " + String(repeating: "a", count: 500) + "x"
        let probe = head + "s" + "k-" + "abcdefghijklmnop" + String(repeating: "b", count: 7_948)
        let earliest = probe.utf8.count - (limit - marker.utf8.count - 1)
        XCTAssertEqual(earliest, head.utf8.count, "Control: the probe's cut point lies on \"sk-\"")
        return probe
    }

    /// An overlong line whose cut point falls on the first of three run-together key IDs, which
    /// follow an "x" and so are not masked before the cut.
    private func keyIDsAtTheCut() -> String {
        let head = "System audio: " + String(repeating: "a", count: 400) + "x"
        let probe = head + String(repeating: awsKey, count: 3) + String(repeating: "b", count: 7_907)
        let earliest = probe.utf8.count - (limit - marker.utf8.count - 1)
        XCTAssertEqual(earliest, head.utf8.count, "Control: the probe's cut point lies on the first key")
        return probe
    }

    /// The bytes after the marker line, or nil when there is no marker.
    private func body(of excerpt: String) -> [UInt8]? {
        let bytes = Array(excerpt.utf8)
        let header = Array((marker + "\n").utf8)
        guard bytes.starts(with: header) else {
            return nil
        }
        return Array(bytes.dropFirst(header.count))
    }

    private func evidenceField(_ request: InterviewRequest, cloudScope: Set<ContextSource>? = nil,
                               tokenBudget: Int? = nil) throws -> String {
        let messages = try Prompt.messages(request, cloudScope: cloudScope, tokenBudget: tokenBudget)
        let content = try XCTUnwrap(messages.last?.content)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(content.utf8)) as? [String: Any])
        return try XCTUnwrap(json["transcriptEvidence"] as? String)
    }
}

private extension Array where Element == UInt8 {
    func ends(with suffix: [UInt8]) -> Bool {
        count >= suffix.count && Array(self[(count - suffix.count)...]) == suffix
    }
}
