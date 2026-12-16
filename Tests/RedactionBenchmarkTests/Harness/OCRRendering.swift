// Copyright (c) 2026 Vineet Bhatt
// The OCR path's renderer (harness step 6; PROTOCOL.md, "OCR rendering"). Each corpus item is drawn with Core Text,
// one CTLine per source line, into an sRGB 32BGRA pixel buffer, as the capture delivers frames, in eight settings:
// font {Menlo, the system monospaced font} x theme {light, dark} x scale {1, 2}, at 13 points with 16-point margins.
// A frame wider than the capture's 2,560-pixel cap is drawn at full size first and then downscaled to it. The
// renderer links no redaction module, uses no randomness and no global state besides the fonts, and writes nothing to
// disk; no image ever leaves memory.

import AppKit
import CoreGraphics
import CoreText
import CoreVideo
import Foundation

enum OCRFontFace: CaseIterable {
    case menlo
    case system

    var name: String {
        switch self {
        case .menlo:
            return "menlo"
        case .system:
            return "system"
        }
    }
}

/// An sRGB colour with 8-bit components.
struct OCRColour: Equatable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    var hex: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    var cgColor: CGColor {
        let components = [red, green, blue].map { CGFloat($0) / 255 } + [1]
        guard let colour = CGColor(colorSpace: OCRRenderer.colorSpace, components: components) else {
            preconditionFailure("an sRGB colour could not be made")
        }
        return colour
    }
}

enum OCRTheme: CaseIterable {
    case light
    case dark

    var name: String {
        switch self {
        case .light:
            return "light"
        case .dark:
            return "dark"
        }
    }

    var text: OCRColour {
        switch self {
        case .light:
            return OCRColour(red: 0x00, green: 0x00, blue: 0x00)
        case .dark:
            return OCRColour(red: 0xD4, green: 0xD4, blue: 0xD4)
        }
    }

    var background: OCRColour {
        switch self {
        case .light:
            return OCRColour(red: 0xFF, green: 0xFF, blue: 0xFF)
        case .dark:
            return OCRColour(red: 0x1E, green: 0x1E, blue: 0x1E)
        }
    }
}

/// One rendering setting.
struct OCRSetting: Equatable {
    let face: OCRFontFace
    let theme: OCRTheme
    /// Pixels per point: 1 or 2.
    let scale: Int

    /// Such as `menlo-light-1x`.
    var name: String {
        "\(face.name)-\(theme.name)-\(scale)x"
    }

    /// The eight settings in the order the reports list them: font, then theme, then scale.
    static let all: [OCRSetting] = {
        var settings: [OCRSetting] = []
        for face in OCRFontFace.allCases {
            for theme in OCRTheme.allCases {
                for scale in [1, 2] {
                    settings.append(OCRSetting(face: face, theme: theme, scale: scale))
                }
            }
        }
        return settings
    }()
}

/// A harness error before or during rendering. It holds numbers and font names only, never an item's text.
enum OCRHarnessError: Error, CustomStringConvertible, Equatable {
    /// The Menlo font created is not Menlo-Regular.
    case wrongMenlo(postScriptName: String)
    case pixelBuffer(status: Int32)
    case context
    case image
    /// The image would be taller than the frame cap.
    case tooTall(pixelHeight: Int)

    var description: String {
        switch self {
        case .wrongMenlo(let name):
            return "the Menlo font created is \(name), not \(OCRFonts.menloPostScriptName)"
        case .pixelBuffer(let status):
            return "a pixel buffer could not be created (status \(status))"
        case .context:
            return "a bitmap context could not be created"
        case .image:
            return "a full-size image could not be made for the downscale"
        case .tooTall(let height):
            return "an image would be \(height) pixels tall, over the \(OCRRenderer.frameCap)-pixel cap"
        }
    }
}

/// The two fonts at 13 points, made once per run.
struct OCRFonts {
    static let menloPostScriptName = "Menlo-Regular"

    let menlo: CTFont
    let system: CTFont

