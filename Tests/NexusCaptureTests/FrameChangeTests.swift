// Copyright (c) 2026 Vineet Bhatt
//
// The change measure screen analysis uses to pace OCR (`FrameSignature`, `FrameChange`). Real tests of pure
// logic: every frame is built in the test, as raw BGRA bytes or as a 32BGRA pixel buffer drawn with Core
// Graphics and Core Text, and nothing is faked. No screen is captured, so whether these thresholds suit real
// ScreenCaptureKit frames (meeting video, compression noise) stays unchecked (docs/CAPTURE.md).
import CoreGraphics
import CoreText
import CoreVideo
import XCTest
@testable import NexusCapture

final class FrameChangeTests: XCTestCase {
    // MARK: Signature

    func testAGrayPixelKeepsItsValueAndColoursUseRec601Weights() {
        let cases: [((UInt8, UInt8, UInt8), UInt8)] = [
            ((200, 200, 200), 200),
            ((255, 255, 255), 255),
            ((0, 0, 0), 0),
            ((255, 0, 0), 76),
            ((0, 255, 0), 149),
            ((0, 0, 255), 28),
        ]
        for ((red, green, blue), luminance) in cases {
            var pixels = PacingTestPixels(width: 8, height: 8)
            pixels.fill(red: red, green: green, blue: blue)
            let signature = pixels.signature()
            XCTAssertEqual(signature.columns, 2)
            XCTAssertEqual(signature.rows, 2)
            XCTAssertEqual(signature.cells, [UInt8](repeating: luminance, count: 4), "\(red), \(green), \(blue)")
        }
    }

    func testACellIsTheRoundedMeanOfItsPixelsAndEdgeCellsCoverWhatIsLeft() {
        // 10 × 6 pixels: 3 cells across (4, 4 and 2 pixels) and 2 down (4 and 2 pixels).
        var pixels = PacingTestPixels(width: 10, height: 6)
        pixels.fill(gray: 255)
        // Half of the top-left cell black: 8 × 255 / 16 = 127.5, rounded to 128.
        pixels.fill(gray: 0, x: 0, y: 0, width: 4, height: 2)
        // One pixel of the top-middle cell at 239: (15 × 255 + 239) / 16 = 254.
        pixels.fill(gray: 239, x: 5, y: 1, width: 1, height: 1)
        // The bottom-right cell is 2 × 2 pixels.
        pixels.fill(gray: 100, x: 8, y: 4, width: 2, height: 2)
        pixels.fill(gray: 0, x: 8, y: 0, width: 2, height: 4)
        let signature = pixels.signature()
        XCTAssertEqual(signature.columns, 3)
        XCTAssertEqual(signature.rows, 2)
        XCTAssertEqual(signature.cells, [128, 254, 0, 255, 255, 100])
    }

    func testBytesPastTheRegionInEachRowAreIgnored() {
        var pixels = PacingTestPixels(width: 6, height: 5, padding: 24, paddingValue: 0)
        pixels.fill(gray: 255)
        XCTAssertEqual(pixels.signature().cells, [UInt8](repeating: 255, count: 4))
    }

    func testACropIsTakenFromTheRowsAVisionRectangleNames() throws {
        // Pixel buffers start at the top row; Vision rectangles start at the bottom left.
        let buffer = try pixelBuffer(width: 64, height: 64) { context in
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            // Core Graphics also starts at the bottom left: this is the top half.
            context.fill(CGRect(x: 0, y: 32, width: 64, height: 32))
            context.setFillColor(CGColor(gray: 0.5, alpha: 1))
            context.fill(CGRect(x: 48, y: 0, width: 16, height: 16))
        }
        let top = try XCTUnwrap(FrameSignature(pixelBuffer: buffer, crop: CGRect(x: 0, y: 32, width: 64, height: 32)))
        XCTAssertEqual(top.columns, 16)
        XCTAssertEqual(top.rows, 8)
        XCTAssertTrue(top.cells.allSatisfy { $0 == 0 }, "the top half is black")
        let bottomLeft = try XCTUnwrap(FrameSignature(pixelBuffer: buffer,
                                                      crop: CGRect(x: 0, y: 0, width: 32, height: 32)))
        XCTAssertTrue(bottomLeft.cells.allSatisfy { $0 == 255 }, "the bottom left is white")
        let corner = try XCTUnwrap(FrameSignature(pixelBuffer: buffer,
                                                  crop: CGRect(x: 48, y: 0, width: 16, height: 16)))
        XCTAssertEqual(Set(corner.cells).count, 1, "the bottom-right corner is one shade of gray")
        // Middle gray in the generic gray space, whatever value device RGB gives it: neither black nor white.
        XCTAssertTrue((64...192).contains(corner.cells[0]), "\(corner.cells[0])")
    }

