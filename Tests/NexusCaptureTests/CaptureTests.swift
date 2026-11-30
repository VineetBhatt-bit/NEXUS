// Copyright (c) 2026 Vineet Bhatt
import CoreGraphics
import CoreText
import CoreVideo
import ImageIO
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

    func testSpeechGateAndQuestionBoundary() async {
        var gate = SpeechGate()
        XCTAssertEqual(gate.sample(rms: 0.0001, time: 0), .idle)
        XCTAssertEqual(gate.sample(rms: 0.08, time: 0.1), .idle)
        XCTAssertEqual(gate.sample(rms: 0.06, time: 0.15), .begin)
        XCTAssertEqual(gate.sample(rms: 0.05, time: 0.5), .append)
        XCTAssertEqual(gate.sample(rms: 0.001, time: 1.0), .append)
        XCTAssertEqual(gate.sample(rms: 0.001, time: 1.6), .end)
        XCTAssertEqual(gate.sample(rms: 0.001, time: 1.7), .idle)
        let questions = await MainActor.run {
            [CaptureController.resemblesQuestion("Explain binary search"), CaptureController.resemblesQuestion("क्या यह सही है?"), CaptureController.resemblesQuestion("A statement.")]
        }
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