    /// Menlo by its PostScript name, checked, and the system monospaced font. Throws before any read when the
    /// Menlo font created is not Menlo-Regular.
    static func make() throws -> OCRFonts {
        let menlo = CTFontCreateWithName(menloPostScriptName as CFString, OCRRenderer.pointSize, nil)
        let name = postScriptName(menlo)
        guard name.unicodeScalars.elementsEqual(menloPostScriptName.unicodeScalars) else {
            throw OCRHarnessError.wrongMenlo(postScriptName: name)
        }
        let system = NSFont.monospacedSystemFont(ofSize: OCRRenderer.pointSize, weight: .regular) as CTFont
        return OCRFonts(menlo: menlo, system: system)
    }

    func font(_ face: OCRFontFace) -> CTFont {
        switch face {
        case .menlo:
            return menlo
        case .system:
            return system
        }
    }

    static func postScriptName(_ font: CTFont) -> String {
        CTFontCopyPostScriptName(font) as String
    }

    static func familyName(_ font: CTFont) -> String {
        CTFontCopyFamilyName(font) as String
    }
}

/// An item's lines laid out in points, before any scale.
struct OCRTextLayout {
    let lines: [CTLine]
    /// ceil(max(ascent + descent)) + ceil(font leading), in points.
    let pitch: CGFloat
    /// The largest ascent of the font and the item's lines: the first row's baseline sits this far below the top
    /// margin.
    let ascent: CGFloat
    let widthPoints: Int
    let heightPoints: Int

    /// Each row's band in normalized image coordinates, bottom-left origin, top row first. The bands tile the area
    /// inside the margins, each one pitch tall.
    var bands: [RowBand] {
        let height = Double(heightPoints)
        return lines.indices.map { row in
            let top = height - Double(OCRRenderer.margin) - Double(row) * Double(pitch)
            return RowBand(yBottom: (top - Double(pitch)) / height, yTop: top / height)
        }
    }

    /// Row k's baseline, in points from the bottom.
    func baseline(_ row: Int) -> CGFloat {
        CGFloat(heightPoints) - OCRRenderer.margin - CGFloat(row) * pitch - ascent
    }
}

/// One rendered item.
struct OCRImage {
    let buffer: CVPixelBuffer
    let pixelWidth: Int
    let pixelHeight: Int
    let bands: [RowBand]
    let downscaled: Bool
    /// Pixels per point after any downscale: the setting's scale, or 2560 / full width x scale.
    let effectiveScale: Double
}

enum OCRRenderer {
    static let pointSize: CGFloat = 13
    static let margin: CGFloat = 16
    /// The capture's maximum frame edge (CaptureController, `beginScreen`).
    static let frameCap = 2_560

