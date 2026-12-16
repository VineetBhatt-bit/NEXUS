// Copyright (c) 2026 Vineet Bhatt
// The redaction benchmark's OCR path (harness step 6; PROTOCOL.md, "What is measured" item 2, "OCR rendering",
// "Metrics" and "Reporting"). This is the benchmark itself, not a unit test, and nothing in it is mocked: it renders
// the development corpus of corpus version 1 with Core Text, reads each image with the app's own Vision request and
// redacts it with the app's own `ScreenStructure.describe`, through Harness/OCRReading.swift. It is opt-in:
// NEXUS_BENCH_OCR=pilot runs the pilot, NEXUS_BENCH_OCR=full the full run, and any other value or none skips both.
//
// The pilot reads a sample of the corpus (every item whose index is divisible by 40) in all eight settings, reads it a
// second time, checks the app path on a few images and probes concurrent reads. It prints timings, counts, memory and
// projections only: no outcome, tag, character error rate or alteration figure.
//
// The full run reads every item in every setting, scores, tallies and reports them, and prints one report per
// setting, a pooled block, the failure list and its runtime. Any harness error is printed as a count and fails the
// test at the end; the report still prints.
//
// Privacy: what it prints and its failure messages hold setting names, font names, the Mac model, the macOS version,
// the Vision revision, the corpus hash, IDs, categories, rows, shapes, counts and figures only. Before printing
// anything but progress counts, it checks all of that with GeneratedTextCheck against the corpus's item texts, span
// texts and runs and, as outputs, Vision's joined text J and the app's output O of every item in every setting, with
// the OCR failure list's own field rule (OCRPrivacy below). If anything is found it prints nothing and fails with
// document indices only. No image is written to disk.

import Darwin
import Foundation
import XCTest

final class OCRRunTests: XCTestCase {
    static let modeVariable = "NEXUS_BENCH_OCR"
    static let workersVariable = "NEXUS_BENCH_OCR_WORKERS"
    /// The pilot's sample: every item whose corpus index, fixture included, is divisible by this.
    static let sampleStride = 40
    /// The pilot's app-path check covers this many sampled images per setting.
    static let appPathImages = 10
    static let probeWorkerCounts = [2, 4, 6]
    static let probeSetting = OCRSetting(face: .menlo, theme: .light, scale: 1)
    static let progressInterval = 500

    private var mode: String? {
        ProcessInfo.processInfo.environment[Self.modeVariable]
    }

    // MARK: - The pilot

    func testThePilot() throws {
        guard mode == "pilot" else {
            throw XCTSkip("the OCR pilot runs only with \(Self.modeVariable)=pilot")
        }
        let clock = ContinuousClock()
        let testStart = clock.now
        guard let context = try RunContext.make() else {
            XCTFail("the development corpus is not corpus version 1; nothing is read")
            return
        }
        let corpus = context.corpus
        let sample = Array(stride(from: 0, to: corpus.items.count, by: Self.sampleStride))
        var lines = context.setupLines(label: "BENCHMARK-OCR-PILOT")
        lines.append("BENCHMARK-OCR-PILOT sample: \(sample.count) of \(corpus.items.count) items (every index "
            + "divisible by \(Self.sampleStride)), read sequentially in each setting")
        var revisions = Set<Int>()
        var outputs: [[String]] = []
        var projectedSeconds = 0.0
        var probeImages: [OCRImage?] = []
        var probeFirstReads: [OCRRead?] = []
        var probeColdRead = 0.0
        for setting in OCRSetting.all {
            let pilot = PilotSetting(setting: setting, sample: sample, context: context, clock: clock)
            revisions.formUnion(pilot.revisions)
            outputs.append(pilot.firstReads.map { $0?.reference ?? "" })
            outputs.append(pilot.firstReads.map { $0?.output ?? "" })
            projectedSeconds += pilot.secondsPerItem * Double(corpus.items.count)
            lines.append(pilot.summary)
            if setting == Self.probeSetting {
                probeImages = pilot.images
                probeFirstReads = pilot.firstReads
                probeColdRead = pilot.readSeconds.reduce(0, +)
            }
            print("BENCHMARK-OCR-PROGRESS pilot \(setting.name) done")
            fflush(stdout)
        }
        let probe = Probe(images: probeImages, firstReads: probeFirstReads, clock: clock)
        revisions.formUnion(probe.revisions)
        lines += probe.lines(setting: Self.probeSetting, coldRead: probeColdRead)
        let full = "full run of \(corpus.items.count) items x \(OCRSetting.all.count) settings"
        var projection = "BENCHMARK-OCR-PILOT projection: \(full), sequential " + Self.hours(projectedSeconds)
        if let best = probe.fastestIdentical, best.wall > 0, probe.warmSequential > 0 {
            // The baseline is the warm sequential pass timed just before the worker probes, not the first, cold one.
            let speedup = probe.warmSequential / best.wall
            projection += "; with \(best.workers) workers " + Self.hours(projectedSeconds / speedup)
                + " (read speedup \(String(format: "%.2f", speedup)) over the warm sequential pass on "
                + "\(Self.probeSetting.name), assumed for render and read alike; scoring not included)"
        } else {
            projection += "; no worker count gave results all identical to the sequential reads"
        }
        lines.append(projection)
        lines.append("BENCHMARK-OCR-PILOT Vision revisions seen: "
            + revisions.sorted().map(String.init).joined(separator: ", "))
        let sampled = sample.map { corpus.items[$0] }
        let check = OCRPrivacy.check(
            documents: [lines.joined(separator: "\n")],
            settings: OCRSetting.all.count,
            items: sampled,
            templates: context.development.templates,
            outputs: outputs
        )
        guard check.findings.isEmpty else {
            XCTFail("the pilot's output holds generated text; nothing was printed:\n"
                + check.findings.joined(separator: "\n"))
            return
        }
        // As in the full run: the OCR rule's controls must pass before anything is printed.
        let controlFailures = OCRPrivacy.controls(corpus: corpus, templates: context.development.templates)
        guard controlFailures.isEmpty else {
            XCTFail("the privacy check's controls failed; nothing was printed:\n"
                + controlFailures.joined(separator: "\n"))
            return
        }
        lines.append(check.summary)
        lines.append("BENCHMARK-RUNTIME pilot total \(Self.formatted(Self.seconds(clock.now - testStart))) s")
        for line in lines {
            print(line)
        }
        fflush(stdout)
        XCTAssertEqual(revisions.count, 1, "the reads did not all use one Vision request revision")
    }