    func testOtherFormatsAndCropsOutsideTheBufferGiveNoSignature() throws {
        let buffer = try pixelBuffer(width: 16, height: 16) { _ in }
        XCTAssertNotNil(FrameSignature(pixelBuffer: buffer, crop: CGRect(x: 0, y: 0, width: 16, height: 16)))
        XCTAssertNil(FrameSignature(pixelBuffer: buffer, crop: CGRect(x: 0, y: 0, width: 17, height: 16)))
        XCTAssertNil(FrameSignature(pixelBuffer: buffer, crop: CGRect(x: 0, y: 1, width: 16, height: 16)))
        XCTAssertNil(FrameSignature(pixelBuffer: buffer, crop: CGRect(x: -1, y: 0, width: 4, height: 4)))
        XCTAssertNil(FrameSignature(pixelBuffer: buffer, crop: CGRect(x: 0, y: 0, width: 0, height: 4)))
        var optional: CVPixelBuffer?
        XCTAssertEqual(CVPixelBufferCreate(nil, 16, 16, kCVPixelFormatType_32ARGB, nil, &optional), kCVReturnSuccess)
        let argb = try XCTUnwrap(optional)
        XCTAssertNil(FrameSignature(pixelBuffer: argb, crop: CGRect(x: 0, y: 0, width: 16, height: 16)))
    }

    // MARK: Change

    func testIdenticalFramesChangeNoTile() throws {
        var pixels = PacingTestPixels(width: 64, height: 64)
        pixels.fill(gray: 90)
        let change = try XCTUnwrap(FrameChange(from: pixels.signature(), to: pixels.signature()))
        XCTAssertEqual(change.changedTiles, 0)
        XCTAssertEqual(change.tileCount, 16)
        XCTAssertFalse(change.isLarge)
    }

    func testAMoveOfTenOrLessChangesNoTileAndElevenChangesEveryTile() throws {
        let cases: [(UInt8, Int)] = [(100, 0), (110, 0), (90, 0), (111, 16), (89, 16), (255, 16)]
        var reference = PacingTestPixels(width: 64, height: 64)
        reference.fill(gray: 100)
        for (gray, expected) in cases {
            var current = PacingTestPixels(width: 64, height: 64)
            current.fill(gray: gray)
            let change = try XCTUnwrap(FrameChange(from: reference.signature(), to: current.signature()))
            XCTAssertEqual(change.changedTiles, expected, "100 to \(gray)")
        }
    }

    func testPixelNoiseThatAveragesOutChangesNoTile() throws {
        // Every pixel moves by up to 12 levels, as compression noise might; the cell means move far less.
        var reference = PacingTestPixels(width: 256, height: 160)
        reference.fill(gray: 128)
        var noisy = reference
        var generator = PacingTestRandom(seed: 7)
        for y in 0..<noisy.height {
            for x in 0..<noisy.width {
                let value = UInt8(128 + Int(generator.next() % 25) - 12)
                noisy.fill(gray: value, x: x, y: y, width: 1, height: 1)
            }
        }
        XCTAssertNotEqual(reference.signature(), noisy.signature(), "the noise does move some cell means")
        let change = try XCTUnwrap(FrameChange(from: reference.signature(), to: noisy.signature()))
        XCTAssertEqual(change.changedTiles, 0)
    }

