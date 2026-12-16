// Copyright (c) 2026 Vineet Bhatt
import CoreGraphics
import CoreImage
import CoreText
import CoreVideo
import ImageIO
import Vision
import XCTest
@testable import NexusCapture

final class CaptureTests: XCTestCase {
    private let unit = CGRect(x: 0, y: 0, width: 1, height: 1)

    func testPrivateFieldsAndMultilineKeysAreMasked() {
        let source = """
        A legitimate technical question
        authorization: Bearer example-value
        ada@example.org
        -----BEGIN PRIVATE KEY-----
        synthetic payload
        -----END PRIVATE KEY-----
        Normal output
        """
        let result = ScreenPrivacy.redact(source)
        XCTAssertTrue(result.contains("legitimate technical question"))
        XCTAssertTrue(result.contains("Normal output"))
        for hidden in ["example-value", "example.org", "synthetic payload", "PRIVATE KEY"] {
            XCTAssertFalse(result.contains(hidden))
        }
        let lines = source.components(separatedBy: "\n").enumerated().map { index, text in
            ScreenLine(text: text, bounds: CGRect(x: 0, y: index, width: 1, height: 1))
        }
        XCTAssertEqual(ScreenPrivacy.sensitiveBounds(in: lines).map(\.origin.y), [1, 2, 3, 4, 5])
    }

    func testProblemAndDiagnosticSignalsUseSanitizedText() {
        let source = ["def solve(numbers):", "Given an array of integers", "error: unexpected indent", "api_key: example-value"]
        let (text, summary) = ScreenStructure.describe(source.map { ScreenLine(text: $0, bounds: .zero) })
        XCTAssertTrue(summary.contains("Python"))
        XCTAssertTrue(summary.contains("Given an array"))
        XCTAssertTrue(summary.contains("unexpected indent"))
        XCTAssertFalse(text.contains("example-value"))
        XCTAssertFalse(summary.contains("example-value"))
    }

    func testSpeechGateAndQuestionBoundary() {
        var gate = SpeechGate()
        XCTAssertEqual(gate.sample(rms: 0.0001, time: 0), .idle)
        XCTAssertEqual(gate.sample(rms: 0.08, time: 0.1), .idle)
        XCTAssertEqual(gate.sample(rms: 0.06, time: 0.15), .begin)
        XCTAssertEqual(gate.sample(rms: 0.05, time: 0.5), .append)
        XCTAssertEqual(gate.sample(rms: 0.001, time: 1.0), .append)
        XCTAssertEqual(gate.sample(rms: 0.001, time: 1.6), .end)
        XCTAssertEqual(gate.sample(rms: 0.001, time: 1.7), .idle)
        let questions = ["Explain binary search", "क्या यह सही है?", "A statement."].map(SpokenQuestion.resembles)
        XCTAssertEqual(questions, [true, true, false])
    }

    func testSteadyNoiseSettlesAndSpeechReopensTheGate() {
        var gate = SpeechGate()
        var transitions: [(SpeechGate.Action, Double)] = []
        for packet in 0..<400 {
            let seconds = Double(packet) * 0.02
            // A fan with mild level variation; a louder, modulated utterance from 3 s to 4 s.
            let fan: Float = packet.isMultiple(of: 2) ? 0.026 : 0.024
            let speech: Float = packet.isMultiple(of: 2) ? 0.12 : 0.07
            let action = gate.sample(rms: (150..<200).contains(packet) ? speech : fan, time: seconds)
            if action == .begin || action == .end { transitions.append((action, seconds)) }
        }
        XCTAssertEqual(transitions.map(\.0), [.begin, .end, .begin, .end])
        guard transitions.count == 4 else { return }
        XCTAssertLessThan(transitions[1].1, 2)
        XCTAssertLessThan(transitions[2].1, 3.12)
        XCTAssertLessThan(transitions[3].1, 5.2)
    }

