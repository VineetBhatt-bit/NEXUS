// Copyright (c) 2026 Vineet Bhatt
//
// Paced reading in `ScreenFrameAnalyzer.read`: a frame of the same region that differs from the frame read last
// is read only when `OCRPacing` allows, judged by `FrameChange`. Real tests: Vision reads 32BGRA frames drawn in
// the test, and the times are passed explicitly, so nothing is faked and nothing waits. No screen is captured:
// how often a real ScreenCaptureKit stream sends frames, and whether these thresholds save OCR runs on a real
// share, stay unchecked (docs/CAPTURE.md).
import CoreGraphics
import CoreText
import CoreVideo
import ImageIO
import XCTest
@testable import NexusCapture

final class PacedScreenReadingTests: XCTestCase {
    private let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
    /// A text caret, from the top left: 2 tiles of the 800 in a 640 × 400 frame, a small change.
    private let caret = CGRect(x: 301, y: 200, width: 2, height: 20)

    func testAPacedReaderHoldsBackASmallChangeAndReadsALargeOneAtTheChosenRate() throws {
        let analyzer = ScreenFrameAnalyzer()
        analyzer.pace(at: .twoPerSecond)
        let plain = try frame(["Binary search"])
        let withCaret = try frame(["Binary search"], marks: [caret])
        let longer = try frame(["Binary search", "Merge sort", "Quick select"])
        XCTAssertNotNil(try analyzer.read(plain, region: unit, revision: 0, at: 100), "the first frame is read")
        XCTAssertNil(analyzer.recheckAt)
        XCTAssertNil(try analyzer.read(withCaret, region: unit, revision: 0, at: 100.1), "too soon after a read")
        XCTAssertEqual(analyzer.recheckAt, 100.5, "due at the chosen rate")
        XCTAssertNotNil(try analyzer.read(withCaret, region: unit, revision: 0, at: 100.5), "read when due")
        XCTAssertNil(analyzer.recheckAt)
        // The caret goes again: the next small change waits twice as long.
        XCTAssertNil(try analyzer.read(plain, region: unit, revision: 0, at: 100.6))
        XCTAssertEqual(analyzer.recheckAt, 101.5)
        // Two new lines are a large change, due at the chosen rate again.
        XCTAssertNil(try analyzer.read(longer, region: unit, revision: 0, at: 100.7))
        XCTAssertEqual(analyzer.recheckAt, 101)
        let reading = try XCTUnwrap(analyzer.read(longer, region: unit, revision: 0, at: 101))
        XCTAssertTrue(reading.text.contains("Merge sort"), reading.text)
        XCTAssertNil(try analyzer.read(longer, region: unit, revision: 0, at: 101.1), "an identical frame")
        XCTAssertNil(analyzer.recheckAt, "nothing waits")
    }

    func testAFrozenImageShowsTheFrameReadLastNotAHeldBackOne() throws {
        let analyzer = ScreenFrameAnalyzer()
        analyzer.pace(at: .twoPerSecond)
        let square = CGRect(x: 500, y: 300, width: 12, height: 12)
        let middle = CGPoint(x: square.midX, y: square.midY)
        let plain = try frame(["Binary search"])
        let marked = try frame(["Binary search"], marks: [square])
        XCTAssertNotNil(try analyzer.read(plain, region: unit, revision: 0, at: 10))
        XCTAssertNil(try analyzer.read(marked, region: unit, revision: 0, at: 10.1))
        // Unread pixels may hold text the masks do not cover, so the still keeps the frame read last.
        XCTAssertGreaterThan(try brightness(of: analyzer.frozenImage(revision: 0), at: middle), 200)
        XCTAssertNotNil(try analyzer.read(marked, region: unit, revision: 0, at: 10.5))
        XCTAssertLessThan(try brightness(of: analyzer.frozenImage(revision: 0), at: middle), 60)
    }

