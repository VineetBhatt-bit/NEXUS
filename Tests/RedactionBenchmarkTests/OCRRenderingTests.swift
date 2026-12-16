// Copyright (c) 2026 Vineet Bhatt
// Tests of the OCR path's renderer (harness step 6; spec section 1; PROTOCOL.md, "OCR rendering"). Real Core Text and
// Core Graphics, no Vision and no redaction module: each test renders a fixed ordinary line and checks the bitmap's
// size, margins, rows and downscale against the font's own metrics, which the test reads independently.

import CoreText
import CoreVideo
import Foundation
import XCTest

final class OCRRenderingTests: XCTestCase {
    private func fonts() throws -> OCRFonts {
        try OCRFonts.make()
    }

    private func setting(_ face: OCRFontFace, _ theme: OCRTheme, _ scale: Int) -> OCRSetting {
        OCRSetting(face: face, theme: theme, scale: scale)
    }

    /// The typographic width and image-bounds maxX of one line in the font, read independently of the renderer.
    private func advance(_ text: String, _ font: CTFont) -> (width: CGFloat, imageMaxX: CGFloat) {
        let attributes: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        return (width, CTLineGetImageBounds(line, nil).maxX)
    }

    /// ceil(ascent + descent) + ceil(leading) of the font.
    private func pitch(_ font: CTFont) -> Int {
        let height = (CTFontGetAscent(font) + CTFontGetDescent(font)).rounded(.up)
        return Int(height + CTFontGetLeading(font).rounded(.up))
    }

    /// The buffer's pixels as BGRA byte quadruples, row 0 at the top as the buffer stores it.
    private func pixels(_ buffer: CVPixelBuffer) -> [[[UInt8]]] {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer {
            CVPixelBufferUnlockBaseAddress(buffer, .readOnly)
        }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else {
            return []
        }
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        return (0..<CVPixelBufferGetHeight(buffer)).map { y in
            (0..<CVPixelBufferGetWidth(buffer)).map { x in
                let offset = y * stride + x * 4
                return [bytes[offset], bytes[offset + 1], bytes[offset + 2], bytes[offset + 3]]
            }
        }
    }

    // MARK: - Settings and fonts

    func testTheEightSettingsComeInTheSpecsOrder() {
        XCTAssertEqual(OCRSetting.all.map(\.name), [
            "menlo-light-1x", "menlo-light-2x", "menlo-dark-1x", "menlo-dark-2x",
            "system-light-1x", "system-light-2x", "system-dark-1x", "system-dark-2x"
        ])
        XCTAssertEqual(OCRTheme.light.text.hex, "#000000")
        XCTAssertEqual(OCRTheme.light.background.hex, "#FFFFFF")
        XCTAssertEqual(OCRTheme.dark.text.hex, "#D4D4D4")
        XCTAssertEqual(OCRTheme.dark.background.hex, "#1E1E1E")
    }

    func testMenloIsMenloRegularAndTheSystemFontIsNamed() throws {
        let fonts = try fonts()
        XCTAssertEqual(OCRFonts.postScriptName(fonts.menlo), "Menlo-Regular")
        XCTAssertEqual(CTFontGetSize(fonts.menlo), 13)
        XCTAssertFalse(OCRFonts.postScriptName(fonts.system).isEmpty)
        XCTAssertFalse(OCRFonts.familyName(fonts.system).isEmpty)
        XCTAssertEqual(CTFontGetSize(fonts.system), 13)
    }

    // MARK: - Size

    func testAKnownLineHasItsPixelSizeAtOneAndTwoTimes() throws {
        let fonts = try fonts()
        let text = "let total = 42"
        for face in OCRFontFace.allCases {
            let font = fonts.font(face)
            let measured = advance(text, font)
            XCTAssertLessThanOrEqual(measured.imageMaxX, measured.width, "the glyphs stay inside the advance")
            let widthPoints = Int(measured.width.rounded(.up)) + 32
            let heightPoints = pitch(font) + 32
            for scale in [1, 2] {
                let image = try OCRRenderer.render(text, setting: setting(face, .light, scale), fonts: fonts)
                XCTAssertEqual(image.pixelWidth, widthPoints * scale, "\(face.name) \(scale)x width")
                XCTAssertEqual(image.pixelHeight, heightPoints * scale, "\(face.name) \(scale)x height")
                XCTAssertEqual(CVPixelBufferGetWidth(image.buffer), image.pixelWidth)
                XCTAssertEqual(CVPixelBufferGetHeight(image.buffer), image.pixelHeight)
                XCTAssertEqual(CVPixelBufferGetPixelFormatType(image.buffer), kCVPixelFormatType_32BGRA)
                XCTAssertNotNil(CVBufferCopyAttachment(image.buffer, kCVImageBufferCGColorSpaceKey, nil))
                XCTAssertFalse(image.downscaled)
                XCTAssertEqual(image.effectiveScale, Double(scale))
            }
        }
    }

