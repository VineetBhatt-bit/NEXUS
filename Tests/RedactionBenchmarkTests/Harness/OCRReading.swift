// Copyright (c) 2026 Vineet Bhatt
// The OCR path's reader (harness step 6; PROTOCOL.md, "What is measured", item 2; owner decision 4 of 2026-12-16).
// This is the only new file of the target that imports NexusCapture, for the app's own `ScreenText.recognize` (the
// app's request settings), `ScreenStructure.describe` (the app's redaction of screen text) and
// `ScreenFrameAnalyzer.read` (the app path). It changes no redaction rule and reimplements none. One Vision request
// gives both the reference J, Vision's lines joined with line breaks in Vision's order, which is exactly the text
// `describe` passes to the redaction, and the output O, `describe`'s redacted text for the same lines. J, O and the
// observations are Vision text: the harness scores them and never prints, writes or puts them in a message.

import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
@testable import NexusCapture

/// One Vision pass over one image.
struct OCRRead {
    /// Vision's lines in the order Vision returns them.
    let observations: [OCRObservation]
    let revision: Int
    /// J: the lines' texts joined with U+000A.
    let reference: String
    /// O: `ScreenStructure.describe(lines).0`.
    let output: String

    /// Two reads are identical when their observations (texts by scalars, boxes) and outputs (by UTF-8 bytes) are
    /// equal and their revisions agree.
    func isIdentical(to other: OCRRead) -> Bool {
        observations == other.observations && output.utf8.elementsEqual(other.output.utf8) && revision == other.revision
    }
}

enum OCRReading {
    /// One Vision request on the whole image, inside an autorelease pool.
    static func read(_ buffer: CVPixelBuffer) throws -> OCRRead {
        try autoreleasepool {
            let recognition = try ScreenText.recognize(CIImage(cvPixelBuffer: buffer))
            let observations = recognition.lines.map { OCRObservation(text: $0.text, bounds: $0.bounds) }
            return OCRRead(
                observations: observations,
                revision: recognition.revision,
                reference: recognition.lines.map(\.text).joined(separator: "\n"),
                output: ScreenStructure.describe(recognition.lines).0
            )
        }
    }

    /// The app path: a fresh analyser's text for the whole image (a second Vision pass). A fresh analyser has no
    /// previous frame, so its duplicate-frame shortcut cannot apply; nil is a harness error, not a miss.
    static func appPathText(_ buffer: CVPixelBuffer) throws -> String? {
        try autoreleasepool {
            let region = CGRect(x: 0, y: 0, width: 1, height: 1)
            return try ScreenFrameAnalyzer().read(buffer, region: region, revision: 0)?.text
        }
    }
}