    // MARK: - The full run

    func testTheFullRun() throws {
        guard mode == "full" else {
            throw XCTSkip("the OCR run runs only with \(Self.modeVariable)=full")
        }
        let clock = ContinuousClock()
        let testStart = clock.now
        let workers: Int
        if let value = ProcessInfo.processInfo.environment[Self.workersVariable] {
            guard let parsed = Int(value), parsed >= 1 else {
                XCTFail("\(Self.workersVariable) must be a positive whole number")
                return
            }
            workers = parsed
        } else {
            workers = 1
        }
        guard let context = try RunContext.make() else {
            XCTFail("the development corpus is not corpus version 1; nothing is read")
            return
        }
        let corpus = context.corpus
        var scoredBySetting: [[OCRScoredItem]] = []
        var tallies: [OCRSettingTally] = []
        var outputs: [[String]] = []
        var revisions = Set<Int>()
        var runtime = [
            "BENCHMARK-RUNTIME corpus generation \(Self.formatted(context.development.seconds)) s, "
                + "\(corpus.items.count) items (fixture included)"
        ]
        var errorLines: [String] = []
        var harnessErrors = 0
        for setting in OCRSetting.all {
            let readStart = clock.now
            let passes = Self.readSetting(setting, context: context, workers: workers, clock: clock)
            let scoringStart = clock.now
            var scored: [OCRScoredItem] = []
            var references = [String](repeating: "", count: corpus.items.count)
            var redacted = [String](repeating: "", count: corpus.items.count)
            var renderErrors = 0
            var readErrors = 0
            var overLimit = 0
            for (index, pass) in passes.enumerated() {
                guard let read = pass.read, let image = pass.image else {
                    if pass.failure == .render {
                        renderErrors += 1
                    } else {
                        readErrors += 1
                    }
                    continue
                }
                revisions.insert(read.revision)
                // Kept for the privacy check even when the item is not scored.
                references[index] = read.reference
                redacted[index] = read.output
                guard !OCRScoring.exceedsDescribeLimit(reference: read.reference, output: read.output) else {
                    overLimit += 1
                    continue
                }
                scored.append(OCRScoring.score(
                    corpus.items[index],
                    index: index,
                    observations: read.observations,
                    reference: read.reference,
                    output: read.output,
                    bands: image.bands,
                    downscaled: image.downscaled,
                    effectiveScale: image.effectiveScale
                ))
            }
            let errors = renderErrors + readErrors + overLimit
            harnessErrors += errors
            tallies.append(OCRTally.make(scored, harnessErrors: errors))
            scoredBySetting.append(scored)
            outputs.append(references)
            outputs.append(redacted)
            let end = clock.now
            let render = passes.map(\.renderSeconds).reduce(0, +)
            let read = passes.map(\.readSeconds).reduce(0, +)
            let wall = Self.formatted(Self.seconds(scoringStart - readStart))
            runtime.append("BENCHMARK-RUNTIME \(setting.name) wall \(wall) s (workers \(workers)); render "
                + "\(Self.formatted(render)) s and read \(Self.formatted(read)) s summed over items; scoring "
                + "\(Self.formatted(Self.seconds(end - scoringStart))) s; "
                + "\(corpus.items.count) items, \(errors) harness errors")
            errorLines.append("BENCHMARK-OCR-HARNESS-ERRORS \(setting.name) render \(renderErrors) read \(readErrors) "
                + "reference or output at describe's \(OCRScoring.describeLimit)-character limit \(overLimit)")
        }
        guard revisions.count == 1, let revision = revisions.first else {
            XCTFail("the reads did not all use one Vision request revision (revisions seen: "
                + revisions.sorted().map(String.init).joined(separator: ", ") + "); results are not pooled")
            return
        }
        let reportStart = clock.now
        let setup = context.setup(revision: revision)
        var documents: [String] = []
        for (setting, tally) in zip(OCRSetting.all, tallies) {
            let report = OCRReport.markdown(setting: setting, tally: tally, setup: setup)
            documents.append("BENCHMARK-OCR-REPORT-BEGIN \(setting.name)\n" + report
                + "BENCHMARK-OCR-REPORT-END \(setting.name)")
        }
        let pooled = OCRReport.pooledMarkdown(settings: OCRSetting.all, tallies: tallies, setup: setup)
        documents.append("BENCHMARK-OCR-POOLED-BEGIN\n" + pooled + "BENCHMARK-OCR-POOLED-END")
        let failures = OCRReport.failureLines(scoredBySetting, templates: context.development.templates)
        documents.append((["BENCHMARK-OCR-FAILURES-BEGIN"] + failures + ["BENCHMARK-OCR-FAILURES-END"])
            .joined(separator: "\n"))
        let checkStart = clock.now
        runtime.append("BENCHMARK-RUNTIME reports, pooled block and failure list "
            + "\(Self.formatted(Self.seconds(checkStart - reportStart))) s")
        documents.append((runtime + errorLines).joined(separator: "\n"))
        let check = OCRPrivacy.check(
            documents: documents,
            settings: OCRSetting.all.count,
            items: corpus.items,
            templates: context.development.templates,
            outputs: outputs
        )
        guard check.findings.isEmpty else {
            XCTFail("the run's output holds generated text; nothing was printed:\n"
                + check.findings.joined(separator: "\n"))
            return
        }
        let controlStart = clock.now
        let controlFailures = OCRPrivacy.controls(corpus: corpus, templates: context.development.templates)
        guard controlFailures.isEmpty else {
            XCTFail("the privacy check's controls failed; nothing was printed:\n"
                + controlFailures.joined(separator: "\n"))
            return
        }
        // These lines hold fixed words and numbers only; they are added after the check.
        runtime.append("BENCHMARK-RUNTIME privacy check \(Self.formatted(Self.seconds(controlStart - checkStart))) s, "
            + "its controls \(Self.formatted(Self.seconds(clock.now - controlStart))) s")
        for document in documents.dropLast() {
            print(document)
        }
        print(runtime.joined(separator: "\n"))
        print(errorLines.joined(separator: "\n"))
        print(check.summary)
        print("BENCHMARK-RUNTIME test total \(Self.formatted(Self.seconds(clock.now - testStart))) s")
        fflush(stdout)
        XCTAssertEqual(harnessErrors, 0, "the OCR run had harness errors; their counts are printed")
    }

