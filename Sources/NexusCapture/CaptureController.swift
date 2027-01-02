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
    /// Gets the picker's error itself, so the status line can word it (`ScreenCaptureErrorText`, CAP-13).
    let fail: @Sendable (Error) -> Void
    init(
        select: @escaping @Sendable (SCContentFilter, SCStream?) -> Void,
        cancel: @escaping @Sendable () -> Void,
        fail: @escaping @Sendable (Error) -> Void
    ) {
        self.select = select
        self.cancel = cancel
        self.fail = fail
    }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) { cancel() }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) { select(filter, stream) }
    func contentSharingPickerStartDidFailWithError(_ error: Error) {
        fail(error)
    }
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
    /// Gets the stream's error itself, so the status line can word it (`ScreenCaptureErrorText`, CAP-13).
    private let ended: @Sendable (Error) -> Void
    private var lastFailure: Double = -.infinity
    private var latestBuffer: CVPixelBuffer?
    private var isClosed = false
    /// The check of `latestBuffer` for a change the pacing held back. Used only on `screenQueue`.
    private let recheck = FrameRecheck()

    init(
        audio: SpeechStream?,
        region: CGRect,
        revision: Int,
        reading: @escaping @Sendable (ScreenReading, Int) -> Void,
        warning: @escaping @Sendable (String, Int) -> Void,
        ended: @escaping @Sendable (Error) -> Void
    ) {
        self.audio = audio
        self.region = region
        self.revision = revision
        self.reading = reading
        self.warning = warning
        self.ended = ended
    }

    func setRegion(_ rect: CGRect, revision: Int) {
        regionLock.withLock { region = rect; self.revision = revision }
        screenQueue.async {
            if let frame = self.latestBuffer { self.analyze(frame) }
        }
    }

    /// Paces reading at the rate the user chose (`OCRPacing`), and checks the latest frame again
    /// under it, so a change held back under the old rate is read when the new one allows.
    func setRate(_ rate: ScreenAnalysisRate) {
        screenQueue.async {
            self.reader.pace(at: rate)
            if let frame = self.latestBuffer {
                self.analyze(frame)
            }
        }
    }

    func close() {
        regionLock.withLock { isClosed = true }
        screenQueue.async {
            self.latestBuffer = nil
            self.reader.reset()
            self.recheck.cancel()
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
        // A change the pacing held back is read when it is due, even if no newer frame arrives.
        recheck.replace(at: reader.recheckAt, on: screenQueue) { [weak self] in
            guard let self, let frame = self.latestBuffer else {
                return
            }
            self.analyze(frame)
        }
    }
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        ended(error)
    }
}

