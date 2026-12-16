// Copyright (c) 2026 Vineet Bhatt
import CoreVideo
import CryptoKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import Foundation
import Vision

struct ScreenLine {
    let text: String
    let bounds: CGRect
}

public struct ScreenReading: Sendable {
    public let text: String
    public let summary: String
    public let milliseconds: Double
}

enum ScreenStructure {
    static func describe(_ lines: [ScreenLine]) -> (String, String) {
        let text = ScreenPrivacy.redact(lines.map(\.text).joined(separator: "\n"))
        let lower = text.lowercased()
        let signatures: [(String, [String])] = [
            ("C++", ["#include <iostream>", "std::", "vector<"]),
            ("C", ["#include <stdio.h>", "printf("]),
            ("Python", ["def ", "import numpy", "__name__", "elif "]),
            ("Java", ["public class ", "system.out.", "public static void main"]),
            ("TypeScript", ["interface ", ": string", ": number"]),
            ("JavaScript", ["const ", "console.log(", "function "]),
            ("Rust", ["fn main(", "let mut ", "println!"]),
            ("Go", ["package main", "func main(", "fmt.println"]),
            ("SQL", ["select ", "group by ", "order by "]),
            ("Swift", ["import swiftui", "func ", "guard let "])
        ]
        var summaries: [String] = []
        if let match = signatures.map({ item in (item.0, item.1.filter { lower.contains($0) }.count) })
            .filter({ $0.1 > 0 }).max(by: { $0.1 < $1.1 }) {
            summaries.append("Likely source language: " + match.0)
        }
        let lowerLines = text.components(separatedBy: "\n")
        let diagnostics = lowerLines.filter { line in
            ["error:", "warning:", "traceback (", "syntaxerror", "undefined reference", "exception in thread"].contains(where: line.lowercased().contains)
        }
        if !diagnostics.isEmpty {
            summaries.append("Diagnostics: " + diagnostics.prefix(3).joined(separator: " • "))
        }
        let headings = ["constraints", "input", "output", "example", "given ", "find ", "return "]
        let problem = lowerLines.filter { line in headings.contains(where: line.lowercased().trimmingCharacters(in: .whitespaces).hasPrefix) }
        if !problem.isEmpty { summaries.append("Problem details: " + problem.prefix(5).joined(separator: " • ")) }
        // Align boxes using observed height rather than assuming one font or a fixed screen size.
        let rows = lines.sorted { $0.bounds.midY > $1.bounds.midY }.reduce(into: [[ScreenLine]]()) { groups, line in
            if let first = groups.last?.first, abs(first.bounds.midY - line.bounds.midY) < min(first.bounds.height, line.bounds.height) * 0.5 {
                groups[groups.count - 1].append(line)
            } else { groups.append([line]) }
        }
        let columns = rows.filter { $0.count >= 2 }
        if columns.count >= 3 {
            // Do not re-emit independently ordered text: credential blocks can span rows.
            summaries.append("Possible table: \(columns.count) aligned rows, up to \(columns.map(\.count).max() ?? 0) columns.")
        }
        if lowerLines.contains(where: { $0.contains("→") || $0.contains("->") }) {
            summaries.append("Directional connections appear in the recognized text.")
        }
        if summaries.isEmpty { summaries.append(text.isEmpty ? "No readable text in this region." : "\(lines.count) lines of recognized text.") }
        return (String(text.prefix(12_000)), String(summaries.joined(separator: "\n").prefix(2_000)))
    }
}

/// The one place the app asks Vision for screen text. `ScreenFrameAnalyzer.read` uses it; the redaction
/// benchmark's OCR path will use it to get Vision's lines before redaction (benchmarks/redaction/PROTOCOL.md,
/// "What is measured", item 2). The lines are unredacted: code that sends them outside this module must first
/// pass them through ScreenPrivacy.
enum ScreenText {
    /// The app's text request: accurate recognition, no language correction, automatic language detection.
    static func makeRequest() -> VNRecognizeTextRequest {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false // Preserve punctuation and identifiers in source code.
        request.automaticallyDetectsLanguage = true
        return request
    }

    /// Vision's lines for `image`, in the order Vision returns them, each with its top candidate and bounding box,
    /// and the revision of the request that read them.
    static func recognize(_ image: CIImage) throws -> (lines: [ScreenLine], revision: Int) {
        let request = makeRequest()
        try VNImageRequestHandler(ciImage: image).perform([request])
        let lines = (request.results ?? []).compactMap { observation -> ScreenLine? in
            guard let candidate = observation.topCandidates(1).first else {
                return nil
            }
            return ScreenLine(text: candidate.string, bounds: observation.boundingBox)
        }
        return (lines, request.revision)
    }
}