    // MARK: - Reading

    /// Why an item has no read.
    enum Failure: Equatable {
        case render
        case read
    }

    /// One item rendered and read once in one setting, timed. A failure is counted, never described.
    struct ItemPass {
        var image: ImageInfo?
        var buffer: OCRImage?
        var read: OCRRead?
        var renderSeconds = 0.0
        var readSeconds = 0.0
        var failure: Failure?
    }

    /// An image's figures without its pixels.
    struct ImageInfo {
        let bands: [RowBand]
        let downscaled: Bool
        let effectiveScale: Double
    }

    static func pass(
        _ text: String,
        setting: OCRSetting,
        fonts: OCRFonts,
        clock: ContinuousClock,
        keepImage: Bool
    ) -> ItemPass {
        autoreleasepool {
            var pass = ItemPass()
            let renderStart = clock.now
            let image: OCRImage
            do {
                image = try OCRRenderer.render(text, setting: setting, fonts: fonts)
            } catch {
                pass.renderSeconds = seconds(clock.now - renderStart)
                pass.failure = .render
                return pass
            }
            let readStart = clock.now
            pass.renderSeconds = seconds(readStart - renderStart)
            pass.image = ImageInfo(
                bands: image.bands,
                downscaled: image.downscaled,
                effectiveScale: image.effectiveScale
            )
            if keepImage {
                pass.buffer = image
            }
            do {
                pass.read = try OCRReading.read(image.buffer)
            } catch {
                pass.failure = .read
            }
            pass.readSeconds = seconds(clock.now - readStart)
            return pass
        }
    }

    /// Every corpus item in one setting, over `workers` workers; results are stored by index, so their order never
    /// depends on scheduling.
    private static func readSetting(
        _ setting: OCRSetting,
        context: RunContext,
        workers: Int,
        clock: ContinuousClock
    ) -> [ItemPass] {
        let items = context.corpus.items
        let fonts = context.fonts
        var passes = [ItemPass](repeating: ItemPass(), count: items.count)
        let progress = Progress(name: setting.name, total: items.count)
        passes.withUnsafeMutableBufferPointer { buffer in
            let base = buffer
            DispatchQueue.concurrentPerform(iterations: workers) { worker in
                var index = worker
                while index < items.count {
                    let text = items[index].corpusItem.text
                    base[index] = pass(text, setting: setting, fonts: fonts, clock: clock, keepImage: false)
                    progress.advance()
                    index += workers
                }
            }
        }
        return passes
    }