    func testTheGridHasAtMost32TilesASideEachOfAtLeastFourCells() throws {
        let cases: [(Int, Int)] = [(0, 1), (3, 1), (4, 1), (7, 1), (8, 2), (16, 4), (127, 31), (128, 32), (640, 32)]
        for (cells, tiles) in cases {
            XCTAssertEqual(FrameChange.tiles(cells: cells), tiles, "\(cells) cells")
        }
        // 1,280 × 720 pixels: 320 × 180 cells, 32 × 32 tiles.
        let wide = PacingTestPixels(width: 1_280, height: 720).signature()
        XCTAssertEqual(try XCTUnwrap(FrameChange(from: wide, to: wide)).tileCount, 1_024)
        // 40 × 24 pixels: 10 × 6 cells, 2 × 1 tiles.
        let small = PacingTestPixels(width: 40, height: 24).signature()
        XCTAssertEqual(try XCTUnwrap(FrameChange(from: small, to: small)).tileCount, 2)
    }

    func testAChangedCellMarksTheTileThatHoldsIt() throws {
        // 40 × 24 pixels: 10 cells across in 2 tiles, cells 0 to 4 in the first and 5 to 9 in the second.
        var reference = PacingTestPixels(width: 40, height: 24)
        reference.fill(gray: 255)
        let cases: [(x: Int, cellsWide: Int, tiles: Int)] = [
            (0, 1, 1), (16, 1, 1), (16, 2, 2), (20, 2, 1), (36, 1, 1), (0, 10, 2),
        ]
        for (x, cellsWide, tiles) in cases {
            var current = reference
            current.fill(gray: 0, x: x, y: 20, width: cellsWide * 4, height: 4)
            let change = try XCTUnwrap(FrameChange(from: reference.signature(), to: current.signature()))
            XCTAssertEqual(change.changedTiles, tiles, "cells from x = \(x), \(cellsWide) wide")
        }
    }

    func testAChangedRowMarksTheTileRowThatHoldsIt() throws {
        // 24 × 40 pixels: 6 × 10 cells, 1 tile across and 2 down, rows 0 to 4 in the first and 5 to 9 in
        // the second.
        var reference = PacingTestPixels(width: 24, height: 40)
        reference.fill(gray: 255)
        let cases: [(y: Int, cellsHigh: Int, tiles: Int)] = [(0, 1, 1), (16, 1, 1), (16, 2, 2), (20, 2, 1), (36, 1, 1)]
        for (y, cellsHigh, tiles) in cases {
            var current = reference
            current.fill(gray: 0, x: 20, y: y, width: 4, height: cellsHigh * 4)
            let change = try XCTUnwrap(FrameChange(from: reference.signature(), to: current.signature()))
            XCTAssertEqual(change.tileCount, 2)
            XCTAssertEqual(change.changedTiles, tiles, "cells from y = \(y), \(cellsHigh) high")
        }
        // 48 × 48 pixels: 12 × 12 cells in 3 × 3 tiles. The four corner cells are in four corner tiles.
        var square = PacingTestPixels(width: 48, height: 48)
        square.fill(gray: 0)
        var corners = square
        for (x, y) in [(0, 0), (44, 0), (0, 44), (44, 44)] {
            corners.fill(gray: 255, x: x, y: y, width: 4, height: 4)
        }
        let change = try XCTUnwrap(FrameChange(from: square.signature(), to: corners.signature()))
        XCTAssertEqual(change.tileCount, 9)
        XCTAssertEqual(change.changedTiles, 4)
        // The middle cell of each side, and the centre, are in the five other tiles.
        var middles = square
        for (x, y) in [(20, 0), (0, 20), (20, 20), (44, 20), (20, 44)] {
            middles.fill(gray: 255, x: x, y: y, width: 4, height: 4)
        }
        XCTAssertEqual(try XCTUnwrap(FrameChange(from: corners.signature(), to: middles.signature())).changedTiles, 9)
    }

