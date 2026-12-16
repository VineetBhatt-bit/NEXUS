// Copyright (c) 2026 Vineet Bhatt
// The OCR path's one real-Vision test in the default suite (harness step 6, spec section 7). Not mocked: it renders an
// ordinary line with the real renderer and reads it with Vision through Harness/OCRReading.swift, twice, once as the
// harness reads (`describe(recognize(...))`) and once through the app path (`ScreenFrameAnalyzer.read`). It asserts
// that the two outputs are equal byte for byte and nothing else: it never compares, prints or reports Vision's text.

import XCTest

final class OCRReadingTests: XCTestCase {
    func testTheAppPathReturnsTheHarnessOutputForARenderedOrdinaryLine() throws {
        let fonts = try OCRFonts.make()
        let setting = OCRSetting(face: .menlo, theme: .light, scale: 2)
        let image = try OCRRenderer.render("let total = items.count + 1", setting: setting, fonts: fonts)
        let read = try OCRReading.read(image.buffer)
        XCTAssertGreaterThan(read.revision, 0, "Vision reported no request revision")
        XCTAssertFalse(read.observations.isEmpty, "control: Vision read the rendered line")
        let appText = try XCTUnwrap(try OCRReading.appPathText(image.buffer), "the app path returned no reading")
        // Compared by bytes without XCTAssertEqual, whose failure message would print both texts.
        XCTAssertTrue(appText.utf8.elementsEqual(read.output.utf8), "the app path's text differs from the harness's")
    }
}
