// Copyright (c) 2026 Vineet Bhatt
//
// Support for the hot-path performance tests (M10): the opt-in switch for measured runs,
// nearest-rank percentiles, the default-run growth guard and deterministic inputs. Nothing here
// uses a model, the network, the Keychain or a fake of an app type; the inputs are synthetic text
// written by the test. Fake secrets are assembled by concatenation, so secret scanners do not flag
// them.
import Foundation
import XCTest
@testable import NexusIntelligence

/// Work timed by the performance tests. It returns a positive value derived from its result, which
/// the caller keeps, so an optimising build cannot drop the work as unused.
typealias HotPathWork = () -> Int

/// The opt-in switch for the measured runs. Default runs skip them, so they stay fast.
enum HotPathMode {
    static let variable = "NEXUS_PERF"
    /// Measured iterations per path. The printed percentiles are read from at least this many samples.
    static let iterations = 20

    static var isEnabled: Bool {
        isEnabled(in: ProcessInfo.processInfo.environment)
    }

    /// Whether `environment` turns the measured runs on: only the exact value "1" does.
    static func isEnabled(in environment: [String: String]) -> Bool {
        environment[variable] == "1"
    }

    /// The build configuration, printed with every measurement: a debug build is much slower.
    static var configuration: String {
        #if DEBUG
        return "debug"
        #else
        return "release"
        #endif
    }

    /// A duration in seconds.
    static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

/// Nearest-rank percentiles, the definition the redaction benchmark uses (benchmarks/redaction/PROTOCOL.md,
/// "Medians and percentiles").
enum NearestRank {
    /// The value at 1-based rank ceil(percent / 100 * n) of the values sorted ascending, the rank at
    /// least 1; nil for none. The product percent * n is formed before the division, so an integral
    /// percent gives the exact rank (dividing first makes ceil(7 / 100 * 100) 8, not 7).
    static func percentile(_ values: [Double], _ percent: Double) -> Double? {
        guard !values.isEmpty else {
            return nil
        }
        precondition((0...100).contains(percent), "percent outside 0...100")
        let sorted = values.sorted()
        let rank = Int((percent * Double(sorted.count) / 100).rounded(.up))
        return sorted[min(sorted.count, max(1, rank)) - 1]
    }
}

/// The lines the measured runs print.
enum HotPathReport {
    /// A duration in a unit that suits it: microseconds below a millisecond, milliseconds below a
    /// second, else seconds.
    static func format(seconds: Double) -> String {
        if seconds < 0.001 {
            return String(format: "%.2f µs", seconds * 1_000_000)
        }
        if seconds < 1 {
            return String(format: "%.3f ms", seconds * 1_000)
        }
        return String(format: "%.3f s", seconds)
    }

    /// One line: the path, the sample count, and the nearest-rank P50 and P95 of one call.
    static func line(_ label: String, samples: [Double], detail: String) -> String {
        let p50 = NearestRank.percentile(samples, 50).map(format(seconds:)) ?? "none"
        let p95 = NearestRank.percentile(samples, 95).map(format(seconds:)) ?? "none"
        return "NEXUS-PERF \(label): n=\(samples.count) P50=\(p50) P95=\(p95) per call "
            + "(\(detail); \(HotPathMode.configuration) build)"
    }
}

/// A cheap default-run guard against accidental quadratic behaviour. It asserts no
/// machine-specific time.
///
/// The caller gives two pieces of work, the second on an input `sizeFactor` times the first's. The
/// guard runs each once to warm up, then times them alternately, `samples` times each, and keeps
/// each one's best time, which background load can only raise. Work faster than
/// `minimumSampleSeconds` is repeated within every sample, the same number of times for both.
///
/// Linear work gives a ratio near 4 and quadratic work near 16, less any part that does not grow.
/// The guard fails above `maximumRatio`, 8, the geometric mean of the two: time that grows faster
/// than the input to the power 1.5, about 2.8 times per doubling. A limit of quadrupling per
/// doubling would almost never fire, since quadratic work reaches it only when nothing else takes
/// time. A ratio over the limit is measured again, up to `attempts`
/// times, and the guard fails only when every attempt is over it, so a burst of load does not fail
/// it while real quadratic growth, which repeats, does.
enum GrowthGuard {
    static let sizeFactor = 4
    static let maximumRatio = 8.0
    static let samples = 5
    static let attempts = 3
    static let minimumSampleSeconds = 0.002
    static let maximumRepeats = 100_000