@MainActor
public final class CaptureController: ObservableObject {
    @Published public private(set) var transcript = ""
    /// The utterances behind `transcript`, oldest first, at most `lineLimit`.
    @Published public private(set) var lines: [TranscriptLine] = []
    /// The most lines kept.
    static let lineLimit = 64
    /// OCR text from the selected region. Tests set it through `@testable import`.
    @Published public internal(set) var screenText = ""
    @Published public private(set) var screenSummary = ""
    /// The still the user froze for review. Tests set it through `@testable import`.
    @Published public internal(set) var frozenJPEG: Data?
    @Published public private(set) var status = "Capture is off."
    /// The microphone is being transcribed. Tests set it through `@testable import`.
    @Published public internal(set) var isMicrophoneActive = false
    /// The chosen source is being read. Tests set it through `@testable import`.
    @Published public internal(set) var isScreenActive = false
    /// The microphone was paused: nothing is recorded, the transcript is kept, and
    /// `resumeMicrophone` starts it again.
    @Published public private(set) var isMicrophonePaused = false
    /// Screen analysis was paused: the stream is stopped, the chosen source and the transcript are
    /// kept, and `resumeScreen` reads the same source again without the picker.
    @Published public private(set) var isScreenPaused = false
    @Published public private(set) var isSystemAudioActive = false
    @Published public private(set) var audioLevel: Double = 0
    @Published public private(set) var detectedLanguage = ""
    @Published public private(set) var questionCount = 0
    /// How long the latest screen reading took. Tests set it through `@testable import`.
    @Published public internal(set) var lastOCRMilliseconds: Double = 0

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
    /// The source chosen in the picker, kept while it is read or paused.
    private var screenFilter: SCContentFilter?
    /// Gives the running stream rate changes, in order; nil while no stream runs.
    private var rateUpdates: StreamRateUpdates?
    private var region = CGRect(x: 0, y: 0, width: 1, height: 1)
    private var revision = 0
    private var freezeID = UUID()
    /// Lines removed by clearing the transcript or by the line limit, whose later updates are ignored: segment
    /// to source (CAP-15). A line removed while still being transcribed stays here after its segment's final
    /// update, since a stale partial update can still arrive after the final one (CAP-6). A line removed after
    /// its final update is here too: the decoder sends nothing for a segment after its final update, so any later
    /// update of it is such a stale one, and it would otherwise come back as a new partial line at the end. An
    /// entry goes when its source stops, since a stopped source's recognizer updates are dropped before they
    /// reach `receive`. (A stopped source's lines can still be trimmed or cleared; their entries, which no update
    /// can match, go at that source's next stop or are pushed out of `finishedSegments`.) The lines removed after
    /// their final update are also in `finishedSegments`, which keeps at most `finishedSegmentLimit` of them; so
    /// the entries are at most that many plus the lines that were partial when the transcript was cleared or
    /// trimmed during their source's run.
    private var ignoredSegments: [UUID: String] = [:]
    /// The entries of `ignoredSegments` made for lines removed after their final update, oldest first.
    private var finishedSegments: [UUID] = []
    /// The most lines removed after their final update that are remembered. Clearing removes at most
    /// `lineLimit` lines, so forgetting one needs at least `lineLimit` more lines heard after it was removed,
    /// and its stale update would have to arrive after all of theirs.
    static let finishedSegmentLimit = 2 * lineLimit
    /// The number of the newest update applied to each line still being transcribed (CAP-6).
    private var newestUpdates: [UUID: UInt64] = [:]
    private var levels: [String: Double] = [:]

    /// How often the chosen source is read. A change applies to a running stream at once.
    public var screenAnalysisRate = ScreenAnalysisRate.standard {
        didSet {
            if screenAnalysisRate != oldValue {
                updateRunningStream()
            }
        }
    }

    public init() { authorization = .system }

    init(authorization: CaptureAuthorization) { self.authorization = authorization }

    private func authorizeSpeech() async throws {
        guard await authorization.speech() else {
            throw CaptureFailure.message("Allow Speech Recognition for NEXUS AI in System Settings → Privacy & Security.")
        }
    }

