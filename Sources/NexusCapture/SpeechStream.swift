// Copyright (c) 2026 Vineet Bhatt
import Accelerate
import AVFoundation
import CoreMedia
import Foundation
import NaturalLanguage
import Speech

public enum CaptureLanguage: String, CaseIterable, Sendable, Identifiable {
    case automatic = "Automatic"
    case english = "English"
    case hindi = "Hindi"
    public var id: Self { self }

    var locales: [String] {
        switch self {
        case .english: return ["en-US"]
        case .hindi: return ["hi-IN"]
        case .automatic:
            return Locale.preferredLanguages.first?.hasPrefix("hi") == true ? ["hi-IN", "en-US"] : ["en-US", "hi-IN"]
        }
    }
}

enum CaptureFailure: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}

struct SpeechGate {
    private var noiseFloor: Float = 0.002
    private var steadyLevel: Float = 0
    private var steadySince: Double?
    private var possibleOnset: Double?
    private var lastVoice: Double?
    private var started: Double?

    enum Action { case idle, begin, append, end }

    mutating func sample(rms: Float, time: Double) -> Action {
        // Learn stationary sound even while the gate is open. Updating the floor only
        // below threshold would turn an air conditioner into a forty-second utterance.
        if steadySince == nil || abs(rms - steadyLevel) > max(0.001, steadyLevel * 0.22) {
            steadyLevel = rms
            steadySince = time
        } else if let steadySince, time - steadySince >= 0.45 {
            noiseFloor = rms
        }
        let hasVoice = rms > max(0.003, noiseFloor * 1.8)
        if hasVoice {
            lastVoice = time
        } else {
            possibleOnset = nil
            // A switch to a quieter room must quickly make quieter speech audible again.
            if rms < noiseFloor { noiseFloor = 0.9 * noiseFloor + 0.1 * rms }
        }
        if let started, let lastVoice {
            if time - lastVoice >= 1.05 || time - started >= 40 {
                finishUtterance()
                return .end
            }
            return .append
        }
        guard hasVoice else { return .idle }
        if let possibleOnset, time - possibleOnset >= 0.035 {
            started = time
            self.possibleOnset = nil
            return .begin
        }
        if possibleOnset == nil { possibleOnset = time }
        return .idle
    }

    /// A final recognition result closes its utterance but retains the learned room level.
    mutating func finishUtterance() {
        started = nil
        lastVoice = nil
        possibleOnset = nil
    }
}

struct TranscriptUpdate: Sendable {
    let segment: UUID
    let text: String
    let language: String
    let final: Bool
}

enum SpeechEvent: Sendable {
    case text(TranscriptUpdate)
    case level(Double)
    case warning(String)
}

/// The consumer owns immutable copies of microphone packets. ScreenCaptureKit sample buffers are
/// reference-counted and retained while queued. Keep at most eight audio packets per source.
private enum AudioPacket: @unchecked Sendable {
    case pcm(AVAudioPCMBuffer)
    case sample(CMSampleBuffer)

    var rms: Float {
        switch self {
        case .pcm(let buffer):
            guard let channel = buffer.floatChannelData?.pointee, buffer.frameLength > 0 else { return 0 }
            var result: Float = 0
            vDSP_rmsqv(channel, vDSP_Stride(buffer.stride), &result, vDSP_Length(buffer.frameLength))
            return result
        case .sample(let buffer):
            guard let description = CMSampleBufferGetFormatDescription(buffer),
                  let format = CMAudioFormatDescriptionGetStreamBasicDescription(description)?.pointee,
                  format.mFormatID == kAudioFormatLinearPCM,
                  format.mFormatFlags & kAudioFormatFlagIsFloat != 0, format.mBitsPerChannel == 32,
                  CMSampleBufferGetNumSamples(buffer) > 0 else { return 0 }
            return (try? buffer.withAudioBufferList { channels, _ -> Float in
                guard let channel = channels.first, let bytes = channel.mData, channel.mDataByteSize >= 4 else { return 0 }
                var result: Float = 0
                vDSP_rmsqv(bytes.assumingMemoryBound(to: Float.self), 1, &result, vDSP_Length(channel.mDataByteSize / 4))
                return result
            }) ?? 0
        }
    }