    struct Measurement: Equatable {
        let smallSeconds: Double
        let largeSeconds: Double
        let repeats: Int

        var ratio: Double {
            largeSeconds / max(smallSeconds, 1e-9)
        }

        var isPathological: Bool {
            ratio > GrowthGuard.maximumRatio
        }
    }

    /// Whether a run of attempts shows pathological growth: only when every attempt does.
    static func isPathological(_ attempts: [Measurement]) -> Bool {
        !attempts.isEmpty && attempts.allSatisfy(\.isPathological)
    }

    /// Measures until one attempt is within the limit, at most `attempts` times. The checksum sums
    /// every value the work returned.
    static func check(small: HotPathWork, large: HotPathWork) -> (attempts: [Measurement], checksum: Int) {
        var attempts: [Measurement] = []
        var checksum = 0
        while attempts.count < Self.attempts {
            let result = measure(small: small, large: large)
            attempts.append(result.measurement)
            checksum &+= result.checksum
            if !result.measurement.isPathological {
                break
            }
        }
        return (attempts, checksum)
    }

    /// Whether any of up to `attempts` measurements is over the limit, stopping at the first that is.
    /// The guard's own power test asks whether quadratic work shows at all, so a burst of load that
    /// lifts one attempt's small side does not fail it.
    static func anyAttemptIsPathological(_ measure: () -> Measurement) -> Bool {
        for _ in 0..<attempts where measure().isPathological {
            return true
        }
        return false
    }

    /// One attempt: the best time of `samples` runs of each piece of work, alternating which goes first.
    static func measure(small: HotPathWork, large: HotPathWork) -> (measurement: Measurement, checksum: Int) {
        let clock = ContinuousClock()
        var checksum = small()
        checksum &+= large()
        let start = clock.now
        checksum &+= small()
        let once = HotPathMode.seconds(clock.now - start)
        let wanted = (minimumSampleSeconds / max(once, 1e-9)).rounded(.up)
        let repeats = Int(min(Double(maximumRepeats), max(1, wanted)))
        var bestSmall = Double.infinity
        var bestLarge = Double.infinity
        for sample in 0..<samples {
            if sample.isMultiple(of: 2) {
                bestSmall = min(bestSmall, time(small, repeats: repeats, clock: clock, checksum: &checksum))
                bestLarge = min(bestLarge, time(large, repeats: repeats, clock: clock, checksum: &checksum))
            } else {
                bestLarge = min(bestLarge, time(large, repeats: repeats, clock: clock, checksum: &checksum))
                bestSmall = min(bestSmall, time(small, repeats: repeats, clock: clock, checksum: &checksum))
            }
        }
        let measurement = Measurement(smallSeconds: bestSmall, largeSeconds: bestLarge, repeats: repeats)
        return (measurement, checksum)
    }

    private static func time(_ work: HotPathWork, repeats: Int, clock: ContinuousClock,
                             checksum: inout Int) -> Double {
        let start = clock.now
        for _ in 0..<repeats {
            checksum &+= work()
        }
        return HotPathMode.seconds(clock.now - start)
    }
}

extension XCTestCase {
    /// Fails when `large`, on an input `GrowthGuard.sizeFactor` times that of `small`, grows
    /// pathologically by the rule of `GrowthGuard`. Prints every attempt's ratio.
    func assertNoPathologicalGrowth(_ label: String, small: HotPathWork, large: HotPathWork,
                                    file: StaticString = #filePath, line: UInt = #line) {
        let result = GrowthGuard.check(small: small, large: large)
        let ratios = result.attempts.map { String(format: "%.2f", $0.ratio) }.joined(separator: ", ")
        print("NEXUS-GROWTH \(label): \(GrowthGuard.sizeFactor)x input, best-time ratio \(ratios) "
            + "(limit \(GrowthGuard.maximumRatio), \(result.attempts.last?.repeats ?? 0) runs per sample)")
        XCTAssertGreaterThan(result.checksum, 0, "The timed work returned nothing", file: file, line: line)
        XCTAssertFalse(GrowthGuard.isPathological(result.attempts),
                       "\(label): \(GrowthGuard.sizeFactor)x the input took \(ratios) times as long",
                       file: file, line: line)
    }

