// Copyright (c) 2026 Vineet Bhatt
import AVFoundation
import Combine
import CoreMedia
import Foundation
import ScreenCaptureKit
import Speech

private final class MicrophoneInput: @unchecked Sendable {
    private let queue = DispatchQueue(label: "ai.nexus.microphone")
    private var engine: AVAudioEngine?
    private var observer: NSObjectProtocol?
    private let stopLock = NSLock()
    private var stopped = false

    func start(_ sink: SpeechStream, disconnected: @escaping @Sendable () -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async { [self] in
                do {
                    guard !stopLock.withLock({ stopped }) else { throw CancellationError() }
                    let engine = AVAudioEngine()
                    let input = engine.inputNode
                    // Some external interfaces do not implement the voice-processing IO unit.
                    try? input.setVoiceProcessingEnabled(true)
                    if input.isVoiceProcessingEnabled {
                        input.voiceProcessingOtherAudioDuckingConfiguration = .init(
                            enableAdvancedDucking: false,
                            duckingLevel: .min
                        )
                    }
                    let format = input.outputFormat(forBus: 0)
                    guard format.channelCount > 0, format.sampleRate > 0 else {
                        throw CaptureFailure.message("No microphone input is available.")
                    }
                    input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in sink.offer(buffer) }
                    do {
                        engine.prepare()
                        guard !stopLock.withLock({ stopped }) else { throw CancellationError() }
                        try engine.start()
                    } catch {
                        input.removeTap(onBus: 0)
                        throw error
                    }
                    self.engine = engine
                    self.observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
                        self?.queue.async { [weak self] in
                            if let current = self?.engine, !current.isRunning { disconnected() }
                        }
                    }
                    continuation.resume()
                } catch { continuation.resume(throwing: error) }
            }
        }
    }

    func stop() {
        stopLock.withLock { stopped = true }
        queue.async {
            if let observer = self.observer { NotificationCenter.default.removeObserver(observer) }
            self.observer = nil
            if let engine = self.engine {
                engine.stop()
                engine.inputNode.removeTap(onBus: 0)
            }
            self.engine = nil
        }
    }
}

private final class SelectionObserver: NSObject, SCContentSharingPickerObserver, @unchecked Sendable {
    let select: @Sendable (SCContentFilter, SCStream?) -> Void
    let cancel: @Sendable () -> Void
    let fail: @Sendable (String) -> Void
    init(select: @escaping @Sendable (SCContentFilter, SCStream?) -> Void, cancel: @escaping @Sendable () -> Void, fail: @escaping @Sendable (String) -> Void) {
        self.select = select; self.cancel = cancel; self.fail = fail
    }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) { cancel() }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) { select(filter, stream) }
    func contentSharingPickerStartDidFailWithError(_ error: Error) { fail(error.localizedDescription) }
}

private final class ScreenChannel: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    let screenQueue = DispatchQueue(label: "ai.nexus.screen.ocr", qos: .userInitiated)
    let audioQueue = DispatchQueue(label: "ai.nexus.screen.audio", qos: .userInitiated)
    private let reader = ScreenFrameAnalyzer()
    private let audio: SpeechStream?
    private let regionLock = NSLock()
    private var region: CGRect
    private var revision: Int
    private let reading: @Sendable (ScreenReading, Int) -> Void
    private let warning: @Sendable (String, Int) -> Void
    private let ended: @Sendable (String) -> Void
    private var lastFailure: Double = -.infinity
    private var latestBuffer: CVPixelBuffer?
    private var isClosed = false

    init(audio: SpeechStream?, region: CGRect, revision: Int, reading: @escaping @Sendable (ScreenReading, Int) -> Void, warning: @escaping @Sendable (String, Int) -> Void, ended: @escaping @Sendable (String) -> Void) {
        self.audio = audio; self.region = region; self.revision = revision
        self.reading = reading; self.warning = warning; self.ended = ended
    }

    func setRegion(_ rect: CGRect, revision: Int) {
        regionLock.withLock { region = rect; self.revision = revision }
        screenQueue.async {
            if let frame = self.latestBuffer { self.analyze(frame) }
        }
    }

    func close() {
        regionLock.withLock { isClosed = true }
        screenQueue.async {
            self.latestBuffer = nil
            self.reader.reset()
        }
    }

    func freeze(revision: Int, completion: @escaping @Sendable (Data?) -> Void) {
        screenQueue.async { completion(self.reader.frozenImage(revision: revision)) }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard sampleBuffer.isValid, !regionLock.withLock({ isClosed }) else { return }
        if type == .audio { audio?.offer(sampleBuffer); return }
        guard type == .screen else { return }
        if let info = (CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
           let value = info[.status] as? Int, let status = SCFrameStatus(rawValue: value), status != .complete {
            if status == .blank || status == .suspended || status == .stopped {
                let revision = regionLock.withLock { self.revision }
                reader.reset()
                latestBuffer = nil
                reading(.init(text: "", summary: "Selected content is unavailable.", milliseconds: 0), revision)
            }
            return
        }
        guard let frame = sampleBuffer.imageBuffer else { return }
        latestBuffer = frame
        analyze(frame)
    }

    private func analyze(_ frame: CVPixelBuffer) {
        let (crop, currentRevision, closed) = regionLock.withLock { (region, revision, isClosed) }
        guard !closed else { return }
        do {
            if let result = try reader.read(frame, region: crop, revision: currentRevision) {
                reading(result, currentRevision)
            }
        } catch {
            reader.reset()
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastFailure > 5 {
                warning("Screen OCR: " + error.localizedDescription, currentRevision)
                lastFailure = now
            }
        }
    }
    func stream(_ stream: SCStream, didStopWithError error: Error) { ended(error.localizedDescription) }
}