    static let colorSpace: CGColorSpace = {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            preconditionFailure("the sRGB colour space is missing")
        }
        return space
    }()

    static let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    /// The item split at U+000A, each source line one CTLine of the font and colour, with no paragraph style.
    static func layout(_ text: String, font: CTFont, colour: CGColor) -> OCRTextLayout {
        let sources = text.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): colour
        ]
        let fontAscent = CTFontGetAscent(font)
        let fontDescent = CTFontGetDescent(font)
        var tallest = fontAscent + fontDescent
        var ascent = fontAscent
        var widest: CGFloat = 0
        var lines: [CTLine] = []
        for source in sources {
            let string = String(String.UnicodeScalarView(source))
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
            lines.append(line)
            // An empty line takes the font's own ascent and descent, which are already counted.
            guard !source.isEmpty else {
                continue
            }
            var lineAscent: CGFloat = 0
            var lineDescent: CGFloat = 0
            var lineLeading: CGFloat = 0
            let width = CGFloat(CTLineGetTypographicBounds(line, &lineAscent, &lineDescent, &lineLeading))
            tallest = max(tallest, lineAscent + lineDescent)
            ascent = max(ascent, lineAscent)
            let image = CTLineGetImageBounds(line, nil)
            let imageMaxX = image.isNull || image.isInfinite ? 0 : image.maxX
            widest = max(widest, width, imageMaxX)
        }
        let pitch = tallest.rounded(.up) + CTFontGetLeading(font).rounded(.up)
        let marginPoints = Int(margin)
        return OCRTextLayout(
            lines: lines,
            pitch: pitch,
            ascent: ascent,
            widthPoints: Int(widest.rounded(.up)) + 2 * marginPoints,
            heightPoints: lines.count * Int(pitch) + 2 * marginPoints
        )
    }

    /// The item drawn in one setting. A frame wider than the cap is drawn at full size, then downscaled to 2,560
    /// pixels wide with Core Graphics' high interpolation; a frame taller than the cap is a harness error.
    static func render(_ text: String, setting: OCRSetting, fonts: OCRFonts) throws -> OCRImage {
        let laidOut = layout(text, font: fonts.font(setting.face), colour: setting.theme.text.cgColor)
        let width = laidOut.widthPoints * setting.scale
        let height = laidOut.heightPoints * setting.scale
        guard width > frameCap else {
            guard height <= frameCap else {
                throw OCRHarnessError.tooTall(pixelHeight: height)
            }
            let buffer = try pixelBuffer(width: width, height: height)
            try withContext(on: buffer) { context in
                draw(laidOut, setting: setting, in: context, pixelWidth: width, pixelHeight: height)
            }
            return OCRImage(
                buffer: buffer,
                pixelWidth: width,
                pixelHeight: height,
                bands: laidOut.bands,
                downscaled: false,
                effectiveScale: Double(setting.scale)
            )
        }
        let cappedHeight = max(1, Int((Double(height) * Double(frameCap) / Double(width)).rounded()))
        guard cappedHeight <= frameCap else {
            throw OCRHarnessError.tooTall(pixelHeight: cappedHeight)
        }
        let full = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        )
        guard let full else {
            throw OCRHarnessError.context
        }
        draw(laidOut, setting: setting, in: full, pixelWidth: width, pixelHeight: height)
        guard let image = full.makeImage() else {
            throw OCRHarnessError.image
        }
        let buffer = try pixelBuffer(width: frameCap, height: cappedHeight)
        try withContext(on: buffer) { context in
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: frameCap, height: cappedHeight))
        }
        return OCRImage(
            buffer: buffer,
            pixelWidth: frameCap,
            pixelHeight: cappedHeight,
            bands: laidOut.bands,
            downscaled: true,
            effectiveScale: Double(frameCap) / Double(width) * Double(setting.scale)
        )
    }

    /// The background over the whole bitmap, then each row's line at its baseline, in points scaled by the setting.
    private static func draw(
        _ laidOut: OCRTextLayout,
        setting: OCRSetting,
        in context: CGContext,
        pixelWidth: Int,
        pixelHeight: Int
    ) {
        context.setFillColor(setting.theme.background.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
        context.setShouldAntialias(true)
        context.scaleBy(x: CGFloat(setting.scale), y: CGFloat(setting.scale))
        context.textMatrix = .identity
        for (row, line) in laidOut.lines.enumerated() {
            context.textPosition = CGPoint(x: margin, y: laidOut.baseline(row))
            CTLineDraw(line, context)
        }
    }

    /// A 32BGRA pixel buffer with the sRGB colour space attached, as the capture's frames are.
    static func pixelBuffer(width: Int, height: Int) throws -> CVPixelBuffer {
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]
        var created: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &created
        )
        guard status == kCVReturnSuccess, let buffer = created else {
            throw OCRHarnessError.pixelBuffer(status: status)
        }
        CVBufferSetAttachment(buffer, kCVImageBufferCGColorSpaceKey, colorSpace, .shouldPropagate)
        return buffer
    }

    /// An sRGB bitmap context on the buffer's base address, premultiplied first and 32-bit little-endian (BGRA).
    private static func withContext(on buffer: CVPixelBuffer, _ body: (CGContext) -> Void) throws {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer {
            CVPixelBufferUnlockBaseAddress(buffer, [])
        }
        let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: CVPixelBufferGetWidth(buffer),
            height: CVPixelBufferGetHeight(buffer),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: colorSpace,
            bitmapInfo: bitmapInfo
        )
        guard let context else {
            throw OCRHarnessError.context
        }
        body(context)
    }
}