    /// Measures one call of `work` with XCTest's clock metric over `HotPathMode.iterations`
    /// iterations and prints its nearest-rank P50 and P95. Opt-in: skipped unless NEXUS_PERF=1.
    /// `batch` calls run per iteration, for work too fast to time one call at a time. XCTest runs the
    /// block once more than the iteration count and leaves that first run out of the values it
    /// prints; the percentiles here are read from the same last `iterations` runs, timed with
    /// `ContinuousClock` inside the block, so they can differ a little from XCTest's own values.
    func measureHotPath(_ label: String, detail: String, batch: Int = 1, work: HotPathWork) throws {
        try XCTSkipUnless(HotPathMode.isEnabled, "Set \(HotPathMode.variable)=1 to run the hot-path measurements")
        let clock = ContinuousClock()
        var checksum = work()
        var samples: [Double] = []
        let options = XCTMeasureOptions()
        options.iterationCount = HotPathMode.iterations
        measure(metrics: [XCTClockMetric()], options: options) {
            let start = clock.now
            for _ in 0..<batch {
                checksum &+= work()
            }
            samples.append(HotPathMode.seconds(clock.now - start) / Double(batch))
        }
        XCTAssertGreaterThan(checksum, 0, "The measured work returned nothing")
        XCTAssertGreaterThanOrEqual(samples.count, HotPathMode.iterations)
        let measured = Array(samples.suffix(HotPathMode.iterations))
        print(HotPathReport.line(label, samples: measured, detail: detail))
    }
}

/// Deterministic inputs for the hot-path tests. Every generator returns exactly the UTF-8 bytes asked
/// for, so a measured size is the size printed, and the same text every time.
enum HotPathInputs {
    /// Technical English words. None is a keyword that `Difficulty.classify` or `Prompt.redact` looks
    /// for, and none holds "@".
    static let words = [
        "the", "cache", "index", "query", "latency", "service", "request", "would", "measure", "first",
        "because", "throughput", "database", "replica", "partition", "consistent", "hash", "queue",
        "worker", "retry", "timeout", "budget", "memory", "graph", "node", "edge", "sorted", "binary",
        "search", "window", "pointer", "stack", "heap", "array", "string", "model", "training",
        "evaluation", "drift", "monitor", "alert", "users", "traffic", "region", "failover", "and",
        "then", "with", "under", "load", "we", "can", "keep", "a", "small", "large", "every", "each",
        "step", "check", "order", "batch", "write", "read", "lock", "shard",
    ]

    /// A fixed-seed linear congruential generator of English-like technical prose.
    struct Prose {
        private var state: UInt64

        init(seed: UInt64) {
            state = seed
        }

        mutating func next(_ bound: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(bound))
        }

        /// One sentence of 6 to 16 words, capitalised, ending with ". ".
        mutating func sentence() -> String {
            let count = 6 + next(11)
            var chosen: [String] = []
            for index in 0..<count {
                let word = HotPathInputs.words[next(HotPathInputs.words.count)]
                chosen.append(index == 0 ? word.prefix(1).uppercased() + word.dropFirst() : word)
            }
            return chosen.joined(separator: " ") + ". "
        }
    }

    /// Pieces from `next` while they fit in `bytes`, then ASCII padding to exactly `bytes`.
    static func fill(bytes: Int, next: () -> String) -> String {
        var text = ""
        var size = 0
        while true {
            let piece = next()
            let pieceSize = piece.utf8.count
            guard size + pieceSize <= bytes else {
                break
            }
            text += piece
            size += pieceSize
        }
        let pad = "and then we check "
        let padding = String(repeating: pad, count: (bytes - size) / pad.utf8.count + 1)
        text += padding.prefix(bytes - size)
        return text
    }

    /// Prose only, for an answer or a typed question.
    static func prose(bytes: Int, seed: UInt64) -> String {
        var prose = Prose(seed: seed)
        return fill(bytes: bytes) {
            prose.sentence()
        }
    }

    /// Code, including non-ASCII text, as a prompt or a reference carries it.
    static let code = [
        "\nfunc fetchUserProfile(id: Int) async throws -> Profile {\n"
            + "    let row = try await database.query(\"SELECT name FROM users WHERE id = ?\", id)\n"
            + "    return Profile(row: row)\n}\n",
        "\ndef merge_sorted(left, right):\n    result = []\n    while left and right:\n"
            + "        result.append(left.pop(0) if left[0] <= right[0] else right.pop(0))\n"
            + "    return result + left + right\n",
        "\nसवाल: कैश क्या है और यह क्यों तेज़ है? 缓存一致性很重要。\n",
    ]