@MainActor
public final class CaptureController: ObservableObject {
    @Published public private(set) var transcript = ""
    /// The utterances behind `transcript`, oldest first, at most 64.
    @Published public private(set) var lines: [TranscriptLine] = []
    /// OCR text from the selected region. Tests set it through `@testable import`.
    @Published public internal(set) var screenText = ""
    @Published public private(set) var screenSummary = ""
    /// The still the user froze for review. Tests set it through `@testable import`.
    @Published public internal(set) var frozenJPEG: Data?
    @Published public private(set) var status = "Capture is off."
    @Published public private(set) var isMicrophoneActive = false
    @Published public private(set) var isScreenActive = false
    @Published public private(set) var isSystemAudioActive = false
    @Published public private(set) var audioLevel: Double = 0
    @Published public private(set) var detectedLanguage = ""
    @Published public private(set) var questionCount = 0
    @Published public private(set) var lastOCRMilliseconds: Double = 0

    @Published private var micID: UUID?
    @Published private var screenID: UUID?
    public var isMicrophonePending: Bool { micID != nil && !isMicrophoneActive }
    public var isScreenPending: Bool { screenID != nil && !isScreenActive }
    private let authorization: CaptureAuthorization
    private var microphone: MicrophoneInput?
    private var micSpeech: SpeechStream?
    private var screenSpeech: SpeechStream?
    private var observer: SelectionObserver?
    private var stream: SCStream?
    private var channel: ScreenChannel?
    private var region = CGRect(x: 0, y: 0, width: 1, height: 1)
    private var revision = 0
    private var freezeID = UUID()
    private var clearedSegments: Set<UUID> = []
    private var levels: [String: Double] = [:]

    public init() { authorization = .system }

    init(authorization: CaptureAuthorization) { self.authorization = authorization }

    private func authorizeSpeech() async throws {
        guard await authorization.speech() else {
            throw CaptureFailure.message("Allow Speech Recognition for NEXUS AI in System Settings → Privacy & Security.")
        }
    }

    public func startMicrophone(locale: CaptureLanguage = .automatic) async {
        guard micID == nil, !Task.isCancelled else { return }
        let id = UUID()
        micID = id
        await withTaskCancellationHandler {
            await beginMicrophone(id: id, locale: locale)
        } onCancel: {
            Task { @MainActor [weak self] in
                guard let self, self.micID == id else { return }
                self.stopMicrophone()
            }
        }
    }

    private func beginMicrophone(id: UUID, locale: CaptureLanguage) async {
        status = "Requesting microphone and on-device speech access…"
        do {
            try Task.checkCancellation()
            guard await authorization.microphone() else {
                throw CaptureFailure.message("Allow Microphone for NEXUS AI in System Settings → Privacy & Security.")
            }
            try Task.checkCancellation()
            guard micID == id else { return }
            try await authorizeSpeech()
            try Task.checkCancellation()
            guard micID == id else { return }
            let speech = try speechStream(locale, source: TranscriptLine.microphone, id: id)
            let input = MicrophoneInput()
            micSpeech = speech
            microphone = input
            try await input.start(speech) { [weak self] in
                Task { @MainActor in
                    guard let self, self.micID == id else { return }
                    self.stopMicrophone()
                    self.status = "Microphone configuration changed. Start capture to use the selected input."
                }
            }
            try Task.checkCancellation()
            guard micID == id else {
                input.stop()
                return
            }
            isMicrophoneActive = true
            status = "Microphone transcription is active."
        } catch {
            if micID == id {
                stopMicrophone()
                if !(error is CancellationError) { status = error.localizedDescription }
            }
        }
    }