    func append(to request: SFSpeechAudioBufferRecognitionRequest) {
        switch self {
        case .pcm(let buffer): request.append(buffer)
        case .sample(let buffer): request.appendAudioSampleBuffer(buffer)
        }
    }
}

final class SpeechStream: @unchecked Sendable {
    private let continuation: AsyncStream<AudioPacket>.Continuation
    private let consumer: Task<Void, Never>

    init(language: CaptureLanguage, event: @escaping @Sendable (SpeechEvent) -> Void) throws {
        let recognizers = language.locales.compactMap { locale -> SFSpeechRecognizer? in
            guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)), recognizer.isAvailable,
                  recognizer.supportsOnDeviceRecognition else { return nil }
            return recognizer
        }
        guard !recognizers.isEmpty else {
            throw CaptureFailure.message("On-device speech recognition is unavailable for \(language.rawValue). Check Dictation language assets in System Settings.")
        }
        let (packets, continuation) = AsyncStream<AudioPacket>.makeStream(bufferingPolicy: .bufferingNewest(8))
        self.continuation = continuation
        let decoder = Decoder(recognizers: recognizers, event: event)
        consumer = Task.detached(priority: .userInitiated) {
            for await packet in packets {
                if Task.isCancelled { break }
                await decoder.accept(packet)
            }
            await decoder.finish()
        }
    }

    func offer(_ buffer: AVAudioPCMBuffer) {
        guard buffer.frameLength > 0,
              let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else { return }
        copy.frameLength = buffer.frameLength
        let input = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: buffer.audioBufferList))
        let output = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)
        for (source, destination) in zip(input, output) {
            if let sourceBytes = source.mData, let destinationBytes = destination.mData {
                memcpy(destinationBytes, sourceBytes, min(Int(source.mDataByteSize), Int(destination.mDataByteSize)))
            }
        }
        continuation.yield(.pcm(copy))
    }

    func offer(_ buffer: CMSampleBuffer) { continuation.yield(.sample(buffer)) }
    func stop() { continuation.finish(); consumer.cancel() }
    deinit { continuation.finish(); consumer.cancel() }
}