    func testMarginPixelsHaveTheThemesBackground() throws {
        let fonts = try fonts()
        for theme in OCRTheme.allCases {
            let colour = theme.background
            let expected = [colour.blue, colour.green, colour.red, 0xFF]
            for scale in [1, 2] {
                let image = try OCRRenderer.render("x = y", setting: setting(.menlo, theme, scale), fonts: fonts)
                let rows = pixels(image.buffer)
                let margin = 16 * scale
                var wrong = 0
                var inked = 0
                for y in 0..<image.pixelHeight {
                    for x in 0..<image.pixelWidth {
                        let inMargin = x < margin || y < margin || x >= image.pixelWidth - margin
                            || y >= image.pixelHeight - margin
                        if rows[y][x] != expected {
                            if inMargin {
                                wrong += 1
                            } else {
                                inked += 1
                            }
                        }
                    }
                }
                XCTAssertEqual(wrong, 0, "\(theme.name) \(scale)x: margin pixels not the background")
                // Control: the text area holds pixels other than the background.
                XCTAssertGreaterThan(inked, 0, "\(theme.name) \(scale)x: no text was drawn")
            }
        }
    }

    // MARK: - Rows

    func testRowBandsRunFromTopToBottomAndAnEmptyLineTakesARow() throws {
        let fonts = try fonts()
        let font = fonts.menlo
        let pitch = Double(self.pitch(font))
        let image = try OCRRenderer.render("first\n\nthird", setting: setting(.menlo, .dark, 2), fonts: fonts)
        let heightPoints = 3 * pitch + 32
        XCTAssertEqual(Double(image.pixelHeight), heightPoints * 2)
        XCTAssertEqual(image.bands.count, 3)
        XCTAssertEqual(image.bands[0].yTop, (heightPoints - 16) / heightPoints, accuracy: 1e-12)
        XCTAssertEqual(image.bands[2].yBottom, 16 / heightPoints, accuracy: 1e-12)
        for row in image.bands.indices {
            let band = image.bands[row]
            XCTAssertEqual(band.yTop - band.yBottom, pitch / heightPoints, accuracy: 1e-12)
            if row > 0 {
                XCTAssertEqual(band.yTop, image.bands[row - 1].yBottom, accuracy: 1e-12)
            }
        }
    }

    // MARK: - Ink inside the rows

    /// Glyphs that reach close to the font's ascent (accented capitals) and descent (descenders, brackets). The bar
    /// `|` is left out: Menlo draws it about a pixel below its row's band at 1x, past the font's typographic
    /// descent, which is the glyph's design and not a rendering error.
    private static let inkGlyphs = "gjy([Q\u{C9}\u{C5}"
    /// Line k starts at cell k x this: its glyphs, then two empty cells before the next line's columns.
    private static let lineStride = inkGlyphs.count + 2

    /// The ink of an image of `lines` lines in which line k is `lineStride` x k spaces and then `inkGlyphs`. Every
    /// pixel whose colour is not the background is given to a line by its column (the first empty cell after a
    /// line's glyphs is that line's, the second the next line's) and checked against that line's band as this test
    /// computes it, independently of the renderer: points [16 + k x pitch, 16 + (k + 1) x pitch) from the top, moved
    /// `shift` points down. Returns the inked pixels outside their line's band, the inked pixels per line, and those
    /// in no line's columns.
    private func ink(
        _ image: OCRImage,
        theme: OCRTheme,
        scale: Int,
        pitch: Int,
        advance: CGFloat,
        lines: Int,
        shift: Int
    ) -> (outside: Int, perLine: [Int], stray: Int) {
        let rows = pixels(image.buffer)
        let colour = theme.background
        let background = [colour.blue, colour.green, colour.red, 0xFF]
        var outside = 0
        var perLine = [Int](repeating: 0, count: lines)
        var stray = 0
        for y in 0..<image.pixelHeight {
            for x in 0..<image.pixelWidth where rows[y][x] != background {
                let points = (CGFloat(x) + 0.5) / CGFloat(scale)
                let cell = Int(((points - 16) / advance).rounded(.down))
                let line = (cell + 1) / Self.lineStride
                guard cell >= -1, line < lines else {
                    stray += 1
                    continue
                }
                perLine[line] += 1
                let bandTop = (16 + line * pitch + shift) * scale
                let bandBottom = bandTop + pitch * scale
                if y < bandTop || y >= bandBottom {
                    outside += 1
                }
            }
        }
        return (outside, perLine, stray)
    }