    func testALargeChangeIsHalfAPercentOfTilesAndAtLeastOne() {
        let cases: [(Int, Int)] = [(1, 1), (2, 1), (16, 1), (200, 1), (201, 2), (800, 4), (1_000, 5), (1_024, 6)]
        for (tiles, threshold) in cases {
            XCTAssertEqual(FrameChange.largeThreshold(tiles: tiles), threshold, "\(tiles) tiles")
        }
        // In a grid of 2 tiles, one changed tile is large; nothing changed is not.
        var reference = PacingTestPixels(width: 40, height: 24)
        reference.fill(gray: 255)
        var current = reference
        current.fill(gray: 0, x: 0, y: 0, width: 4, height: 4)
        XCTAssertTrue(try XCTUnwrap(FrameChange(from: reference.signature(), to: current.signature())).isLarge)
        XCTAssertFalse(try XCTUnwrap(FrameChange(from: reference.signature(), to: reference.signature())).isLarge)
    }

    func testFramesOfDifferentSizesAreNotCompared() {
        let reference = PacingTestPixels(width: 40, height: 24).signature()
        XCTAssertNil(FrameChange(from: reference, to: PacingTestPixels(width: 44, height: 24).signature()))
        XCTAssertNil(FrameChange(from: reference, to: PacingTestPixels(width: 40, height: 28).signature()))
    }

    // MARK: Drawn text

    func testACaretOrOneCharacterIsASmallChangeAndALineOfCodeIsALargeOne() throws {
        // A 1,280 × 720 region: 1,024 tiles, so a large change is 6 tiles or more.
        let code = ["func search(_ values: [Int], for target: Int) -> Int? {",
                    "    var low = 0",
                    "    var high = values.count - 1",
                    "    // constraint: n <= 100000"]
        let reference = try codeSignature(code, width: 1_280, height: 720)
        let caret = try codeSignature(code, width: 1_280, height: 720,
                                      marks: [CGRect(x: 420, y: 300, width: 2, height: 16)])
        var digit = code
        digit[3] = "    // constraint: n <= 900000"
        let oneCharacter = try codeSignature(digit, width: 1_280, height: 720)
        let newLine = try codeSignature(code + ["    while low <= high { let middle = (low + high) / 2"],
                                        width: 1_280, height: 720)
        let caretChange = try XCTUnwrap(FrameChange(from: reference, to: caret))
        XCTAssertGreaterThanOrEqual(caretChange.changedTiles, 1)
        XCTAssertFalse(caretChange.isLarge, "\(caretChange.changedTiles) tiles")
        let characterChange = try XCTUnwrap(FrameChange(from: reference, to: oneCharacter))
        XCTAssertGreaterThanOrEqual(characterChange.changedTiles, 1)
        XCTAssertFalse(characterChange.isLarge, "\(characterChange.changedTiles) tiles")
        let lineChange = try XCTUnwrap(FrameChange(from: reference, to: newLine))
        XCTAssertTrue(lineChange.isLarge, "\(lineChange.changedTiles) tiles")
    }

    func testALineOfCodeIsALargeChangeAcrossAWholeRetinaDisplay() throws {
        // The longest frame ScreenCaptureKit is asked for, with text at twice the point size.
        let code = ["def two_sum(nums, target):", "    seen = {}"]
        let reference = try codeSignature(code, width: 2_560, height: 1_440, fontSize: 26)
        let newLine = try codeSignature(code + ["    for index, value in enumerate(nums):"], width: 2_560,
                                        height: 1_440, fontSize: 26)
        let change = try XCTUnwrap(FrameChange(from: reference, to: newLine))
        XCTAssertEqual(change.tileCount, 1_024)
        XCTAssertTrue(change.isLarge, "\(change.changedTiles) tiles")
    }