    /// A line with one fake secret of a kind `Prompt.redact` masks.
    static func secretLine(_ index: Int) -> String {
        switch index % 5 {
        case 0:
            return "\npassword=" + "hunter" + "\(index)x\n"
        case 1:
            return "\nexport OPENAI_KEY=" + "sk-" + "proj" + "abcdefghij\(index)\n"
        case 2:
            return "\naws key " + "AKIA" + "ABCDEFGHIJKLMNOP" + " in the log\n"
        case 3:
            return "\nmail dev\(index)" + "@" + "example.com today\n"
        default:
            return "\nAuthorization: " + "Bearer " + "abcDEF1234567890xyz\(index)\n"
        }
    }

    /// The text of what each planted secret kind leaves when it is not masked.
    static let plantedSecrets = [
        "hunter", "sk-" + "proj", "AKIA" + "ABCDEFGHIJKLMNOP", "@" + "example.com", "abcDEF1234567890xyz",
    ]

    /// A prompt field: prose, with code every eighth piece and a fake secret every eighth.
    static func prompt(bytes: Int) -> String {
        var prose = Prose(seed: 1)
        var piece = 0
        return fill(bytes: bytes) {
            piece += 1
            switch piece % 8 {
            case 0:
                return code[piece / 8 % code.count]
            case 4:
                return secretLine(piece / 8)
            default:
                return prose.sentence()
            }
        }
    }

    /// A run of base64 characters with no "@", as a screen may show: the input that once made the
    /// email pattern rescan from every position (PromptRedactionTests).
    static func addressRun(bytes: Int) -> String {
        let block = "QUJDREVGR0hJSktMTU5PUA"
        let text = String(repeating: block, count: bytes / block.utf8.count + 1)
        return String(text.prefix(bytes))
    }

    /// A transcript as `TranscriptLine` renders it: one "Source: text" line per utterance, oldest
    /// first, with a fake password every ninth line.
    static func transcript(bytes: Int) -> String {
        var prose = Prose(seed: 4)
        var line = 0
        return fill(bytes: bytes) {
            line += 1
            let speaker = line.isMultiple(of: 2) ? "System audio: " : "Microphone: "
            let secret = line.isMultiple(of: 9) ? "my password: " + "hunter" + "\(line)x " : ""
            return (line == 1 ? "" : "\n") + speaker + secret + prose.sentence() + prose.sentence()
        }
    }

    /// One transcript line with no line break and no space after its label: the input that makes
    /// `TranscriptExcerpt.newest` look for a line start through the whole window it keeps, then cut
    /// inside the line.
    static func unbrokenLine(bytes: Int) -> String {
        let label = "Microphone: "
        return label + String(repeating: "x", count: bytes - label.utf8.count)
    }

    /// Short scripts that cost differently in `TokenEstimate`: numbers, emoji, a URL, base64,
    /// identifiers, Cyrillic and Arabic.
    static let mixedScripts = [
        "Retry after 1500 ms, then 3000 ms; p99 = 412.75 ms. ",
        "🚀 deploy 🔥 hotfix ✅ ",
        "https://example.com/api/v2/users?id=42&sort=desc ",
        "QUJDREVGR0hJSktMTU5PUFFSU1RVVldYWVo= ",
        "HTTPServerConfiguration maxRetryCount MAX_BUFFER_SIZE ",
        "Привет, как дела? مرحبا بالعالم ",
    ]

    /// Text for `TokenEstimate`: prose, code and the mixed scripts.
    static func mixedText(bytes: Int) -> String {
        var prose = Prose(seed: 5)
        var piece = 0
        return fill(bytes: bytes) {
            piece += 1
            switch piece % 6 {
            case 0:
                return code[piece / 6 % code.count]
            case 3:
                return mixedScripts[piece / 6 % mixedScripts.count]
            default:
                return prose.sentence()
            }
        }
    }

    /// One run of ASCII letters with no break, alternating case: the longest run `TokenEstimate`
    /// can meet.
    static func letterRun(bytes: Int) -> String {
        String(String(repeating: "aB", count: bytes / 2 + 1).prefix(bytes))
    }

    /// A typed question that names no keyword, so `Difficulty.classify` reads every keyword.
    static let typicalQuestion = "What is the difference between a process and a thread, and when would "
        + "you use each one?"

    /// A run of whole words from `text`, at most `characters` long, from the first word that starts
    /// at or after `fraction` of the way through.
    static func quote(in text: String, from fraction: Double, characters: Int) -> String {
        let all = Array(text)
        var start = Int(Double(all.count) * fraction)
        while start < all.count && !(all[start].isLetter && (start == 0 || all[start - 1] == " ")) {
            start += 1
        }
        var end = min(all.count, start + characters)
        while end > start && end < all.count && all[end] != " " {
            end -= 1
        }
        return String(all[start..<end])
    }

