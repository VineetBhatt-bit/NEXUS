// Copyright (c) 2026 Vineet Bhatt
import CoreMedia
import CoreVideo
import CryptoKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import Foundation
import Vision

/// Screen text is always presented as untrusted evidence. Recognition never calls tools.
public enum ScreenPrivacy {
    // Redact whole credential lines because OCR can introduce spaces or punctuation in a value.
    private static let expressions: [NSRegularExpression] = [
        #"(?is)-{2,}\s*BEGIN\s+[A-Z ]*PRIVATE\s+KEY\s*-{2,}.*?(?:-{2,}\s*END\s+[A-Z ]*PRIVATE\s+KEY\s*-{2,}|\z)"#,
        #"(?im)^.*\b(?:api[ _-]?key|access[ _-]?token|client[ _-]?secret|password|passwd|authorization|secret[ _-]?key|private[ _-]?key)\b[\s"']*[:=].*$"#,
        #"(?i)\bBearer\s+[A-Za-z0-9._~+/-]+=*"#,
        #"\b(?:gh[pousr]_[A-Za-z0-9_]{12,}|github_pat_[A-Za-z0-9_]{12,}|sk-[A-Za-z0-9_-]{12,}|(?:AKIA|ASIA)[A-Z0-9]{16}|xox[baprs]-[A-Za-z0-9-]{10,})\b"#,
        #"\beyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b"#,
        #"[A-Za-z0-9._%+\-]+\s*@\s*[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#,
        #"(?<!\d)(?:\+?\d[ ()\-]*){10,19}(?!\d)"#
    ].map { try! NSRegularExpression(pattern: $0) }

    /// Map whole-document matches back to OCR lines, including multiline private keys.
    static func sensitiveBounds(in lines: [ScreenLine]) -> [CGRect] {
        let joined = lines.map(\.text).joined(separator: "\n")
        let fullRange = NSRange(joined.startIndex..., in: joined)
        let spans = expressions.flatMap { $0.matches(in: joined, range: fullRange).map(\.range) }
        var offset = 0
        return lines.compactMap { line in
            let length = (line.text as NSString).length
            let range = NSRange(location: offset, length: length)
            offset += length + 1
            return spans.contains(where: { NSIntersectionRange(range, $0).length > 0 }) ? line.bounds : nil
        }
    }

    public static func redact(_ text: String) -> String {
        expressions.reduce(text) { current, expression in
            expression.stringByReplacingMatches(in: current, range: NSRange(current.startIndex..., in: current), withTemplate: "[redacted]")
        }
    }
}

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

/// One instance per capture, used on the ordered screen-output queue. Region changes carry a revision
/// so results that complete after the user narrows the selection can be discarded at the UI.
public final class ScreenFrameAnalyzer {
    public init() {}
    private let rendering = CIContext(options: [.cacheIntermediates: false])
    private var latest: (CIImage, [CGRect])?
    private var previousDigest: SHA256.Digest?
    private var previousRevision = -1

    func reset() {
        previousDigest = nil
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
        guard CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else { return nil }
        let digest: SHA256.Digest?
        if let address = CVPixelBufferGetBaseAddress(pixelBuffer) {
            let size = CVPixelBufferGetBytesPerRow(pixelBuffer) * CVPixelBufferGetHeight(pixelBuffer)
            digest = SHA256.hash(data: Data(bytesNoCopy: address, count: size, deallocator: .none))
        } else { digest = nil }
        CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)
        if let digest, digest == previousDigest, previousRevision == revision { return nil }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false // Preserve punctuation and identifiers in source code.
        request.automaticallyDetectsLanguage = true
        let entireImage = CIImage(cvPixelBuffer: pixelBuffer)
        let roi = VNImageRectForNormalizedRect(region, CVPixelBufferGetWidth(pixelBuffer), CVPixelBufferGetHeight(pixelBuffer))
            .intersection(entireImage.extent)
        // Round inward. Pixels outside a selected privacy region must never reach an attachment.
        let crop = CGRect(x: ceil(roi.minX), y: ceil(roi.minY), width: floor(roi.maxX) - ceil(roi.minX), height: floor(roi.maxY) - ceil(roi.minY))
        guard crop.width >= 1, crop.height >= 1 else { reset(); return ScreenReading(text: "", summary: "Region too small.", milliseconds: 0) }
        let selected = entireImage.cropped(to: crop).transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
        try VNImageRequestHandler(ciImage: selected).perform([request])
        let lines = (request.results ?? []).compactMap { observation -> ScreenLine? in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            return ScreenLine(text: candidate.string, bounds: observation.boundingBox)
        }
        let (text, summary) = ScreenStructure.describe(lines)
        latest = (selected, ScreenPrivacy.sensitiveBounds(in: lines))
        previousRevision = revision
        previousDigest = digest
        return ScreenReading(text: text, summary: summary, milliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
    }
}