    func testGlyphsWithAboutTheSameInkStillChangeATile() throws {
        // Box averages over a whole tile would miss these; 4-pixel cells see the strokes move.
        let pairs = [("12:34:56", "12:34:59"), ("modern", "modem"), ("value", "valve"), ("a", "e")]
        for (before, after) in pairs {
            let reference = try codeSignature([before], width: 400, height: 120)
            let current = try codeSignature([after], width: 400, height: 120)
            let change = try XCTUnwrap(FrameChange(from: reference, to: current))
            XCTAssertGreaterThanOrEqual(change.changedTiles, 1, "\(before) to \(after)")
        }
    }

    // MARK: Helpers

    /// Black Menlo text on white, one line per entry from the top left, with black `marks` (Core Graphics
    /// rectangles, origin at the bottom left), read as a signature of the whole buffer.
    private func codeSignature(_ lines: [String], width: Int, height: Int, fontSize: CGFloat = 13,
                               marks: [CGRect] = []) throws -> FrameSignature {
        let buffer = try pixelBuffer(width: width, height: height) { context in
            let attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String):
                    CTFontCreateWithName("Menlo" as CFString, fontSize, nil),
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
            ]
            for (index, text) in lines.enumerated() {
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
                let baseline = CGFloat(height) - 2 * fontSize - CGFloat(index) * fontSize * 1.6
                context.textPosition = CGPoint(x: 24, y: baseline)
                CTLineDraw(line, context)
            }
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            for mark in marks {
                context.fill(mark)
            }
        }
        return try XCTUnwrap(FrameSignature(pixelBuffer: buffer, crop: CGRect(x: 0, y: 0, width: width,
                                                                               height: height)))
    }

    /// A white 32BGRA buffer, as ScreenCaptureKit delivers, after `draw` has drawn on it.
    private func pixelBuffer(width: Int, height: Int, draw: (CGContext) -> Void) throws -> CVPixelBuffer {
        var optional: CVPixelBuffer?
        let attributes = [kCVPixelBufferCGImageCompatibilityKey: true,
                          kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary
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
        draw(context)
        return buffer
    }
}

/// Packed BGRA pixels in memory, top row first, with optional bytes past the region in each row.
struct PacingTestPixels {
    let width: Int
    let height: Int
    let bytesPerRow: Int
    private(set) var bytes: [UInt8]

    init(width: Int, height: Int, padding: Int = 0, paddingValue: UInt8 = 255) {
        self.width = width
        self.height = height
        bytesPerRow = width * 4 + padding
        bytes = [UInt8](repeating: paddingValue, count: bytesPerRow * height)
    }

    mutating func fill(red: UInt8, green: UInt8, blue: UInt8) {
        fill(red: red, green: green, blue: blue, x: 0, y: 0, width: width, height: height)
    }

    mutating func fill(gray: UInt8) {
        fill(red: gray, green: gray, blue: gray, x: 0, y: 0, width: width, height: height)
    }

    /// Fills a rectangle whose origin `x`, `y` is its top-left pixel.
    mutating func fill(gray: UInt8, x: Int, y: Int, width: Int, height: Int) {
        fill(red: gray, green: gray, blue: gray, x: x, y: y, width: width, height: height)
    }

    mutating func fill(red: UInt8, green: UInt8, blue: UInt8, x: Int, y: Int, width: Int, height: Int) {
        for row in y..<(y + height) {
            for column in x..<(x + width) {
                let offset = row * bytesPerRow + column * 4
                bytes[offset] = blue
                bytes[offset + 1] = green
                bytes[offset + 2] = red
                bytes[offset + 3] = 255
            }
        }
    }

    func signature() -> FrameSignature {
        bytes.withUnsafeBytes { raw in
            FrameSignature(bgra: raw.baseAddress!, bytesPerRow: bytesPerRow, width: width, height: height)
        }
    }
}

/// A small deterministic generator (SplitMix64), so a test's noise is the same on every run.
struct PacingTestRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