    func testIsolatedKeystrokesNeverStartRecognition() {
        var gate = SpeechGate()
        for packet in 0..<200 {
            let level: Float = packet.isMultiple(of: 25) ? 0.1 : 0.001
            XCTAssertEqual(gate.sample(rms: level, time: Double(packet) * 0.02), .idle)
        }
    }

    func testContinuousModulatedSpeechHonorsTheDurationLimit() {
        var gate = SpeechGate()
        var ends: [Double] = []
        for packet in 0..<2200 {
            let time = Double(packet) * 0.02
            let level: Float = packet.isMultiple(of: 2) ? 0.06 : 0.12
            if gate.sample(rms: level, time: time) == .end { ends.append(time) }
        }
        XCTAssertEqual(ends.count, 1)
        XCTAssertEqual(ends.first ?? 0, 40.04, accuracy: 0.03)
    }

    @MainActor
    func testStoppingDuringMicrophonePromptPreventsSpeechOrCapture() async {
        let asked = expectation(description: "Microphone authorization requested")
        var answer: CheckedContinuation<Bool, Never>?
        var speechRequests = 0
        let capture = CaptureController(authorization: .init(microphone: {
            await withCheckedContinuation {
                answer = $0
                asked.fulfill()
            }
        }, speech: {
            speechRequests += 1
            return false
        }))
        let start = Task { await capture.startMicrophone() }
        await fulfillment(of: [asked], timeout: 3)
        XCTAssertTrue(capture.isMicrophonePending)
        capture.stopAll()
        answer?.resume(returning: true)
        await start.value
        XCTAssertFalse(capture.isMicrophonePending)
        XCTAssertFalse(capture.isMicrophoneActive)
        XCTAssertEqual(capture.status, "Capture is off.")
        XCTAssertEqual(speechRequests, 0)
    }

    @MainActor
    func testCancellationDuringSystemAudioPromptNeverPresentsScreenPicker() async {
        let asked = expectation(description: "Speech authorization requested")
        var answer: CheckedContinuation<Bool, Never>?
        let capture = CaptureController(authorization: .init(microphone: { false }, speech: {
            await withCheckedContinuation {
                answer = $0
                asked.fulfill()
            }
        }))
        let start = Task { await capture.chooseScreen(includeSystemAudio: true) }
        await fulfillment(of: [asked], timeout: 3)
        XCTAssertTrue(capture.isScreenPending)
        start.cancel()
        answer?.resume(returning: true)
        await start.value
        XCTAssertFalse(capture.isScreenPending)
        XCTAssertFalse(capture.isScreenActive)
        XCTAssertFalse(capture.isSystemAudioActive)
    }

    func testStartsPrivateAndFreezeRequiresSelection() async {
        await MainActor.run {
            let capture = CaptureController()
            capture.freezeImage()
            XCTAssertNil(capture.frozenJPEG)
            XCTAssertFalse(capture.isMicrophoneActive)
            XCTAssertFalse(capture.isSystemAudioActive)
            XCTAssertFalse(capture.isScreenActive)
            capture.stopAll()
            XCTAssertTrue(capture.transcript.isEmpty)
        }
    }