    func testEveryInkedRowLiesInsideItsLinesBand() throws {
        // Real Core Text, no Vision. A wrong ascent moves every baseline, and a wrong pitch moves the rows or the
        // image's height, so either puts ink outside the bands this test computes from the font's own metrics.
        let fonts = try fonts()
        let font = fonts.menlo
        let pitch = self.pitch(font)
        let advance = self.advance("x", font).width
        let lines = 3
        let text = (0..<lines).map { line in
            String(repeating: " ", count: Self.lineStride * line) + Self.inkGlyphs
        }.joined(separator: "\n")
        var outsideWhenMoved = [-1: 0, 1: 0]
        for theme in OCRTheme.allCases {
            for scale in [1, 2] {
                let label = "\(theme.name) \(scale)x"
                let image = try OCRRenderer.render(text, setting: setting(.menlo, theme, scale), fonts: fonts)
                XCTAssertEqual(image.pixelHeight, (lines * pitch + 32) * scale, label)
                // The renderer's bands are the ones this test computes.
                let height = Double(lines * pitch + 32)
                XCTAssertEqual(image.bands.count, lines, label)
                for (row, band) in image.bands.enumerated() {
                    XCTAssertEqual(band.yTop, (height - 16 - Double(row * pitch)) / height, accuracy: 1e-12, label)
                    XCTAssertEqual(band.yBottom, (height - 16 - Double((row + 1) * pitch)) / height, accuracy: 1e-12,
                                   label)
                }
                let found = ink(image, theme: theme, scale: scale, pitch: pitch, advance: advance, lines: lines,
                                shift: 0)
                XCTAssertEqual(found.outside, 0, "\(label): inked pixels outside their line's band")
                XCTAssertEqual(found.stray, 0, "\(label): inked pixels in no line's columns")
                for line in 0..<lines {
                    XCTAssertGreaterThan(found.perLine[line], 0, "\(label): line \(line) has no ink")
                }
                // Control: the ink reaches near both edges of its band, so bands moved 2 points up or down leave ink
                // outside in every setting, and moved 1 point, in some setting.
                for shift in [-2, 2] {
                    let moved = ink(image, theme: theme, scale: scale, pitch: pitch, advance: advance, lines: lines,
                                    shift: shift)
                    XCTAssertGreaterThan(moved.outside, 0, "\(label): bands moved \(shift) pt still hold all ink")
                }
                for shift in [-1, 1] {
                    let moved = ink(image, theme: theme, scale: scale, pitch: pitch, advance: advance, lines: lines,
                                    shift: shift)
                    outsideWhenMoved[shift, default: 0] += moved.outside
                }
            }
        }
        XCTAssertGreaterThan(outsideWhenMoved[-1] ?? 0, 0, "bands moved 1 pt up still hold all ink in every setting")
        XCTAssertGreaterThan(outsideWhenMoved[1] ?? 0, 0, "bands moved 1 pt down still hold all ink in every setting")
    }

    // MARK: - The frame cap

    func testALongLineIsDownscaledToTheFrameCap() throws {
        let fonts = try fonts()
        let text = String(repeating: "x", count: 400)
        let measured = advance(text, fonts.menlo)
        let widthPoints = Double(Int(max(measured.width, measured.imageMaxX).rounded(.up)) + 32)
        let heightPoints = Double(pitch(fonts.menlo) + 32)
        XCTAssertGreaterThan(widthPoints, 2_560, "control: the line is wider than the cap at 1x")
        for scale in [1, 2] {
            let image = try OCRRenderer.render(text, setting: setting(.menlo, .light, scale), fonts: fonts)
            let fullWidth = widthPoints * Double(scale)
            let fullHeight = heightPoints * Double(scale)
            XCTAssertTrue(image.downscaled)
            XCTAssertEqual(image.pixelWidth, 2_560)
            XCTAssertEqual(image.pixelHeight, max(1, Int((fullHeight * 2_560 / fullWidth).rounded())))
            XCTAssertEqual(CVPixelBufferGetWidth(image.buffer), 2_560)
            XCTAssertEqual(image.effectiveScale, 2_560 / fullWidth * Double(scale), accuracy: 1e-12)
            XCTAssertEqual(image.bands.count, 1)
        }
    }

    func testEveryDevelopmentItemFitsUnderTheFrameCapsHeight() throws {
        // The real development corpus, laid out only: no bitmap, no Vision. A frame taller than the cap is a harness
        // error, so the run relies on there being none.
        let development = try DevelopmentCorpus.shared.get()
        let corpus = try XCTUnwrap(development.corpus, "the development corpus has errors")
        let fonts = try fonts()
        let cap = OCRRenderer.frameCap
        for face in OCRFontFace.allCases {
            let font = fonts.font(face)
            var tooTall = 0
            for entry in corpus.items {
                let laidOut = OCRRenderer.layout(entry.corpusItem.text, font: font, colour: OCRTheme.light.text.cgColor)
                for scale in [1, 2] {
                    let width = laidOut.widthPoints * scale
                    var height = laidOut.heightPoints * scale
                    if width > cap {
                        height = max(1, Int((Double(height) * Double(cap) / Double(width)).rounded()))
                    }
                    if height > cap {
                        tooTall += 1
                    }
                }
            }
            XCTAssertEqual(tooTall, 0, "\(face.name): items taller than the frame cap")
        }
    }

    func testAnImageTallerThanTheCapIsAHarnessError() throws {
        let fonts = try fonts()
        let text = [String](repeating: "x", count: 200).joined(separator: "\n")
        let height = 200 * pitch(fonts.menlo) + 32
        XCTAssertGreaterThan(height, 2_560, "control: the item is taller than the cap at 1x")
        XCTAssertThrowsError(try OCRRenderer.render(text, setting: setting(.menlo, .light, 1), fonts: fonts)) { error in
            XCTAssertEqual(error as? OCRHarnessError, .tooTall(pixelHeight: height))
        }
    }
}