    // MARK: - Formatting

    static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }

    static func formatted(_ seconds: Double) -> String {
        String(format: "%.2f", seconds)
    }

    static func milliseconds(_ seconds: Double?) -> String {
        seconds.map { String(format: "%.1f", $0 * 1_000) } ?? "-"
    }

    static func hours(_ seconds: Double) -> String {
        String(format: "%.2f h", seconds / 3_600)
    }

    static func macModel() -> String {
        var size = 0
        guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 else {
            return "unknown"
        }
        var bytes = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.model", &bytes, &size, nil, 0) == 0 else {
            return "unknown"
        }
        return String(cString: bytes)
    }

    static func peakResidentMegabytes() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return Double(usage.ru_maxrss) / 1_048_576
    }
}

/// What both runs share: the development corpus of corpus version 1, the fonts and the machine.
private struct RunContext {
    let development: DevelopmentCorpus
    let corpus: HarnessCorpus
    let fonts: OCRFonts
    let macModel: String
    let systemVersion: String

    /// Nil when the development corpus is not corpus version 1; throws when Menlo is not Menlo-Regular, before any
    /// read.
    static func make() throws -> RunContext? {
        let development = try DevelopmentCorpus.shared.get()
        guard let corpus = development.corpus, development.hash == BenchmarkRunTests.versionOneHash else {
            return nil
        }
        let fonts = try OCRFonts.make()
        return RunContext(
            development: development,
            corpus: corpus,
            fonts: fonts,
            macModel: OCRRunTests.macModel(),
            systemVersion: ProcessInfo.processInfo.operatingSystemVersionString
        )
    }

    func setup(revision: Int) -> OCRRunSetup {
        OCRRunSetup(
            macModel: macModel,
            systemVersion: systemVersion,
            corpusHash: corpus.hash,
            revision: revision,
            fonts: fonts
        )
    }

    func setupLines(label: String) -> [String] {
        let menlo = fonts.menlo
        let system = fonts.system
        return [
            "\(label) corpus hash \(corpus.hash), corpus version \(BenchmarkRunTests.corpusVersion)",
            "\(label) Mac model \(macModel); macOS \(systemVersion)",
            "\(label) fonts: menlo PostScript \(OCRFonts.postScriptName(menlo)), family \(OCRFonts.familyName(menlo)); "
                + "system PostScript \(OCRFonts.postScriptName(system)), family \(OCRFonts.familyName(system))"
        ]
    }
}

/// Progress counts for one setting, with the process's peak resident memory, printed every `progressInterval` items
/// and at the end. Workers call `advance` concurrently; the lock guards the count.
private final class Progress {
    private let lock = NSLock()
    private var done = 0
    private let name: String
    private let total: Int

    init(name: String, total: Int) {
        self.name = name
        self.total = total
    }

    func advance() {
        lock.lock()
        done += 1
        let current = done
        lock.unlock()
        if current % OCRRunTests.progressInterval == 0 || current == total {
            let peak = Int(OCRRunTests.peakResidentMegabytes().rounded())
            print("BENCHMARK-OCR-PROGRESS \(name) \(current)/\(total), peak RSS \(peak) MB")
            fflush(stdout)
        }
    }
}

/// One setting of the pilot: the sample rendered and read in order, read a second time, and the app path checked on
/// the first images.
private struct PilotSetting {
    let images: [OCRImage?]
    let firstReads: [OCRRead?]
    let readSeconds: [Double]
    let revisions: Set<Int>
    let summary: String
    /// Mean render and read time per successful item.
    let secondsPerItem: Double