    func testVisionReadsOnlySelectedRegionAndMasksFrozenImage() throws {
        let buffer = try syntheticFrame()
        let analyzer = ScreenFrameAnalyzer()
        let full = try XCTUnwrap(analyzer.read(buffer, region: unit, revision: 0))
        XCTAssertTrue(full.text.contains("Binary search"), full.text)
        XCTAssertTrue(full.text.contains("Hidden panel"), full.text)
        XCTAssertFalse(full.text.contains("example.org"))
        XCTAssertTrue(full.text.contains("[redacted]"))
        XCTAssertNil(try analyzer.read(buffer, region: unit, revision: 0))
        let left = CGRect(x: 0, y: 0, width: 0.5, height: 1)
        let selected = try XCTUnwrap(analyzer.read(buffer, region: left, revision: 1))
        XCTAssertTrue(selected.text.contains("Binary search"))
        XCTAssertFalse(selected.text.contains("Hidden panel"))
        let rightChanged = try syntheticFrame(rightLabel: "Panel updated")
        XCTAssertNil(try analyzer.read(rightChanged, region: left, revision: 1))
        let topHalf = CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        let verticalCheck = ScreenFrameAnalyzer()
        _ = try XCTUnwrap(verticalCheck.read(buffer, region: topHalf, revision: 2))
        // The changed label is in the top half. Hashing bottom-origin rows directly would miss it.
        XCTAssertNotNil(try verticalCheck.read(rightChanged, region: topHalf, revision: 2))
        let frozen = try XCTUnwrap(analyzer.frozenImage(revision: 1))
        XCTAssertLessThanOrEqual(frozen.count, 512_000)
        let imageSource = try XCTUnwrap(CGImageSourceCreateWithData(frozen as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imageSource, 0, nil))
        XCTAssertEqual(image.width, 480)
        XCTAssertEqual(image.height, 300)
        // A solid mask covers the email line. Text glyphs alone never fill this width.
        let strip = try XCTUnwrap(image.cropping(to: CGRect(x: 48, y: 300 - 190, width: 190, height: 2)))
        let bytes = try XCTUnwrap(strip.dataProvider?.data)
        let pixels = try XCTUnwrap(CFDataGetBytePtr(bytes))
        let components = strip.bitsPerPixel / 8
        let darkest = (0..<strip.width).filter { pixels[$0 * components] < 32 }.count
        XCTAssertGreaterThan(darkest, 180)
        XCTAssertNil(analyzer.frozenImage(revision: 2))
        analyzer.reset()
        XCTAssertNil(analyzer.frozenImage(revision: 1))
    }