    public func startMicrophone(locale: CaptureLanguage = .automatic) async {
        guard micID == nil, !Task.isCancelled else { return }
        // A start replaces a pause.
        isMicrophonePaused = false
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
        // Choosing again replaces a paused source and its picker session.
        if isScreenPaused {
            stopScreen()
        }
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
            guard await prepareSystemAudio(id: id, locale: locale) else {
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
                self.failScreen(error)
            }
        })
        self.observer = observer
        picker.add(observer)
        picker.isActive = true
        status = "Choose the window, application, or display you have permission to share."
        picker.present()
    }

    /// Authorizes speech and makes the system-audio recognizer for the screen start `id`. False
    /// when the start must not go on: it was stopped or replaced, or speech failed, which stops it.
    private func prepareSystemAudio(id: UUID, locale: CaptureLanguage) async -> Bool {
        do {
            try await authorizeSpeech()
            try Task.checkCancellation()
            guard screenID == id else {
                return false
            }
            screenSpeech = try speechStream(locale, source: TranscriptLine.systemAudio, id: id)
            return true
        } catch {
            if screenID == id {
                stopScreen()
                if !(error is CancellationError) {
                    status = error.localizedDescription
                }
            }
            return false
        }
    }

    /// What ScreenCaptureKit is asked for, at the current screen-analysis rate. Nil when the
    /// source has no visible area.
    func streamConfiguration(contentSize: CGSize, pointPixelScale: CGFloat,
                             capturesAudio: Bool) -> SCStreamConfiguration? {
        ScreenStreamSettings.configuration(contentSize: contentSize, pointPixelScale: pointPixelScale,
                                           rate: screenAnalysisRate, capturesAudio: capturesAudio)
    }

    private func beginScreen(_ filter: SCContentFilter, id: UUID) async {
        let startedRate = screenAnalysisRate
        guard let configuration = streamConfiguration(contentSize: filter.contentRect.size,
                                                      pointPixelScale: CGFloat(filter.pointPixelScale),
                                                      capturesAudio: screenSpeech != nil) else {
            stopScreen()
            status = "The selected source has no visible area."
            return
        }
        screenFilter = filter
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
                self.failScreen(error, ended: true)
            }
        })
        // OCR keeps to the chosen rate even while the stream runs at another (`StreamRateUpdates`).
        channel.setRate(screenAnalysisRate)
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
            let updates = rateUpdates(for: stream, filter: filter, capturesAudio: configuration.capturesAudio,
                                      startedAt: startedRate, id: id)
            rateUpdates = updates
            // A rate chosen while the stream was starting is applied now.
            updates.request(screenAnalysisRate)
        } catch {
            if screenID == id {
                failScreen(error)
            }
        }
    }

    /// Stops the screen start, or the stream when `ended` is true, and says why on the status line:
    /// in plain words for a refused screen recording permission, and in the error's own words
    /// otherwise (`ScreenCaptureErrorText`, CAP-13). Internal so tests can show a failure without
    /// ScreenCaptureKit.
    func failScreen(_ error: Error, ended: Bool = false) {
        stopScreen()
        status = ScreenCaptureErrorText.status(for: error, ended: ended)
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
        if ignoredSegments[update.segment] != nil {
            return
        }
        // Updates reach the main actor through separate tasks, which may run out of order. An older
        // one never replaces the newer text of its segment (CAP-6).
        //
        // Only the decoder (`SpeechStream`) makes updates in the app, and it numbers every one from 1. An
        // update without a number (0) comes from a caller that applies its updates in order on the main actor,
        // as tests do, so 0 is never below a recorded 0 and such updates are applied as they arrive, as before
        // CAP-6. An unnumbered update after a numbered one of the same segment counts as older and is dropped.
        if let newest = newestUpdates[update.segment], update.sequence < newest {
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
        trim(&updated)
        if update.final {
            newestUpdates.removeValue(forKey: update.segment)
        } else {
            newestUpdates[update.segment] = update.sequence
        }
        if newestUpdates.count > 64 {
            let open = Set(updated.filter { !$0.isFinal }.map(\.id))
            newestUpdates = newestUpdates.filter { open.contains($0.key) }
        }
        lines = updated
        transcript = String(updated.map(\.rendered).joined(separator: "\n").suffix(16_000))
        detectedLanguage = update.language
        if update.final && SpokenQuestion.resembles(update.text) {
            questionCount += 1
        }
    }

    /// Keeps at most `lineLimit` lines by removing the oldest final lines (CAP-15). A line still being
    /// transcribed keeps its place, so its later updates and its final text land there, not at the end. A line
    /// stays partial for at most about 42 s (the speech gate's 40 s cap and the 2 s completion timer), and each
    /// source has one open utterance and the few still closing, so normally only a handful are partial. Only if
    /// more than `lineLimit` lines were partial at once would the oldest of those go too; their segments'
    /// updates are then ignored until their source stops, final and stale ones alike, so such a line does not
    /// come back. The newest line, the one just added, always stays. A removed final line is remembered
    /// (`ignoreFinished`), so a stale partial update of it that arrives later (CAP-6) does not add it again.
    private func trim(_ updated: inout [TranscriptLine]) {
        var excess = updated.count - Self.lineLimit
        guard excess > 0 else {
            return
        }
        var kept: [TranscriptLine] = []
        kept.reserveCapacity(updated.count)
        for (index, line) in updated.enumerated() {
            if excess > 0 && line.isFinal && index < updated.count - 1 {
                excess -= 1
                ignoreFinished(line)
            } else {
                kept.append(line)
            }
        }
        // Every final line but the newest is gone by now, so the oldest lines left are partial.
        for line in kept.prefix(excess) {
            ignoredSegments[line.id] = line.source
            newestUpdates.removeValue(forKey: line.id)
        }
        kept.removeFirst(excess)
        updated = kept
    }

    /// Ignores the later updates of `line`, removed after its final update, until its source stops or
    /// `finishedSegmentLimit` lines removed after it push it out, the oldest first.
    private func ignoreFinished(_ line: TranscriptLine) {
        ignoredSegments[line.id] = line.source
        finishedSegments.append(line.id)
        if finishedSegments.count > Self.finishedSegmentLimit {
            let oldest = finishedSegments.removeFirst()
            ignoredSegments.removeValue(forKey: oldest)
        }
    }

    /// How many segments' updates are being ignored. For tests.
    var ignoredSegmentCount: Int {
        ignoredSegments.count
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

    /// Empties the transcript. The removed lines' later updates are ignored (`ignoredSegments`), so a line
    /// does not come back, whether it was still being transcribed or already final (CAP-15).
    public func clearTranscript() {
        for line in lines {
            if line.isFinal {
                ignoreFinished(line)
            } else {
                ignoredSegments[line.id] = line.source
            }
        }
        newestUpdates.removeAll()
        lines.removeAll()
        transcript = ""; detectedLanguage = ""; questionCount = 0
    }

    /// Marks `source`'s lines still being transcribed as final, publishing once. A stopped source
    /// gets no more recognizer updates, so their text is the last partial result for good.
    private func finishLines(from source: String) {
        // No update of a stopped source reaches `receive` any more, so its ignored segments are forgotten now,
        // and their places in `finishedSegments` go to the other source's (CAP-15).
        ignoredSegments = ignoredSegments.filter { $0.value != source }
        finishedSegments.removeAll { ignoredSegments[$0] == nil }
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
        releaseMicrophone()
        isMicrophonePaused = false
        status = "Microphone capture stopped."
    }

    public func stopScreen() {
        releaseScreenStream()
        if let observer {
            SCContentSharingPicker.shared.remove(observer)
            SCContentSharingPicker.shared.isActive = false
        }
        observer = nil
        screenFilter = nil
        isScreenPaused = false
        status = "Screen capture stopped."
    }

    // MARK: Pause and resume

    /// Pauses a running microphone: the input and its recognizer stop, so nothing is recorded,
    /// and the transcript is kept. A start still waiting for a prompt is not paused; stop it.
    public func pauseMicrophone() {
        guard isMicrophoneActive else {
            return
        }
        releaseMicrophone()
        isMicrophonePaused = true
        status = "Microphone paused. The transcript is kept."
    }

    /// Starts a paused microphone again through the start path, which checks the permissions again;
    /// macOS asks only for one not yet granted. Does nothing unless it is paused. The caller checks
    /// the session's consent first (M3).
    public func resumeMicrophone(locale: CaptureLanguage = .automatic) async {
        guard isMicrophonePaused else {
            return
        }
        await startMicrophone(locale: locale)
    }

    /// Pauses screen analysis: the stream and its system-audio recognizer stop, the screen text and
    /// a frozen image are cleared, and the chosen source and the transcript are kept. The transcript
    /// includes the lines already heard from system audio, which can still be attached, as the status
    /// line says. A source still being chosen is not paused; stop it.
    ///
    /// The system picker stays active and its observer registered while paused: the kept source came
    /// from that picker session, and `resumeScreen` reads it again without asking. The observer's
    /// events carry the old stream's ID, so a picker change while paused is ignored. Whether macOS
    /// needs the picker active to read the kept source again has not been checked on a real share.
    public func pauseScreen() {
        guard isScreenActive else {
            return
        }
        releaseScreenStream()
        isScreenPaused = true
        status = "Screen analysis paused. The chosen source and the transcript, including system-audio lines, "
            + "are kept."
    }

    /// Reads the paused source again, without the picker, with system audio when asked. Does nothing
    /// unless it is paused. The caller checks the session's consent first (M3).
    public func resumeScreen(includeSystemAudio: Bool = false, locale: CaptureLanguage = .automatic) async {
        guard isScreenPaused, screenID == nil, !Task.isCancelled else {
            return
        }
        isScreenPaused = false
        let id = UUID()
        screenID = id
        await withTaskCancellationHandler {
            await restartScreen(id: id, includeSystemAudio: includeSystemAudio, locale: locale)
        } onCancel: {
            Task { @MainActor [weak self] in
                guard let self, self.screenID == id else {
                    return
                }
                self.stopScreen()
            }
        }
    }

    private func restartScreen(id: UUID, includeSystemAudio: Bool, locale: CaptureLanguage) async {
        guard let filter = screenFilter else {
            stopScreen()
            status = "Choose the window, application, or display again."
            return
        }
        if includeSystemAudio {
            guard await prepareSystemAudio(id: id, locale: locale) else {
                return
            }
        }
        guard screenID == id, !Task.isCancelled else {
            return
        }
        await beginScreen(filter, id: id)
    }

    /// Gives a running stream the current screen-analysis rate, after any change still being applied
    /// (`StreamRateUpdates`). A stream still starting gets it once it runs, and a paused or stopped
    /// source when it starts. Its OCR pacing takes the rate at once, even if the stream refuses it.
    private func updateRunningStream() {
        rateUpdates?.request(screenAnalysisRate)
        channel?.setRate(screenAnalysisRate)
    }

    /// The rate updates for `stream`, which started at `rate`. A failed change leaves the stream at
    /// its rate before and says so in the status line. Not checked on a real share: a failure of
    /// `SCStream.updateConfiguration` has never been seen, and no test reaches this closure.
    private func rateUpdates(for stream: SCStream, filter: SCContentFilter, capturesAudio: Bool,
                             startedAt rate: ScreenAnalysisRate, id: UUID) -> StreamRateUpdates {
        StreamRateUpdates(startedAt: rate) { [weak self] rate in
            guard let configuration = ScreenStreamSettings.configuration(
                contentSize: filter.contentRect.size, pointPixelScale: CGFloat(filter.pointPixelScale),
                rate: rate, capturesAudio: capturesAudio
            ) else {
                return
            }
            do {
                try await stream.updateConfiguration(configuration)
            } catch {
                if let self, self.screenID == id {
                    self.status = "The new screen analysis rate applies when screen analysis starts again: "
                        + error.localizedDescription
                }
                throw error
            }
        }
    }

    /// Stops the microphone's input and recognizer, and finishes its lines.
    private func releaseMicrophone() {
        micID = nil
        microphone?.stop()
        microphone = nil
        micSpeech?.stop()
        micSpeech = nil
        finishLines(from: TranscriptLine.microphone)
        isMicrophoneActive = false
        levels.removeValue(forKey: TranscriptLine.microphone)
        audioLevel = levels.values.max() ?? 0
    }

    /// Stops the screen stream and its system-audio recognizer, finishes their lines, and clears
    /// the screen text and a frozen image. The picker session and the chosen source are kept.
    private func releaseScreenStream() {
        discardImage()
        screenID = nil
        rateUpdates?.end()
        rateUpdates = nil
        let old = stream
        channel?.close()
        stream = nil
        channel = nil
        if let old {
            Task {
                try? await old.stopCapture()
            }
        }
        screenSpeech?.stop()
        screenSpeech = nil
        finishLines(from: TranscriptLine.systemAudio)
        isScreenActive = false
        isSystemAudioActive = false
        levels.removeValue(forKey: TranscriptLine.systemAudio)
        audioLevel = levels.values.max() ?? 0
        screenText = ""
        screenSummary = ""
        lastOCRMilliseconds = 0
    }

    public func stopAll() {
        stopMicrophone(); stopScreen()
        status = "Capture is off."
    }
}