    init(setting: OCRSetting, sample: [Int], context: RunContext, clock: ContinuousClock) {
        var images: [OCRImage?] = []
        var firstReads: [OCRRead?] = []
        var renderSeconds: [Double] = []
        var readSeconds: [Double] = []
        var revisions = Set<Int>()
        var errors = 0
        var overLimit = 0
        var downscaled = 0
        for index in sample {
            let text = context.corpus.items[index].corpusItem.text
            let pass = OCRRunTests.pass(text, setting: setting, fonts: context.fonts, clock: clock, keepImage: true)
            renderSeconds.append(pass.renderSeconds)
            if pass.failure != .render {
                readSeconds.append(pass.readSeconds)
            }
            if pass.failure != nil {
                errors += 1
            }
            if pass.image?.downscaled == true {
                downscaled += 1
            }
            if let read = pass.read {
                revisions.insert(read.revision)
                // A harness error as in the full run (OCRScoring.exceedsDescribeLimit).
                if OCRScoring.exceedsDescribeLimit(reference: read.reference, output: read.output) {
                    errors += 1
                    overLimit += 1
                }
            }
            images.append(pass.buffer)
            firstReads.append(pass.read)
        }
        var identical = 0
        var repeated = 0
        for (image, first) in zip(images, firstReads) {
            guard let image, let first else {
                continue
            }
            repeated += 1
            if let second = try? OCRReading.read(image.buffer) {
                revisions.insert(second.revision)
                if first.isIdentical(to: second) {
                    identical += 1
                }
            }
        }
        var equal = 0
        var different = 0
        var none = 0
        var checked = 0
        for (image, first) in zip(images, firstReads) where checked < OCRRunTests.appPathImages {
            guard let image, let first else {
                continue
            }
            checked += 1
            do {
                if let text = try OCRReading.appPathText(image.buffer) {
                    if text.utf8.elementsEqual(first.output.utf8) {
                        equal += 1
                    } else {
                        different += 1
                    }
                } else {
                    none += 1
                }
            } catch {
                none += 1
            }
        }
        let read = readSeconds
        let render = renderSeconds
        let succeeded = firstReads.compactMap { $0 }.count
        let total = render.reduce(0, +) + read.reduce(0, +)
        self.images = images
        self.firstReads = firstReads
        self.readSeconds = read
        self.revisions = revisions
        secondsPerItem = succeeded == 0 ? 0 : total / Double(succeeded)
        let ms = OCRRunTests.milliseconds
        summary = "BENCHMARK-OCR-PILOT \(setting.name): images \(sample.count), downscaled \(downscaled), "
            + "harness errors \(errors) (reference over describe's limit \(overLimit)); render ms median "
            + "\(ms(Stats.median(render))), p90 \(ms(Stats.nearestRankPercentile(render, 90))); read ms median "
            + "\(ms(Stats.median(read))), p90 \(ms(Stats.nearestRankPercentile(read, 90))), max \(ms(read.max())); "
            + "identical repeats \(identical)/\(repeated); app path equal \(equal), different \(different), "
            + "no result or error \(none) (of \(checked)); peak RSS "
            + "\(String(format: "%.0f", OCRRunTests.peakResidentMegabytes())) MB"
    }
}

/// The concurrency probe: the probe setting's sample read once more sequentially, warm, and then over 2, 4 and 6
/// workers, each read its own request. The warm sequential pass runs immediately before the worker runs and is the
/// speedup's baseline; the first, cold pass of the setting is printed beside it.
private struct Probe {
    struct Run {
        let workers: Int
        let wall: Double
        let identical: Int
    }

    let runs: [Run]
    let compared: Int
    let revisions: Set<Int>
    /// The warm sequential pass: its wall time and its reads identical to the first ones.
    let warmSequential: Double
    let warmIdentical: Int

    init(images: [OCRImage?], firstReads: [OCRRead?], clock: ContinuousClock) {
        var runs: [Run] = []
        var revisions = Set<Int>()
        let count = images.count
        var warmReads = [OCRRead?](repeating: nil, count: count)
        let warmStart = clock.now
        for index in 0..<count {
            if let image = images[index] {
                warmReads[index] = try? OCRReading.read(image.buffer)
            }
        }
        warmSequential = OCRRunTests.seconds(clock.now - warmStart)
        var warmIdentical = 0
        for (read, first) in zip(warmReads, firstReads) {
            guard let read, let first else {
                continue
            }
            revisions.insert(read.revision)
            if first.isIdentical(to: read) {
                warmIdentical += 1
            }
        }
        self.warmIdentical = warmIdentical
        for workers in OCRRunTests.probeWorkerCounts {
            var reads = [OCRRead?](repeating: nil, count: count)
            let start = clock.now
            reads.withUnsafeMutableBufferPointer { buffer in
                let base = buffer
                DispatchQueue.concurrentPerform(iterations: workers) { worker in
                    var index = worker
                    while index < count {
                        if let image = images[index] {
                            base[index] = try? OCRReading.read(image.buffer)
                        }
                        index += workers
                    }
                }
            }
            let wall = OCRRunTests.seconds(clock.now - start)
            var identical = 0
            for (read, first) in zip(reads, firstReads) {
                guard let read, let first else {
                    continue
                }
                revisions.insert(read.revision)
                if first.isIdentical(to: read) {
                    identical += 1
                }
            }
            runs.append(Run(workers: workers, wall: wall, identical: identical))
        }
        self.runs = runs
        compared = firstReads.compactMap { $0 }.count
        self.revisions = revisions
    }

    /// The fastest worker count whose reads were all identical to the sequential ones.
    var fastestIdentical: Run? {
        runs.filter { $0.identical == compared && compared > 0 }.min { $0.wall < $1.wall }
    }

    func lines(setting: OCRSetting, coldRead: Double) -> [String] {
        var parts = [
            "sequential read, first (cold) pass \(OCRRunTests.formatted(coldRead)) s",
            "sequential read, warm pass just before the workers \(OCRRunTests.formatted(warmSequential)) s, "
                + "identical \(warmIdentical)/\(compared)"
        ]
        for run in runs {
            parts.append("\(run.workers) workers \(OCRRunTests.formatted(run.wall)) s, identical "
                + "\(run.identical)/\(compared)")
        }
        return ["BENCHMARK-OCR-PILOT probe \(setting.name): " + parts.joined(separator: "; ")]
    }
}

// MARK: - The privacy check's OCR field rule