    func testReadDescribesAndMasksExactlyTheRecognizedLines() throws {
        // read must report ScreenText's lines, described and redacted, and hide the lines they mark sensitive in
        // the frozen image. The fake token is assembled by concatenation so that no scanner flags this file.
        let token = "gh" + "p_" + "aB3dE5fG7hJ9kL1mN3pQ5rS7tU9vW1xY3zA5"
        let lines = ["let client = Client(region: \"eu\")", "export GITHUB_TOKEN=" + token, "print(\"done\")"]
        let buffer = try textFrame(lines, width: 1_100, height: 220)
        let analyzer = ScreenFrameAnalyzer()
        let reading = try XCTUnwrap(analyzer.read(buffer, region: unit, revision: 0))
        let recognition = try ScreenText.recognize(CIImage(cvPixelBuffer: buffer))
        let described = ScreenStructure.describe(recognition.lines)
        XCTAssertEqual(reading.text, described.0)
        XCTAssertEqual(reading.summary, described.1)
        // Pins on read's own output, independent of ScreenText: the three lines, in order.
        let rows = reading.text.components(separatedBy: "\n")
        XCTAssertEqual(rows.count, 3, "one row per drawn line")
        XCTAssertTrue(rows[0].hasPrefix("let client"), "first row: \(rows.first ?? "")")
        XCTAssertTrue(rows.count > 1 && rows[1].contains("[redacted]"), "second row is the redacted token line")
        XCTAssertTrue(rows.count > 2 && rows[2].contains("done"), "third row")
        XCTAssertTrue(reading.text.contains("[redacted]"), "the token line is redacted")
        XCTAssertFalse(reading.text.contains(token))
        let sensitive = ScreenPrivacy.sensitiveBounds(in: recognition.lines)
        XCTAssertFalse(sensitive.isEmpty)
        let frozen = try XCTUnwrap(analyzer.frozenImage(revision: 0))
        let source = try XCTUnwrap(CGImageSourceCreateWithData(frozen as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 1_100, "no downscale, so boxes map one to one")
        for box in sensitive {
            XCTAssertGreaterThan(try darkShare(of: image, middleOf: box), 0.9, "the sensitive line is masked")
        }
        let ordinary = try XCTUnwrap(recognition.lines.first { $0.text.contains("client") })
        XCTAssertFalse(sensitive.contains(ordinary.bounds))
        XCTAssertLessThan(try darkShare(of: image, middleOf: ordinary.bounds), 0.5, "an ordinary line stays visible")
    }

    func testTheTextRequestKeepsTheAppSettingsAndReportsItsRevision() throws {
        let request = ScreenText.makeRequest()
        XCTAssertEqual(request.recognitionLevel, .accurate)
        XCTAssertFalse(request.usesLanguageCorrection)
        XCTAssertTrue(request.automaticallyDetectsLanguage)
        let recognition = try ScreenText.recognize(CIImage(cvPixelBuffer: try textFrame(["queue"], width: 300,
                                                                                       height: 100)))
        XCTAssertEqual(recognition.revision, request.revision)
        XCTAssertGreaterThan(recognition.revision, 0)
        XCTAssertTrue(recognition.lines.contains { $0.text.contains("queue") })
    }

    /// Black text in Menlo 18 on white, one line per entry, in a 32BGRA buffer as ScreenCaptureKit delivers.
    private func textFrame(_ lines: [String], width: Int, height: Int) throws -> CVPixelBuffer {
        var optional: CVPixelBuffer?
        let attrs = [kCVPixelBufferCGImageCompatibilityKey: true,
                     kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary
        XCTAssertEqual(CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, attrs, &optional),
                       kCVReturnSuccess)
        let buffer = try XCTUnwrap(optional)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer {
            CVPixelBufferUnlockBaseAddress(buffer, [])
        }
        let bitmap = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let context = try XCTUnwrap(CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width,
                                              height: height, bitsPerComponent: 8,
                                              bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmap))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Menlo" as CFString, 18, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
        ]
        for (index, text) in lines.enumerated() {
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
            context.textPosition = CGPoint(x: 24, y: CGFloat(height) - 40 - CGFloat(index) * 29)
            CTLineDraw(line, context)
        }
        return buffer
    }

    /// The share of pixels with a red component below 32 in a 2-pixel strip through the middle of `box`, a
    /// normalized Vision box (bottom-left origin), inset 4 pixels at each end.
    private func darkShare(of image: CGImage, middleOf box: CGRect) throws -> Double {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        let rect = CGRect(x: box.minX * width + 4, y: (1 - box.midY) * height, width: box.width * width - 8,
                          height: 2).integral
        let crop = try XCTUnwrap(image.cropping(to: rect))
        var pixels = [UInt8](repeating: 255, count: crop.width * crop.height * 4)
        let drawn = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(data: raw.baseAddress, width: crop.width, height: crop.height,
                                          bitsPerComponent: 8, bytesPerRow: crop.width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                return false
            }
            context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
            return true
        }
        XCTAssertTrue(drawn)
        let dark = stride(from: 0, to: pixels.count, by: 4).filter { pixels[$0] < 32 }.count
        return Double(dark) / Double(crop.width * crop.height)
    }

    private func syntheticFrame(rightLabel: String = "Hidden panel") throws -> CVPixelBuffer {
        var optional: CVPixelBuffer?
        let attrs = [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary
        XCTAssertEqual(CVPixelBufferCreate(nil, 960, 300, kCVPixelFormatType_32BGRA, attrs, &optional), kCVReturnSuccess)
        let buffer = try XCTUnwrap(optional)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let bitmap = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let context = try XCTUnwrap(CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: 960, height: 300, bitsPerComponent: 8,
                                              bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmap))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 960, height: 300))
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 30, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
        ]
        for (text, x, y) in [("Binary search", 34, 240), ("ada@example.org", 34, 180), (rightLabel, 535, 230)] {
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
            context.textPosition = CGPoint(x: x, y: y)
            CTLineDraw(line, context)
        }
        return buffer
    }
}
