// Copyright (c) 2026 Vineet Bhatt
import AppKit
import CoreText
import CoreVideo
import CryptoKit
import Darwin
import NexusCapture
import NexusStorage

@main
struct Benchmark {
    static func main() async throws {
        let fixture = try makeFrame()
        let analyzer = ScreenFrameAnalyzer()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nexus-bench-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = try Vault(url: dir.appendingPathComponent("fixture.db"), key: SymmetricKey(size: .bits256))
        let wall = ProcessInfo.processInfo.systemUptime
        var sampleStart = rusage(); getrusage(RUSAGE_SELF, &sampleStart)
        var ocr = [Double](), storage = [Double](), ocrErrors = 0
        for index in 0..<30 {
            let start = ProcessInfo.processInfo.systemUptime
            try await store.save(SessionEntry(mode: "Fixture", question: "What is a queue?", answer: "First in, first out.", model: "fixture", firstTokenMS: nil, elapsedMS: 0))
            storage.append((ProcessInfo.processInfo.systemUptime - start)*1000)
            if let reading = try analyzer.read(fixture, region: CGRect(x:0,y:0,width:1,height:1), revision:index),
               reading.text.lowercased().contains("queue") { ocr.append(reading.milliseconds) }
            else { ocrErrors += 1 }
        }
        let elapsed = ProcessInfo.processInfo.systemUptime - wall
        var end = rusage(); getrusage(RUSAGE_SELF, &end)
        func cpu(_ r: rusage) -> Double {
            Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6
        }
        func stats(_ values: [Double]) -> [String: Any] {
            let sorted = values.sorted()
            var result: [String: Any] = ["samples":sorted.count]
            for q in [50,95,99] where !values.isEmpty {
                result["p\(q)_ms"] = (sorted[Int(ceil(Double(q*sorted.count)/100))-1]*100).rounded()/100
            }
            return result
        }
        let output: [String:Any] = ["ocr":stats(ocr), "ocr_errors":ocrErrors, "encrypted_record_insert":stats(storage),
            "process_peak_rss_bytes":end.ru_maxrss, "process_cpu_percent":(cpu(end)-cpu(sampleStart))*100/elapsed,
            "elapsed_seconds":elapsed, "ocr_fixture":"900x220 BGRA, English source text, 30 forced passes including cold start",
            "cpu_basis":"100 percent per logical core; excludes external services"]
        let data = try JSONSerialization.data(withJSONObject:output,options:[.prettyPrinted,.sortedKeys])
        print(String(decoding:data,as:UTF8.self))
        if ocrErrors > 0 { throw NSError(domain:"Fixture OCR assertion",code:1) }
    }
    static func makeFrame() throws -> CVPixelBuffer {
        var out: CVPixelBuffer?
        guard CVPixelBufferCreate(nil,900,220,kCVPixelFormatType_32BGRA,[kCVPixelBufferCGImageCompatibilityKey:true] as CFDictionary,&out)==kCVReturnSuccess, let pixel = out else { throw CocoaError(.coderInvalidValue) }
        CVPixelBufferLockBaseAddress(pixel,[]); defer { CVPixelBufferUnlockBaseAddress(pixel,[]) }
        guard let context = CGContext(data:CVPixelBufferGetBaseAddress(pixel),width:900,height:220,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(pixel),space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { throw CocoaError(.coderInvalidValue) }
        context.setFillColor(gray:1,alpha:1); context.fill(CGRect(x:0,y:0,width:900,height:220))
        let attributes: [NSAttributedString.Key:Any] = [.font: NSFont.systemFont(ofSize:34), .foregroundColor:NSColor.black]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string:"Explain a queue and its time complexity.", attributes:attributes))
        context.textPosition = CGPoint(x:28,y:100); CTLineDraw(line,context)
        return pixel
    }
}