    /// Review fix (2026-12-30): while a change was held back, the frozen still kept a lazy view of the
    /// pool buffer of the frame read last, pinning it for up to 4 s, and drew whatever that buffer held
    /// when the still was made. Here the test reuses the read frame's buffer, as ScreenCaptureKit reuses
    /// a returned one: the still must keep the pixels that were read.
    func testAHeldBackChangeLeavesTheFrozenImageIndependentOfThePoolBuffer() throws {
        let analyzer = ScreenFrameAnalyzer()
        analyzer.pace(at: .twoPerSecond)
        let square = CGRect(x: 500, y: 300, width: 12, height: 12)
        let middle = CGPoint(x: square.midX, y: square.midY)
        let plain = try frame(["Binary search"], onIOSurface: true)
        let withCaret = try frame(["Binary search"], marks: [caret], onIOSurface: true)
        XCTAssertNotNil(try analyzer.read(plain, region: unit, revision: 0, at: 10))
        XCTAssertNil(try analyzer.read(withCaret, region: unit, revision: 0, at: 10.1), "held back")
        try paint(plain, square)
        XCTAssertGreaterThan(try brightness(of: analyzer.frozenImage(revision: 0), at: middle), 200,
                             "The still drew the reused buffer, not the frame that was read")
    }

    func testANewRegionIsReadAtOnceAndThenPaced() throws {
        let analyzer = ScreenFrameAnalyzer()
        analyzer.pace(at: .twoPerSecond)
        let plain = try frame(["Binary search"])
        let withCaret = try frame(["Binary search"], marks: [caret])
        let left = CGRect(x: 0, y: 0, width: 0.5, height: 1)
        XCTAssertNotNil(try analyzer.read(plain, region: unit, revision: 0, at: 5))
        XCTAssertNotNil(try analyzer.read(plain, region: left, revision: 1, at: 5.25), "a new region is read at once")
        XCTAssertNil(try analyzer.read(withCaret, region: left, revision: 1, at: 5.5), "the caret is in the left half")
        XCTAssertEqual(analyzer.recheckAt, 5.75)
        analyzer.reset()
        XCTAssertNil(analyzer.recheckAt, "a reset forgets a held-back change")
    }

    func testAFrameOfTheSameRegionAfterAResetStillWaitsForTheChosenRate() throws {
        // The capture channel resets the analyzer after a failed read and when the shared content is
        // unavailable. The user chose no new region, so the next read still keeps to the chosen rate.
        let analyzer = ScreenFrameAnalyzer()
        analyzer.pace(at: .twoPerSecond)
        let plain = try frame(["Binary search"])
        let withCaret = try frame(["Binary search"], marks: [caret])
        XCTAssertNotNil(try analyzer.read(plain, region: unit, revision: 3, at: 20))
        analyzer.reset()
        XCTAssertNil(try analyzer.read(withCaret, region: unit, revision: 3, at: 20.1), "too soon after a read")
        // Nothing is left to compare with, so the frame counts as a large change: due at the chosen rate.
        XCTAssertEqual(analyzer.recheckAt, 20.5)
        XCTAssertNil(analyzer.frozenImage(revision: 3), "a reset leaves nothing to freeze")
        XCTAssertNotNil(try analyzer.read(withCaret, region: unit, revision: 3, at: 20.5))
        XCTAssertNotNil(analyzer.frozenImage(revision: 3))
        // A region the user chooses is still read at once.
        analyzer.reset()
        XCTAssertNotNil(try analyzer.read(plain, region: unit, revision: 4, at: 20.6))
    }

    func testAFailedReadCountsSoItsRetryWaitsForTheChosenRate() throws {
        // Vision refuses an image 2 pixels high, as a thin selected strip gives it. Before pacing, the channel
        // retried every frame after a failure; now a retry keeps to the chosen rate.
        let analyzer = ScreenFrameAnalyzer()
        analyzer.pace(at: .twoPerSecond)
        var optional: CVPixelBuffer?
        XCTAssertEqual(CVPixelBufferCreate(nil, 64, 2, kCVPixelFormatType_32BGRA, nil, &optional), kCVReturnSuccess)
        let strip = try XCTUnwrap(optional)
        XCTAssertThrowsError(try analyzer.read(strip, region: unit, revision: 0, at: 30))
        // The channel resets the analyzer after a failure, as here.
        analyzer.reset()
        XCTAssertNil(try analyzer.read(strip, region: unit, revision: 0, at: 30.1), "the retry waits")
        XCTAssertEqual(analyzer.recheckAt, 30.5)
        analyzer.reset()
        XCTAssertThrowsError(try analyzer.read(strip, region: unit, revision: 0, at: 30.5), "and runs when due")
    }