/// The OCR failure list's field rule for the privacy check (spec section 5). GeneratedTextCheck's PrintedFields knows
/// the step-5 span line, whose last field is `<masked>/<partly>/<exposed>`, and cannot read an OCR line, whose last
/// fields are one count field per setting; teaching it would change BenchmarkRunTests.swift, which step 6 may not.
/// So this rule presents each OCR failure line to the unchanged check as two lines:
/// - `<category> <row|-> <template ID> <shape> 0/0/0`, a step-5 span line with the same scalars up to the shape's
///   end, so an occurrence inside the template-ID or shape field is public exactly as on a step-5 line;
/// - ` <s1> ... <sK>`, the count fields with their leading space, checked as any text.
///
/// The one adjacency this loses is an occurrence that crosses from the line's head into its count fields; those are
/// found here directly, on the printed text, and every one is a finding, template text or not, which is stricter than
/// the step-5 rule. Lines that are not OCR failure lines pass through unchanged.
enum OCRPrivacy {
    struct Result {
        let findings: [String]
        let summary: String
        let printedFieldMatches: Int
        let ocrLines: Int
    }

    private static let rows: Set<String> = [TemplateRow.bare.rawValue, TemplateRow.assigned.rawValue, "-"]

    /// Checks `documents` as GeneratedTextCheck.run does, with the OCR field rule for lines of `settings` count
    /// fields.
    static func check(
        documents: [String],
        settings: Int,
        items: [HarnessCorpus.Item],
        templates: [Template],
        outputs: [[String]]
    ) -> Result {
        var presented: [String] = []
        var boundaries: [[Int]] = []
        for document in documents {
            let split = splitOCRLines(document, settings: settings)
            presented.append(split.document)
            boundaries.append(split.boundaries)
        }
        let check = GeneratedTextCheck.run(documents: presented, items: items, templates: templates, outputs: outputs)
        var findings = check.findings
        let ocrLines = boundaries.map(\.count).reduce(0, +)
        var crossings = 0
        if ocrLines > 0 {
            for (index, document) in documents.enumerated() where !boundaries[index].isEmpty {
                let found = crossingFindings(document, boundaries[index], items: items, outputs: outputs)
                crossings += found.count
                findings += found.map { "document \(index) holds the \($0) across a failure line's shape and counts" }
            }
        }
        let summary = check.summary + "; OCR failure lines read with the OCR field rule \(ocrLines), crossing "
            + "findings \(crossings)"
        return Result(
            findings: findings,
            summary: summary,
            printedFieldMatches: check.printedFieldMatches,
            ocrLines: ocrLines
        )
    }