private actor Decoder {
    private final class Candidate {
        let recognizer: SFSpeechRecognizer
        let request = SFSpeechAudioBufferRecognitionRequest()
        var task: SFSpeechRecognitionTask?
        var text = ""
        var score: Double = -1
        var finished = false
        init(_ recognizer: SFSpeechRecognizer) { self.recognizer = recognizer }
    }

    private struct Segment {
        let id: UUID
        let candidates: [Candidate]
        var completion: Task<Void, Never>?
    }

    private let recognizers: [SFSpeechRecognizer]
    private let event: @Sendable (SpeechEvent) -> Void
    private var gate = SpeechGate()
    private var preRoll: [AudioPacket] = []
    private var active: Segment?
    private var closing: [UUID: Segment] = [:]
    private var lastMeter: Double = 0
    private var lastFailure: Double = -.infinity

    init(recognizers: [SFSpeechRecognizer], event: @escaping @Sendable (SpeechEvent) -> Void) {
        self.recognizers = recognizers
        self.event = event
    }

    func accept(_ packet: AudioPacket) {
        let now = ProcessInfo.processInfo.systemUptime
        let rms = packet.rms
        if now - lastMeter > 0.08 {
            event(.level(max(0, min(1, (20 * log10(Double(max(rms, 0.0001))) + 60) / 50))))
            lastMeter = now
        }
        switch gate.sample(rms: rms, time: now) {
        case .idle:
            preRoll.append(packet)
            if preRoll.count > 4 { preRoll.removeFirst() }
        case .begin:
            begin()
            for packet in preRoll { append(packet) }
            preRoll.removeAll(keepingCapacity: true)
            append(packet)
        case .append: append(packet)
        case .end: append(packet); closeActive()
        }
    }

    private func append(_ packet: AudioPacket) {
        for candidate in active?.candidates ?? [] where !candidate.finished {
            packet.append(to: candidate.request)
        }
    }

    private func begin() {
        let segmentID = UUID()
        let candidates = recognizers.map(Candidate.init)
        active = Segment(id: segmentID, candidates: candidates)
        for (index, candidate) in candidates.enumerated() {
            candidate.request.requiresOnDeviceRecognition = true
            candidate.request.shouldReportPartialResults = true
            candidate.request.addsPunctuation = true
            candidate.request.taskHint = .dictation
            candidate.request.contextualStrings = ["Big O", "dynamic programming", "Dijkstra", "Kubernetes", "PostgreSQL", "SwiftUI", "PyTorch", "NumPy", "MLOps", "hash map", "binary search"]
            candidate.task = candidate.recognizer.recognitionTask(with: candidate.request) { [weak self] result, error in
                let transcription = result?.bestTranscription
                let text = transcription?.formattedString ?? ""
                let confidences = transcription?.segments.map { Double($0.confidence) } ?? []
                let score = confidences.isEmpty ? 0 : confidences.reduce(0, +) / Double(confidences.count)
                let done = result?.isFinal == true || error != nil
                let message = error?.localizedDescription
                Task { await self?.result(segmentID, index: index, text: text, score: score, completed: done, error: message) }
            }
        }
    }

    private func closeActive() {
        guard var segment = active else { return }
        active = nil
        for candidate in segment.candidates where !candidate.finished { candidate.request.endAudio() }
        let id = segment.id
        segment.completion = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.complete(id)
        }
        closing[id] = segment
    }

    private func result(_ id: UUID, index: Int, text: String, score: Double, completed: Bool, error: String?) {
        guard let segment = active?.id == id ? active : closing[id] else { return }
        let candidate = segment.candidates[index]
        if !text.isEmpty {
            candidate.text = text
            // Final segment confidence helps choose between installed language decoders.
            // Partial segments often report zero; prefer useful coverage until finalization.
            candidate.score = score + min(Double(text.count), 80) * 0.0002
        }
        candidate.finished = completed
        let allDone = segment.candidates.allSatisfy(\.finished)
        if allDone {
            if let error, segment.candidates.allSatisfy({ $0.text.isEmpty }), ProcessInfo.processInfo.systemUptime - lastFailure > 8 {
                event(.warning("Speech recognition: " + error))
                lastFailure = ProcessInfo.processInfo.systemUptime
            }
            if active?.id == id {
                closeActive()
                gate.finishUtterance()
            }
            complete(id)
        } else { emit(segment, final: false) }
    }

    private func emit(_ segment: Segment, final: Bool) {
        guard let best = segment.candidates.filter({ !$0.text.isEmpty }).max(by: { $0.score < $1.score }) else { return }
        let inferred = NLLanguageRecognizer.dominantLanguage(for: best.text)?.rawValue
        let locale = inferred ?? best.recognizer.locale.language.languageCode?.identifier ?? "und"
        let language = Locale.current.localizedString(forLanguageCode: locale) ?? locale
        event(.text(TranscriptUpdate(segment: segment.id, text: best.text, language: language, final: final)))
    }

    private func complete(_ id: UUID) {
        guard let segment = closing.removeValue(forKey: id) else { return }
        segment.completion?.cancel()
        emit(segment, final: true)
        for candidate in segment.candidates where !candidate.finished { candidate.task?.cancel() }
    }

    func finish() {
        if let active {
            self.active = nil
            for candidate in active.candidates { candidate.request.endAudio(); candidate.task?.cancel() }
        }
        for segment in closing.values {
            segment.completion?.cancel()
            for candidate in segment.candidates { candidate.task?.cancel() }
        }
        closing.removeAll()
        preRoll.removeAll()
    }
}