    func testAChosenSlowerRateHoldsAChangeLonger() throws {
        let analyzer = ScreenFrameAnalyzer()
        analyzer.pace(at: .twoPerSecond)
        let plain = try frame(["Binary search"])
        let longer = try frame(["Binary search", "Merge sort", "Quick select"])
        XCTAssertNotNil(try analyzer.read(plain, region: unit, revision: 0, at: 0))
        analyzer.pace(at: .onePerTwoSeconds)
        XCTAssertNil(try analyzer.read(longer, region: unit, revision: 0, at: 1))
        XCTAssertEqual(analyzer.recheckAt, 2)
        XCTAssertNotNil(try analyzer.read(longer, region: unit, revision: 0, at: 2))
    }

    func testWithoutPacingEveryChangedFrameIsReadAtOnce() throws {
        // As in the benchmark and the other capture tests, which never call `pace(at:)`.
        let analyzer = ScreenFrameAnalyzer()
        let plain = try frame(["Binary search"])
        let withCaret = try frame(["Binary search"], marks: [caret])
        XCTAssertNotNil(try analyzer.read(plain, region: unit, revision: 0, at: 0))
        XCTAssertNotNil(try analyzer.read(withCaret, region: unit, revision: 0, at: 0.01))
        XCTAssertNil(analyzer.recheckAt)
        XCTAssertNil(try analyzer.read(withCaret, region: unit, revision: 0, at: 0.02), "an identical frame")
    }

    // MARK: Helpers

    /// Black Menlo 18 text on a white 640 × 400 32BGRA frame, as ScreenCaptureKit delivers, one line per entry
    /// from the top left, with black `marks` given from the top left. `onIOSurface` backs it with an
    /// IOSurface, as ScreenCaptureKit's pool buffers are.
    private func frame(_ lines: [String], marks: [CGRect] = [], onIOSurface: Bool = false) throws -> CVPixelBuffer {
        let width = 640
        let height = 400
        var optional: CVPixelBuffer?
        var options: [CFString: Any] = [kCVPixelBufferCGImageCompatibilityKey: true,
                                        kCVPixelBufferCGBitmapContextCompatibilityKey: true]
        if onIOSurface {
            options[kCVPixelBufferIOSurfacePropertiesKey] = [CFString: Any]()
        }
        let attributes = options as CFDictionary
        XCTAssertEqual(CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, attributes, &optional),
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
        let font: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Menlo" as CFString, 18, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
        ]
        for (index, text) in lines.enumerated() {
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: font))
            context.textPosition = CGPoint(x: 24, y: CGFloat(height) - 40 - CGFloat(index) * 29)
            CTLineDraw(line, context)
        }
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        for mark in marks {
            // Core Graphics starts at the bottom left.
            context.fill(CGRect(x: mark.minX, y: CGFloat(height) - mark.maxY, width: mark.width, height: mark.height))
        }
        return buffer
    }

    /// Paints `rect`, given from the top left, black in a 32BGRA `buffer` drawn by `frame`.
    private func paint(_ buffer: CVPixelBuffer, _ rect: CGRect) throws {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer {
            CVPixelBufferUnlockBaseAddress(buffer, [])
        }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        for row in Int(rect.minY)..<Int(rect.maxY) {
            for column in Int(rect.minX)..<Int(rect.maxX) {
                let pixel = base + row * stride + column * 4
                pixel[0] = 0
                pixel[1] = 0
                pixel[2] = 0
                pixel[3] = 255
            }
        }
    }

    /// The red component, 0 to 255, of the pixel at `point`, from the top left, of a JPEG.
    private func brightness(of jpeg: Data?, at point: CGPoint) throws -> UInt8 {
        let data = try XCTUnwrap(jpeg, "a frozen image")
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let drawn = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(data: raw.baseAddress, width: image.width, height: image.height,
                                          bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                return false
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        XCTAssertTrue(drawn)
        // A bitmap context's first row in memory is the top of the image.
        return pixels[(Int(point.y) * image.width + Int(point.x)) * 4]
    }
}