    /// The document with each OCR failure line presented as its two lines, and the scalar offset, in the original
    /// document, of the space before each such line's first count field.
    static func splitOCRLines(_ document: String, settings: Int) -> (document: String, boundaries: [Int]) {
        var lines: [String] = []
        var boundaries: [Int] = []
        var offset = 0
        for line in document.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false) {
            let scalars = Array(line)
            if let head = headLength(scalars, settings: settings) {
                boundaries.append(offset + head)
                lines.append(String(String.UnicodeScalarView(scalars[..<head])) + " 0/0/0")
                lines.append(String(String.UnicodeScalarView(scalars[head...])))
            } else {
                lines.append(String(String.UnicodeScalarView(scalars)))
            }
            offset += scalars.count + 1
        }
        return (lines.joined(separator: "\n"), boundaries)
    }

    /// For an OCR failure line, the length of its head: the scalars before the space that precedes its first count
    /// field. A line is one when it has at least four fields before `settings` count fields, and its second field
    /// is a row or `-`.
    private static func headLength(_ line: [Unicode.Scalar], settings: Int) -> Int? {
        let pieces = line.split(separator: " ", omittingEmptySubsequences: false)
        let fields = pieces.map { String(String.UnicodeScalarView($0)) }
        guard settings >= 1, fields.count >= 4 + settings, rows.contains(fields[1]) else {
            return nil
        }
        let countFields = fields.suffix(settings)
        guard countFields.allSatisfy(isCountField) else {
            return nil
        }
        let head = fields.prefix(fields.count - settings)
        return head.map { $0.unicodeScalars.count }.reduce(0, +) + head.count - 1
    }

    /// `<a>/<b>/<c>|<d>|<e>`, each a whole number or `-`.
    static func isCountField(_ field: String) -> Bool {
        let parts = field.split(separator: "|", omittingEmptySubsequences: false)
        guard parts.count == 3 else {
            return false
        }
        let outcomes = parts[0].split(separator: "/", omittingEmptySubsequences: false)
        guard outcomes.count == 3 else {
            return false
        }
        return (outcomes + [parts[1], parts[2]]).allSatisfy(isCount)
    }

    private static func isCount(_ part: Substring) -> Bool {
        part == "-" || (!part.isEmpty && part.unicodeScalars.allSatisfy { (0x30...0x39).contains($0.value) })
    }

    /// Every item text, span text, run of 8 scalars of a span, and output of 8 or more scalars that occurs in the
    /// document over a boundary, that is covering the scalar before it and the space at it. Each such occurrence
    /// holds an 8-scalar window that also covers both, so only windows starting within 7 scalars before a boundary
    /// are looked up, then the whole text is compared there.
    private static func crossingFindings(
        _ document: String,
        _ boundaries: [Int],
        items: [HarnessCorpus.Item],
        outputs: [[String]]
    ) -> [String] {
        let length = GeneratedTextCheck.length
        let scalars = document.unicodeScalars.map(\.value)
        var starts: [UInt64: [Int]] = [:]
        for boundary in boundaries {
            for start in max(0, boundary - length + 1)..<boundary where start + length <= scalars.count {
                starts[GeneratedTextCheck.hash(scalars[start..<start + length]), default: []].append(start)
            }
        }
        var found: [String] = []
        func search(_ needle: [UInt32], _ what: String) {
            guard needle.count >= length else {
                return
            }
            for offset in 0...(needle.count - length) {
                guard let windowStarts = starts[GeneratedTextCheck.hash(needle[offset..<offset + length])] else {
                    continue
                }
                for start in windowStarts {
                    let first = start - offset
                    guard first >= 0, first + needle.count <= scalars.count else {
                        continue
                    }
                    if scalars[first..<first + needle.count].elementsEqual(needle) {
                        found.append(what)
                        return
                    }
                }
            }
        }
        for (index, entry) in items.enumerated() {
            let item = entry.corpusItem
            let text = item.text.unicodeScalars.map(\.value)
            search(text, "item text of corpus item \(index)")
            for span in item.spans {
                let spanScalars = Array(text[span.start..<span.end])
                search(spanScalars, "span text of corpus item \(index)")
                guard spanScalars.count > length else {
                    continue
                }
                for start in 0...(spanScalars.count - length) {
                    search(Array(spanScalars[start..<start + length]), "run of a span of corpus item \(index)")
                }
            }
        }
        for (path, pathOutputs) in outputs.enumerated() {
            for (index, output) in pathOutputs.enumerated() {
                search(output.unicodeScalars.map(\.value), "output on path \(path) of corpus item \(index)")
            }
        }
        return found
    }

    // MARK: - Controls

    /// The controls of the OCR rule on the run's corpus and templates, on documents that are never printed. Each
    /// returns a failure message, holding no text, when the check does not behave as it must; none means all passed.
    /// 1. A token item's whole text, and its span's text without its first scalar, are found.
    /// 2. A W-drawn span's text is found printed on its own and inside a made-up template ID of an OCR line, and is
    ///    public inside the real template-ID field of an OCR line.
    /// 3. A template's shape is public inside the shape field of an OCR line and found anywhere else, and a text that
    ///    crosses from the shape into the count fields is found.
    static func controls(corpus: HarnessCorpus, templates: [Template]) -> [String] {
        var failures: [String] = []
        failures += tokenControl(corpus: corpus, templates: templates)
        failures += wordControl(corpus: corpus, templates: templates)
        failures += shapeControl(templates: templates)
        return failures
    }

    /// Count fields for a control line, one per setting.
    static func controlCounts(_ settings: Int) -> String {
        [String](repeating: "1/0/0|0|-", count: settings).joined(separator: " ")
    }

    private static func tokenControl(corpus: HarnessCorpus, templates: [Template]) -> [String] {
        let length = GeneratedTextCheck.length
        let found = corpus.items.firstIndex { entry in
            let item = entry.corpusItem
            return item.category.hasPrefix("TOK-") && item.spans.contains { $0.end - $0.start > length }
        }
        guard let index = found,
              let span = corpus.items[index].corpusItem.spans.first(where: { $0.end - $0.start > length }) else {
            return ["control 1: no token item with a span longer than \(length) scalars"]
        }
        let item = corpus.items[index].corpusItem
        let scalars = Array(item.text.unicodeScalars)
        let shortened = String(String.UnicodeScalarView(scalars[(span.start + 1)..<span.end]))
        let result = check(documents: [item.text, shortened], settings: 8, items: [corpus.items[index]],
                           templates: templates, outputs: [])
        var failures: [String] = []
        if !result.findings.contains("document 0 holds the item text of corpus item 0") {
            failures.append("control 1: an item's text is not found")
        }
        if !result.findings.contains("document 1 holds the run of a span of corpus item 0") {
            failures.append("control 1: part of a span is not found")
        }
        return failures
    }

    private static func wordControl(corpus: HarnessCorpus, templates: [Template]) -> [String] {
        let length = GeneratedTextCheck.length
        var templateByID: [ScalarString: Template] = [:]
        var templateByWindow: [[UInt32]: Template] = [:]
        for template in templates {
            templateByID[ScalarString(template.id)] = template
            let id = template.id.unicodeScalars.map(\.value)
            guard id.count >= length else {
                continue
            }
            for start in 0...(id.count - length) where templateByWindow[Array(id[start..<start + length])] == nil {
                templateByWindow[Array(id[start..<start + length])] = template
            }
        }
        let categories: Set<ScalarString> = ["ASSIGN-STRONG-WORD", "GAP-WEAK-PLAINWORD"]
        var found: (index: Int, span: GeneratedSpan, holder: Template)?
        search: for (index, entry) in corpus.items.enumerated() {
            guard categories.contains(ScalarString(entry.corpusItem.category)),
                  let template = templateByID[ScalarString(entry.templateID)] else {
                continue
            }
            let templateSpans = template.item.spans
            let scalars = entry.corpusItem.text.unicodeScalars.map(\.value)
            for (spanIndex, span) in entry.corpusItem.spans.enumerated() {
                guard spanIndex < templateSpans.count, isOneWord(templateSpans[spanIndex]),
                      span.end - span.start >= length else {
                    continue
                }
                for start in span.start...(span.end - length) {
                    if let holder = templateByWindow[Array(scalars[start..<start + length])] {
                        found = (index, span, holder)
                        break search
                    }
                }
            }
        }
        guard let (index, span, holder) = found else {
            return ["control 2: no W-drawn span has a run inside a template ID"]
        }
        let item = corpus.items[index].corpusItem
        let scalars = Array(item.text.unicodeScalars)
        let word = String(String.UnicodeScalarView(scalars[span.start..<span.end]))
        let counts = controlCounts(8)
        let madeUpLine = item.category + " - " + item.category + "/control-" + word + " - " + counts
        let fieldLine = holder.category + " - " + holder.id + " - " + counts
        let result = check(documents: ["control " + word, madeUpLine, fieldLine], settings: 8,
                           items: [corpus.items[index]], templates: templates, outputs: [])
        var failures: [String] = []
        if !result.findings.contains("document 0 holds the span text of corpus item 0") {
            failures.append("control 2: a W value printed on its own is not found")
        }
        if !result.findings.contains("document 1 holds the span text of corpus item 0") {
            failures.append("control 2: a W value inside a made-up template ID of an OCR line is not found")
        }
        if result.findings.contains(where: { $0.hasPrefix("document 2 ") }) {
            failures.append("control 2: a run inside the template-ID field of an OCR line is not public")
        }
        let fieldOnly = check(documents: [fieldLine], settings: 8, items: [corpus.items[index]],
                              templates: templates, outputs: [])
        if !(fieldOnly.findings.isEmpty && fieldOnly.printedFieldMatches > 0 && fieldOnly.ocrLines == 1) {
            failures.append("control 2: the template-ID field of an OCR line is not matched and counted as public")
        }
        return failures
    }

    /// True for a span that is one W placeholder and nothing else.
    private static func isOneWord(_ span: ItemSpan) -> Bool {
        guard span.segments.count == 1, case .value(let placeholder) = span.segments[0] else {
            return false
        }
        guard case .characters(.word, _, _) = placeholder.valueClass else {
            return false
        }
        return true
    }

    /// A made-up item whose text is a template's shape stands for generated text printed in a shape field. Its
    /// template ID names no template, so no piece of it is public as template text.
    private static func shapeControl(templates: [Template]) -> [String] {
        let length = GeneratedTextCheck.length
        var chosen: (template: Template, shape: String)?
        search: for template in templates {
            for span in template.item.spans {
                let shape = Shape.of(span)
                if shape.unicodeScalars.count >= length + 4 && !shape.unicodeScalars.contains(" ") {
                    chosen = (template, shape)
                    break search
                }
            }
        }
        guard let (template, shape) = chosen else {
            return ["control 3: no template has a shape of \(length + 4) scalars or more without a space"]
        }
        let counts = controlCounts(8)
        let row = template.row?.rawValue ?? "-"
        let line = template.category + " " + row + " " + template.id + " " + shape + " " + counts
        let shapeScalars = Array(shape.unicodeScalars)
        let tail = String(String.UnicodeScalarView(shapeScalars.suffix(4)))
        let crossing = tail + " " + String(counts.unicodeScalars.prefix(4))
        let items = [controlItem(shape, number: 1), controlItem(crossing, number: 2)]
        let result = check(documents: ["control " + shape, line], settings: 8, items: items,
                           templates: templates, outputs: [])
        var failures: [String] = []
        if !result.findings.contains("document 0 holds the item text of corpus item 0") {
            failures.append("control 3: a shape printed outside a shape field is not found")
        }
        if result.findings.contains("document 1 holds the item text of corpus item 0") {
            failures.append("control 3: a shape inside the shape field of an OCR line is not public")
        }
        let crossingFinding = "document 1 holds the item text of corpus item 1 across a failure line's shape and counts"
        if !result.findings.contains(crossingFinding) {
            failures.append("control 3: a text crossing from the shape into the count fields is not found")
        }
        let fieldOnly = check(documents: [line], settings: 8, items: [items[0]], templates: templates, outputs: [])
        if !(fieldOnly.findings.isEmpty && fieldOnly.printedFieldMatches > 0 && fieldOnly.ocrLines == 1) {
            failures.append("control 3: the shape field of an OCR line is not matched and counted as public")
        }
        return failures
    }

    private static func controlItem(_ text: String, number: Int) -> HarnessCorpus.Item {
        let item = CorpusItem(id: "OCR-CONTROL#\(number)", category: "ORD-ID", row: nil, text: text, spans: [])
        return HarnessCorpus.Item(corpusItem: item, templateID: "OCR-CONTROL", unitKey: [])
    }
}