    public func chooseScreen(includeSystemAudio: Bool = false, locale: CaptureLanguage = .automatic) async {
        guard screenID == nil, !Task.isCancelled else { return }
        let id = UUID()
        screenID = id
        await withTaskCancellationHandler {
            await requestScreen(id: id, includeSystemAudio: includeSystemAudio, locale: locale)
        } onCancel: {
            Task { @MainActor [weak self] in
                guard let self, self.screenID == id else { return }
                self.stopScreen()
            }
        }
    }

    private func requestScreen(id: UUID, includeSystemAudio: Bool, locale: CaptureLanguage) async {
        guard !Task.isCancelled, screenID == id else { return }
        if includeSystemAudio {
            do {
                try await authorizeSpeech()
                try Task.checkCancellation()
                guard screenID == id else { return }
                screenSpeech = try speechStream(locale, source: TranscriptLine.systemAudio, id: id)
            } catch {
                if screenID == id {
                    stopScreen()
                    if !(error is CancellationError) { status = error.localizedDescription }
                }
                return
            }
        }
        let picker = SCContentSharingPicker.shared
        var configuration = SCContentSharingPickerConfiguration()
        configuration.allowedPickerModes = [.singleWindow, .singleDisplay, .singleApplication]
        configuration.allowsChangingSelectedContent = false
        if let bundle = Bundle.main.bundleIdentifier { configuration.excludedBundleIDs = [bundle] }
        picker.defaultConfiguration = configuration
        let observer = SelectionObserver(select: { [weak self] filter, existing in
            Task { @MainActor in
                guard let self, self.screenID == id, self.stream == nil, existing == nil else { return }
                await self.beginScreen(filter, id: id)
            }
        }, cancel: { [weak self] in
            Task { @MainActor in
                guard let self, self.screenID == id, self.stream == nil else { return }
                self.stopScreen()
                self.status = "Screen selection cancelled."
            }
        }, fail: { [weak self] error in
            Task { @MainActor in
                guard let self, self.screenID == id else { return }
                self.stopScreen()
                self.status = error
            }
        })
        self.observer = observer
        picker.add(observer)
        picker.isActive = true
        status = "Choose the window, application, or display you have permission to share."
        picker.present()
    }