/// One instance per capture, used on the ordered screen-output queue. Region changes carry a revision
/// so results that complete after the user narrows the selection can be discarded at the UI.
public final class ScreenFrameAnalyzer {
    public init() {}
    private let rendering = CIContext(options: [.cacheIntermediates: false])
    private var latest: (CIImage, [CGRect])?
    private var previousDigest: SHA256.Digest?
    private var previousRevision = -1
    private var previousCrop: CGRect?

    func reset() {
        previousDigest = nil
        previousCrop = nil
        previousRevision = -1
        latest = nil
    }

    /// Produce a user-requested JPEG of the selected region only. Hide the full OCR line for
    /// recognized sensitive strings. A preview is still required because OCR can miss secrets.
    func frozenImage(revision: Int) -> Data? {
        guard revision == previousRevision, let (source, boxes) = latest else { return nil }
        let extent = source.extent
        var image = source
        for box in boxes {
            let pixels = VNImageRectForNormalizedRect(box, Int(extent.width), Int(extent.height))
            let mask = CIImage(color: .black).cropped(to: pixels.insetBy(dx: -4, dy: -4).integral.intersection(extent))
            image = mask.composited(over: image)
        }
        var scale = min(1, 1280 / max(extent.width, extent.height))
        for _ in 0..<4 {
            let resized = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            guard let cgImage = rendering.createCGImage(resized, from: resized.extent.integral) else { return nil }
            let output = NSMutableData()
            guard let encoder = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(encoder, cgImage, [kCGImageDestinationLossyCompressionQuality: 0.76] as CFDictionary)
            guard CGImageDestinationFinalize(encoder) else { return nil }
            if output.length <= 512_000 { return output as Data }
            scale *= 0.7
        }
        return nil
    }

    public func read(_ pixelBuffer: CVPixelBuffer, region: CGRect, revision: Int) throws -> ScreenReading? {
        guard !region.isEmpty, !region.isNull else { reset(); return ScreenReading(text: "", summary: "Select a nonempty region.", milliseconds: 0) }
        let start = DispatchTime.now().uptimeNanoseconds
        let entireImage = CIImage(cvPixelBuffer: pixelBuffer)
        let roi = VNImageRectForNormalizedRect(region, CVPixelBufferGetWidth(pixelBuffer), CVPixelBufferGetHeight(pixelBuffer))
            .intersection(entireImage.extent)
        // Round inward. Pixels outside a selected privacy region must never reach an attachment.
        let crop = CGRect(x: ceil(roi.minX), y: ceil(roi.minY), width: floor(roi.maxX) - ceil(roi.minX), height: floor(roi.maxY) - ceil(roi.minY))
        guard crop.width >= 1, crop.height >= 1 else { reset(); return ScreenReading(text: "", summary: "Region too small.", milliseconds: 0) }
        let digest = regionDigest(of: pixelBuffer, crop: crop)
        let selected = entireImage.cropped(to: crop).transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
        if let digest, digest == previousDigest, previousCrop == crop, previousRevision == revision {
            // ScreenChannel already holds this new frame. Point the cached crop at the same
            // IOSurface so the previous full frame can return to ScreenCaptureKit's buffer pool.
            if let boxes = latest?.1 { latest = (selected, boxes) }
            return nil
        }
        let lines = try ScreenText.recognize(selected).lines
        let (text, summary) = ScreenStructure.describe(lines)
        latest = (selected, ScreenPrivacy.sensitiveBounds(in: lines))
        previousRevision = revision
        previousCrop = crop
        previousDigest = digest
        return ScreenReading(text: text, summary: summary, milliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
    }

    private func regionDigest(of buffer: CVPixelBuffer, crop: CGRect) -> SHA256.Digest? {
        // ScreenCaptureKit supplies packed BGRA. For other formats skip the optimization.
        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        let bytes = Int(crop.width) * 4
        // Vision and CI use bottom-left coordinates. A pixel buffer's first scanline is at the top.
        let top = CVPixelBufferGetHeight(buffer) - Int(crop.maxY)
        let first = base.advanced(by: top * stride + Int(crop.minX) * 4)
        var hash = SHA256()
        if bytes == stride {
            hash.update(bufferPointer: UnsafeRawBufferPointer(start: first, count: bytes * Int(crop.height)))
        } else {
            for row in 0..<Int(crop.height) {
                hash.update(bufferPointer: UnsafeRawBufferPointer(start: first.advanced(by: row * stride), count: bytes))
            }
        }
        return hash.finalize()
    }
}