    /// Advice with no score, number or hidden character, longer than an improvement may be.
    static let advice = "Name the index you would add and explain how the planner would use it, then compare "
        + "the plan and the timing before and after the change on a copy of the data. Say what you would "
        + "watch in production once it ships, how you would roll it back if writes slow down, and which "
        + "query you would check first when the cache is cold after a restart of the primary node."

    /// `advice` cut at a word to at most `characters`.
    static func improvement(characters: Int) -> String {
        quote(in: advice, from: 0, characters: characters)
    }

    /// A scoring reply of exactly `bytes` UTF-8 bytes that scores every criterion. Each evidence quote
    /// is a run of whole words from `answer`, and every character of the evidence and the improvement
    /// is written as a \u escape, so the parser reads the whole budget. Spaces before the final brace
    /// pad it to the exact size.
    static func rubricReply(bytes: Int, criteria: [RubricCriterion], answer: String) -> String {
        let empty = Array(repeating: "", count: criteria.count)
        let frame = replyBody(criteria: criteria, evidence: empty, improvements: empty, escaping: true)
        let perString = (bytes - frame.utf8.count) / (criteria.count * 2 * 6)
        let length = min(EvidenceGrounding.maximumCharacters, RubricDecoder.maximumImprovementCharacters,
                         perString)
        let evidence = criteria.indices.map { index in
            quote(in: answer, from: Double(index + 1) / Double(criteria.count + 1), characters: length)
        }
        let improvements = criteria.map { _ in
            improvement(characters: length)
        }
        let body = replyBody(criteria: criteria, evidence: evidence, improvements: improvements, escaping: true)
        return padded(body, to: bytes)
    }

    /// A reply of exactly `bytes` UTF-8 bytes whose evidence and improvement are plain prose with no
    /// escape, each as long as the size allows: the reader's plain-character path, which the escaped
    /// reply barely uses. The texts are longer than the decoder accepts, so only
    /// `RubricDecoder.readEntries` reads the reply to the end without refusing a criterion.
    static func plainReply(bytes: Int, criteria: [RubricCriterion]) -> String {
        let empty = Array(repeating: "", count: criteria.count)
        let frame = replyBody(criteria: criteria, evidence: empty, improvements: empty, escaping: false)
        let perString = (bytes - frame.utf8.count) / (criteria.count * 2)
        let evidence = criteria.indices.map { index in
            prose(bytes: perString, seed: UInt64(10 + index))
        }
        let improvements = criteria.indices.map { index in
            prose(bytes: perString, seed: UInt64(20 + index))
        }
        let body = replyBody(criteria: criteria, evidence: evidence, improvements: improvements, escaping: false)
        return padded(body, to: bytes)
    }

    /// `body`, which ends with a brace, with spaces before that brace up to exactly `bytes`.
    private static func padded(_ body: String, to bytes: Int) -> String {
        precondition(body.utf8.count <= bytes, "the reply does not fit in \(bytes) bytes")
        return String(body.dropLast()) + String(repeating: " ", count: bytes - body.utf8.count) + "}"
    }

    /// The reply's object. With `escaping`, every character of the evidence and the improvement is a
    /// \u escape; without it they are written as they are, which suits text with no quote, backslash
    /// or control character, as the prose generator writes.
    private static func replyBody(criteria: [RubricCriterion], evidence: [String],
                                  improvements: [String], escaping: Bool) -> String {
        let items = criteria.indices.map { index -> String in
            let criterion = criteria[index]
            let level = criterion.levels[criterion.levels.count - 1].id
            let evidenceText = escaping ? escaped(evidence[index]) : evidence[index]
            let improvementText = escaping ? escaped(improvements[index]) : improvements[index]
            return "    {\"id\": \"\(criterion.id)\", \"level\": \"\(level)\", "
                + "\"evidence\": \"\(evidenceText)\", "
                + "\"improvement\": \"\(improvementText)\"}"
        }
        return "{\n  \"criteria\": [\n" + items.joined(separator: ",\n") + "\n  ]\n}"
    }

    /// Every scalar as a JSON \u escape. The texts escaped here are ASCII.
    private static func escaped(_ text: String) -> String {
        text.unicodeScalars.map { String(format: "\\u%04X", $0.value) }.joined()
    }
}