    private func beginScreen(_ filter: SCContentFilter, id: UUID) async {
        let configuration = SCStreamConfiguration()
        let size = filter.contentRect.size
        guard size.width > 0, size.height > 0 else { stopScreen(); status = "The selected source has no visible area."; return }
        let scale = min(CGFloat(filter.pointPixelScale), 2560 / max(size.width, size.height))
        configuration.width = max(2, Int(size.width * scale) / 2 * 2)
        configuration.height = max(2, Int(size.height * scale) / 2 * 2)
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 2)
        configuration.queueDepth = 3
        configuration.showsCursor = false
        configuration.capturesAudio = screenSpeech != nil
        configuration.excludesCurrentProcessAudio = true
        configuration.sampleRate = 16_000
        configuration.channelCount = 1
        let channel = ScreenChannel(audio: screenSpeech, region: region, revision: revision, reading: { [weak self] reading, revision in
            Task { @MainActor in
                guard let self, self.screenID == id, self.revision == revision else { return }
                self.screenText = reading.text; self.screenSummary = reading.summary
                self.lastOCRMilliseconds = reading.milliseconds
            }
        }, warning: { [weak self] warning, revision in
            Task { @MainActor in
                guard let self, self.screenID == id, self.revision == revision else { return }
                self.screenText = ""
                self.screenSummary = ""
                self.status = warning
            }
        }, ended: { [weak self] error in
            Task { @MainActor in
                guard let self, self.screenID == id else { return }
                self.stopScreen(); self.status = "Screen capture ended: " + error
            }
        })
        let stream = SCStream(filter: filter, configuration: configuration, delegate: channel)
        self.stream = stream
        self.channel = channel
        do {
            try stream.addStreamOutput(channel, type: .screen, sampleHandlerQueue: channel.screenQueue)
            if configuration.capturesAudio { try stream.addStreamOutput(channel, type: .audio, sampleHandlerQueue: channel.audioQueue) }
            try await stream.startCapture()
            guard self.screenID == id else { try? await stream.stopCapture(); return }
            isScreenActive = true
            isSystemAudioActive = configuration.capturesAudio
            status = configuration.capturesAudio ? "Screen analysis and system-audio transcription are active." : "Screen analysis is active."
        } catch {
            if screenID == id { stopScreen(); status = error.localizedDescription }
        }
    }

    private func speechStream(_ language: CaptureLanguage, source: String, id: UUID) throws -> SpeechStream {
        try SpeechStream(language: language) { [weak self] event in
            Task { @MainActor in
                guard let self, (source == TranscriptLine.microphone ? self.micID : self.screenID) == id else { return }
                switch event {
                case .level(let level):
                    self.levels[source] = level
                    self.audioLevel = self.levels.values.max() ?? 0
                case .warning(let text): self.status = text
                case .text(let text): self.receive(text, source: source)
                }
            }
        }
    }

    /// Applies one recognizer update. Internal so tests can feed speech without a microphone.
    func receive(_ update: TranscriptUpdate, source: String) {
        if clearedSegments.contains(update.segment) {
            if update.final {
                clearedSegments.remove(update.segment)
            }
            return
        }
        // Work on a copy and publish once, so observers never see 65 lines or a half-updated line.
        var updated = lines
        if let index = updated.firstIndex(where: { $0.id == update.segment }) {
            guard !updated[index].isFinal else {
                return
            }
            updated[index].text = update.text
            updated[index].isFinal = update.final
        } else {
            updated.append(TranscriptLine(id: update.segment, source: source, text: update.text, isFinal: update.final))
        }
        if updated.count > 64 {
            updated.removeFirst(updated.count - 64)
        }
        lines = updated
        transcript = String(updated.map(\.rendered).joined(separator: "\n").suffix(16_000))
        detectedLanguage = update.language
        if update.final && Self.resemblesQuestion(update.text) {
            questionCount += 1
        }
    }

    static func resemblesQuestion(_ text: String) -> Bool {
        SpokenQuestion.resembles(text)
    }

    /// Normalized Vision coordinates, with origin at bottom left. Narrowing the region clears the
    /// prior preview immediately, before a new frame or a previously running OCR request can arrive.
    public func setRegion(_ rect: CGRect) {
        discardImage()
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        region = rect.isInfinite || !rect.minX.isFinite || !rect.minY.isFinite ? .null : rect.intersection(unit)
        revision += 1
        screenText = ""; screenSummary = ""; lastOCRMilliseconds = 0
        channel?.setRegion(region, revision: revision)
    }

    /// Take a still for review. Capturing a still alone never sends it to a provider.
    public func freezeImage() {
        discardImage()
        guard isScreenActive, let id = screenID, let channel else { status = "Select a screen source first."; return }
        let token = freezeID
        let requestedRevision = revision
        channel.freeze(revision: requestedRevision) { [weak self] image in
            Task { @MainActor in
                guard let self, self.screenID == id, self.freezeID == token, self.revision == requestedRevision else { return }
                self.frozenJPEG = image
                self.status = image == nil ? "A readable frame is not available yet." : "Review the image for private information before attaching it."
            }
        }
    }

    public func discardImage() {
        freezeID = UUID()
        frozenJPEG = nil
    }

    public func clearTranscript() {
        clearedSegments.formUnion(lines.filter { !$0.isFinal }.map(\.id))
        lines.removeAll()
        transcript = ""; detectedLanguage = ""; questionCount = 0
    }

    /// Marks `source`'s lines still being transcribed as final, publishing once. A stopped source
    /// gets no more recognizer updates, so their text is the last partial result for good.
    private func finishLines(from source: String) {
        guard lines.contains(where: { $0.source == source && !$0.isFinal }) else {
            return
        }
        var updated = lines
        for index in updated.indices where updated[index].source == source && !updated[index].isFinal {
            updated[index].isFinal = true
        }
        lines = updated
    }

    public func stopMicrophone() {
        micID = nil
        microphone?.stop(); microphone = nil
        micSpeech?.stop(); micSpeech = nil
        finishLines(from: TranscriptLine.microphone)
        isMicrophoneActive = false
        levels.removeValue(forKey: TranscriptLine.microphone)
        audioLevel = levels.values.max() ?? 0
        status = "Microphone capture stopped."
    }

    public func stopScreen() {
        discardImage()
        screenID = nil
        if let observer { SCContentSharingPicker.shared.remove(observer); SCContentSharingPicker.shared.isActive = false }
        observer = nil
        let old = stream
        channel?.close()
        stream = nil; channel = nil
        if let old { Task { try? await old.stopCapture() } }
        screenSpeech?.stop(); screenSpeech = nil
        finishLines(from: TranscriptLine.systemAudio)
        isScreenActive = false; isSystemAudioActive = false
        levels.removeValue(forKey: TranscriptLine.systemAudio)
        audioLevel = levels.values.max() ?? 0
        screenText = ""; screenSummary = ""; lastOCRMilliseconds = 0
        status = "Screen capture stopped."
    }

    public func stopAll() {
        stopMicrophone(); stopScreen()
        status = "Capture is off."
    }
}
