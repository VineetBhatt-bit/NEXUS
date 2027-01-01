// Copyright (c) 2026 Vineet Bhatt
//
// Test doubles for the app's view models. Nothing here touches the user's Keychain,
// Application Support folder, preferences, Ollama, the network, the microphone, the speech
// recognizer or the screen picker. Tests that use them are mocked unit tests, not end-to-end
// checks.
//
// Every gate gives up after `gateDeadline` and records that it did, so a test that never
// releases one fails in tearDown instead of hanging the run.
import AppKit
import CryptoKit
import Foundation
import NexusCapture
import NexusStorage
import XCTest
@testable import NexusDesktop
// For `LocalModel`'s internal initialiser.
@testable import NexusIntelligence
// For `VerificationReport`'s internal initialiser.
@testable import NexusVerification

let gateDeadline: UInt64 = 5_000_000_000

/// An in-memory vault key.
final class MemoryKeys: VaultKeySource, @unchecked Sendable {
    // `lock` guards `key`.
    private let lock = NSLock()
    private var key: SymmetricKey?

    var stored: SymmetricKey? {
        get { lock.withLock { key } }
        set { lock.withLock { key = newValue } }
    }

    func existingKey() throws -> SymmetricKey? {
        stored
    }

    func createKey() throws -> SymmetricKey {
        let created = SymmetricKey(size: .bits256)
        stored = created
        return created
    }

    func deleteKey() throws {
        stored = nil
    }
}

/// A vault service backed by a temporary file and `MemoryKeys`.
///
/// - Failures can be injected.
/// - `openGate` holds `open()`, and `keyStateGate` holds `keyIsAbsent()`, until the test
///   signals them.
/// - `storeGate` wraps every opened store, so that one of its operations can be held.
final class TestVaultService: VaultService, @unchecked Sendable {
    let url: URL
    let keys = MemoryKeys()
    // `lock` guards every underscored property.
    private let lock = NSLock()
    private var _openFailure: Error?
    private var _eraseFailure: Error?
    private var _keyStateFailure: Error?
    private var _openGate: DispatchSemaphore?
    private var _keyStateGate: DispatchSemaphore?
    private var _storeGate: StoreGate?
    private var _openCount = 0
    private var _eraseCount = 0
    private var _keyStateCount = 0
    private var _gateTimedOut = false

    init(url: URL) {
        self.url = url
    }

    var openFailure: Error? {
        get { lock.withLock { _openFailure } }
        set { lock.withLock { _openFailure = newValue } }
    }
    var eraseFailure: Error? {
        get { lock.withLock { _eraseFailure } }
        set { lock.withLock { _eraseFailure = newValue } }
    }
    var keyStateFailure: Error? {
        get { lock.withLock { _keyStateFailure } }
        set { lock.withLock { _keyStateFailure = newValue } }
    }
    var openGate: DispatchSemaphore? {
        get { lock.withLock { _openGate } }
        set { lock.withLock { _openGate = newValue } }
    }
    var keyStateGate: DispatchSemaphore? {
        get { lock.withLock { _keyStateGate } }
        set { lock.withLock { _keyStateGate = newValue } }
    }
    var storeGate: StoreGate? {
        get { lock.withLock { _storeGate } }
        set { lock.withLock { _storeGate = newValue } }
    }
    var openCount: Int { lock.withLock { _openCount } }
    var eraseCount: Int { lock.withLock { _eraseCount } }
    var keyStateCount: Int { lock.withLock { _keyStateCount } }
    /// `openGate` or `keyStateGate` gave up waiting.
    var gateTimedOut: Bool { lock.withLock { _gateTimedOut } }

    private func pass(_ gate: DispatchSemaphore?) throws {
        guard let gate, gate.wait(timeout: .now() + .nanoseconds(Int(gateDeadline))) == .timedOut else { return }
        lock.withLock { _gateTimedOut = true }
        throw StorageError.database("A test gate was never signalled.")
    }

    func open() throws -> any SessionStore {
        lock.withLock { _openCount += 1 }
        try pass(openGate)
        if let failure = openFailure {
            throw failure
        }
        let vault = try Vault.open(at: url, keys: keys)
        if let storeGate {
            return GatedStore(vault: vault, gate: storeGate)
        }
        return vault
    }

    func erase() throws {
        lock.withLock { _eraseCount += 1 }
        if let failure = eraseFailure {
            // Like `Vault.erase`, an incomplete erase has already destroyed the key.
            if let storage = failure as? StorageError, case .eraseIncomplete = storage {
                try keys.deleteKey()
            }
            throw failure
        }
        try Vault.erase(at: url, keys: keys)
    }

    func keyIsAbsent() throws -> Bool {
        lock.withLock { _keyStateCount += 1 }
        try pass(keyStateGate)
        if let failure = keyStateFailure {
            throw failure
        }
        return try keys.existingKey() == nil
    }
}

/// Holds one kind of store operation until the test releases it: either before it runs,
/// or after it has finished but before its caller sees the result.
actor StoreGate {
    enum Operation: Sendable {
        case save, sessions, saveProfile, profile, delete, expire
    }

    enum Point: Sendable {
        case before, after
    }

    private var held: (operation: Operation, point: Point)?
    private var waiting: [UUID: CheckedContinuation<Void, Never>] = [:]
    /// A waiter was let go by the deadline, not by the test.
    private(set) var timedOut = false

    /// An operation is waiting at the gate.
    var isHolding: Bool {
        !waiting.isEmpty
    }

    func hold(_ operation: Operation, _ point: Point) {
        held = (operation, point)
    }

    func release() {
        held = nil
        let resumed = waiting.values
        waiting = [:]
        for continuation in resumed {
            continuation.resume()
        }
    }

    func pass(_ operation: Operation, _ point: Point) async {
        guard let held, held.operation == operation, held.point == point else { return }
        let id = UUID()
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: gateDeadline)
            await self?.expire(id)
        }
        await withCheckedContinuation { waiting[id] = $0 }
    }

    private func expire(_ id: UUID) {
        guard let continuation = waiting.removeValue(forKey: id) else { return }
        timedOut = true
        continuation.resume()
    }
}

/// A real vault whose operations pass a `StoreGate` before and after they run.
final class GatedStore: SessionStore {
    private let vault: Vault
    private let gate: StoreGate

    init(vault: Vault, gate: StoreGate) {
        self.vault = vault
        self.gate = gate
    }

    private func gated<T: Sendable>(_ operation: StoreGate.Operation, _ body: () async throws -> T) async throws -> T {
        await gate.pass(operation, .before)
        let result = try await body()
        await gate.pass(operation, .after)
        return result
    }

    func save(_ entry: SessionEntry) async throws {
        try await gated(.save) { try await vault.save(entry) }
    }

    func sessions() async throws -> SessionHistory {
        try await gated(.sessions) { try await vault.sessions() }
    }

    func saveProfile(_ text: String) async throws {
        try await gated(.saveProfile) { try await vault.saveProfile(text) }
    }

    func profile() async throws -> String {
        try await gated(.profile) { try await vault.profile() }
    }

    func delete(_ id: UUID) async throws {
        try await gated(.delete) { try await vault.delete(id) }
    }

    func expire(before date: Date) async throws {
        try await gated(.expire) { try await vault.expire(before: date) }
    }

    // The job description is not gated: no test holds it.
    func saveJobDescription(_ text: String) async throws {
        try await vault.saveJobDescription(text)
    }

    func jobDescription() async throws -> String {
        try await vault.jobDescription()
    }
}

/// An inference engine that records requests and answers at once. Its model inventory
/// can be set, or made to fail.
actor FakeEngine: AnswerEngine {
    private(set) var requests: [InterviewRequest] = []
    /// The settings each request came with, in the same order as `requests`.
    private(set) var configurations: [InferenceConfiguration] = []
    private(set) var cacheClears = 0
    private(set) var inventoryCalls = 0
    private var reply = "fake answer"
    private var routeLabel = "Fake · model"
    /// The sources the route reports. Nil reports everything the request holds.
    private var routeSources: Set<ContextSource>?
    private var reportsRoute = true
    private var failure: Error?
    private var models: [LocalModel] = []
    private var inventoryFailure: Error?

    static func model(_ name: String) -> LocalModel {
        LocalModel(name: name, size: 1_000_000, supportsVision: false)
    }

    func set(models: [LocalModel]) {
        self.models = models
    }

    func set(inventoryFailure: Error?) {
        self.inventoryFailure = inventoryFailure
    }

    func set(reply: String) {
        self.reply = reply
    }

    func set(routeSources: Set<ContextSource>?) {
        self.routeSources = routeSources
    }

    func set(reportsRoute: Bool) {
        self.reportsRoute = reportsRoute
    }

    func set(routeLabel: String) {
        self.routeLabel = routeLabel
    }

    func set(failure: Error?) {
        self.failure = failure
    }

    func answer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                onEvent: @escaping InferenceEngine.EventHandler) async throws {
        requests.append(request)
        configurations.append(configuration)
        if let failure {
            throw failure
        }
        if reportsRoute {
            await onEvent(.route(InferenceRoute(label: routeLabel, isLocal: false,
                                                sources: routeSources ?? request.derivedSources)))
        }
        await onEvent(.token(reply))
    }

    func clearCache() async {
        cacheClears += 1
    }

    func localModels() async throws -> [LocalModel] {
        inventoryCalls += 1
        if let inventoryFailure {
            throw inventoryFailure
        }
        return models
    }
}

/// An API key store that records what it is asked to save, read and delete. Nothing reaches the
/// Keychain.
final class FakeKeyStore: APIKeyStore, @unchecked Sendable {
    struct Saved: Equatable {
        let key: String
        let endpoint: String
    }

    // `lock` guards every underscored property.
    private let lock = NSLock()
    private var _saved: [Saved] = []
    private var _reads: [String] = []
    private var _failure: Error?
    private var _deleteAllFailure: Error?
    private var _deleteAllCount = 0

    /// The saves since the last `deleteAllAPIKeys`, in order.
    var saved: [Saved] { lock.withLock { _saved } }
    /// The endpoints whose key was read, in order.
    var reads: [String] { lock.withLock { _reads } }
    var failure: Error? {
        get { lock.withLock { _failure } }
        set { lock.withLock { _failure = newValue } }
    }
    /// Thrown by `deleteAllAPIKeys`, which then deletes nothing.
    var deleteAllFailure: Error? {
        get { lock.withLock { _deleteAllFailure } }
        set { lock.withLock { _deleteAllFailure = newValue } }
    }
    /// How many times `deleteAllAPIKeys` was called, including calls that failed.
    var deleteAllCount: Int { lock.withLock { _deleteAllCount } }
    /// The keys stored now, by endpoint. An empty save removes an endpoint's key.
    var stored: [String: String] {
        lock.withLock {
            var keys: [String: String] = [:]
            for save in _saved {
                keys[save.endpoint] = save.key.isEmpty ? nil : save.key
            }
            return keys
        }
    }

    func deleteAllAPIKeys() throws {
        try lock.withLock {
            _deleteAllCount += 1
            if let _deleteAllFailure {
                throw _deleteAllFailure
            }
            _saved.removeAll()
        }
    }

    func saveAPIKey(_ key: String, endpoint: String) throws {
        if let failure {
            throw failure
        }
        lock.withLock { _saved.append(Saved(key: key, endpoint: endpoint)) }
    }

    func apiKey(endpoint: String) throws -> String {
        lock.withLock {
            _reads.append(endpoint)
            return _saved.last { $0.endpoint == endpoint }?.key ?? ""
        }
    }
}

/// An engine that streams "partial", then holds the rest of each answer until the test
/// releases that call. Calls are numbered from 0 in the order they arrive.
actor HeldEngine: AnswerEngine {
    /// The route each answer reports, and whether "partial" streams before the hold.
    private let route: String
    private let local: Bool
    private let streamsBeforeHold: Bool
    private var calls = 0
    private var released: Set<Int> = []
    private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
    /// A call was let go by the deadline, not by the test.
    private(set) var timedOut = false

    init(route: String = "Held · model", local: Bool = false, streamsBeforeHold: Bool = true) {
        self.route = route
        self.local = local
        self.streamsBeforeHold = streamsBeforeHold
    }

    func isHolding(_ call: Int = 0) -> Bool {
        waiting[call] != nil
    }

    func release(_ call: Int = 0) {
        released.insert(call)
        waiting.removeValue(forKey: call)?.resume()
    }

    func releaseAll() {
        for call in 0..<calls {
            release(call)
        }
    }

    func answer(_ request: InterviewRequest, configuration: InferenceConfiguration,
                onEvent: @escaping InferenceEngine.EventHandler) async throws {
        let call = calls
        calls += 1
        await onEvent(.route(InferenceRoute(label: route, isLocal: local, sources: request.derivedSources)))
        if streamsBeforeHold {
            await onEvent(.token("partial"))
        }
        if !released.contains(call) {
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: gateDeadline)
                await self?.expire(call)
            }
            await withCheckedContinuation { waiting[call] = $0 }
        }
        await onEvent(.token(" rest"))
    }

    private func expire(_ call: Int) {
        guard let continuation = waiting.removeValue(forKey: call) else { return }
        timedOut = true
        continuation.resume()
    }

    func clearCache() async {}

    func localModels() async throws -> [LocalModel] {
        []
    }
}

/// A code runner that runs nothing. It records each call and answers with
/// `report(forCall:)`. Calls listed in `held` wait until the test releases them.
actor FakeRunner: CodeRunner {
    struct Call: Sendable {
        let language: CodingLanguage
        let source: String
        let cases: [VerificationCase]
    }

    private(set) var calls: [Call] = []
    /// Whether each call's task was cancelled by the time it returned.
    private(set) var cancelled: [Bool] = []
    private var held: Set<Int> = []
    private var waiting: [Int: CheckedContinuation<Void, Never>] = [:]
    /// A call was let go by the deadline, not by the test.
    private(set) var timedOut = false

    static func report(forCall call: Int) -> VerificationReport {
        VerificationReport(status: .tested, summary: "Run \(call) passed", details: "", passedCases: 1,
                           totalCases: 1)
    }

    func hold(_ call: Int) {
        held.insert(call)
    }

    func isHolding(_ call: Int) -> Bool {
        waiting[call] != nil
    }

    func release(_ call: Int) {
        held.remove(call)
        waiting.removeValue(forKey: call)?.resume()
    }

    func releaseAll() {
        held = []
        let resumed = waiting.values
        waiting = [:]
        for continuation in resumed {
            continuation.resume()
        }
    }

    func verify(language: CodingLanguage, source: String, cases: [VerificationCase]) async -> VerificationReport {
        let call = calls.count
        calls.append(Call(language: language, source: source, cases: cases))
        if held.contains(call) {
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: gateDeadline)
                await self?.expire(call)
            }
            await withCheckedContinuation { waiting[call] = $0 }
        }
        cancelled.append(Task.isCancelled)
        return Self.report(forCall: call)
    }

    private func expire(_ call: Int) {
        guard let continuation = waiting.removeValue(forKey: call) else { return }
        timedOut = true
        continuation.resume()
    }
}

/// A capture service that captures nothing. It records each call and keeps the state the
/// workspace reads, as `CaptureController` would:
/// - a start makes its source active at once, or pending while `holdsStarts` is set, until
///   `finishPendingStarts()`;
/// - a stop clears its source, and a pending start that was stopped never becomes active,
///   as the controller abandons it;
/// - a pause makes a running source paused, and a resume makes a paused source active, or
///   pending while `holdsStarts` is set; either does nothing to a source in another state.
@MainActor
final class FakeCaptureService: CaptureService {
    enum Call: Equatable {
        case startMicrophone(CaptureLanguage)
        case chooseScreen(includeSystemAudio: Bool, locale: CaptureLanguage)
        case stopMicrophone
        case stopScreen
        case stopAll
        case pauseMicrophone
        case resumeMicrophone(CaptureLanguage)
        case pauseScreen
        case resumeScreen(includeSystemAudio: Bool, locale: CaptureLanguage)
    }

    private(set) var calls: [Call] = []
    private(set) var isMicrophoneActive = false
    private(set) var isMicrophonePending = false
    private(set) var isScreenActive = false
    private(set) var isScreenPending = false
    /// Starts stay pending, as while a permission prompt or the picker is showing.
    var holdsStarts = false
    private(set) var isMicrophonePaused = false
    private(set) var isScreenPaused = false
    var screenAnalysisRate = ScreenAnalysisRate.standard

    /// The starts recorded, of either source.
    var starts: [Call] {
        calls.filter {
            switch $0 {
            case .startMicrophone, .chooseScreen:
                return true
            default:
                return false
            }
        }
    }

    /// Whether any source is running or requested.
    var inUse: Bool {
        isMicrophoneActive || isMicrophonePending || isScreenActive || isScreenPending
    }

    func startMicrophone(locale: CaptureLanguage) async {
        calls.append(.startMicrophone(locale))
        if holdsStarts {
            isMicrophonePending = true
        } else {
            isMicrophoneActive = true
        }
    }

    func chooseScreen(includeSystemAudio: Bool, locale: CaptureLanguage) async {
        calls.append(.chooseScreen(includeSystemAudio: includeSystemAudio, locale: locale))
        if holdsStarts {
            isScreenPending = true
        } else {
            isScreenActive = true
        }
    }

    /// The prompts or the picker were answered: pending starts become active.
    func finishPendingStarts() {
        if isMicrophonePending {
            isMicrophonePending = false
            isMicrophoneActive = true
        }
        if isScreenPending {
            isScreenPending = false
            isScreenActive = true
        }
    }

    func stopMicrophone() {
        calls.append(.stopMicrophone)
        isMicrophoneActive = false
        isMicrophonePending = false
        isMicrophonePaused = false
    }

    func stopScreen() {
        calls.append(.stopScreen)
        isScreenActive = false
        isScreenPending = false
        isScreenPaused = false
    }

    func stopAll() {
        calls.append(.stopAll)
        isMicrophoneActive = false
        isMicrophonePending = false
        isScreenActive = false
        isScreenPending = false
        isMicrophonePaused = false
        isScreenPaused = false
    }

    func pauseMicrophone() {
        calls.append(.pauseMicrophone)
        if isMicrophoneActive {
            isMicrophoneActive = false
            isMicrophonePaused = true
        }
    }

    func resumeMicrophone(locale: CaptureLanguage) async {
        calls.append(.resumeMicrophone(locale))
        guard isMicrophonePaused else {
            return
        }
        isMicrophonePaused = false
        if holdsStarts {
            isMicrophonePending = true
        } else {
            isMicrophoneActive = true
        }
    }

    func pauseScreen() {
        calls.append(.pauseScreen)
        if isScreenActive {
            isScreenActive = false
            isScreenPaused = true
        }
    }

    func resumeScreen(includeSystemAudio: Bool, locale: CaptureLanguage) async {
        calls.append(.resumeScreen(includeSystemAudio: includeSystemAudio, locale: locale))
        guard isScreenPaused else {
            return
        }
        isScreenPaused = false
        if holdsStarts {
            isScreenPending = true
        } else {
            isScreenActive = true
        }
    }
}

/// Shared set-up: a temporary vault, an in-memory key, a fake capture service, and
/// UserDefaults kept in the same temporary folder rather than in ~/Library/Preferences.
@MainActor
class WorkspaceTestCase: XCTestCase {
    var directory: URL!
    var suiteName: String!
    var defaults: UserDefaults!
    var service: TestVaultService!
    /// The code runner every `makeWorkspace` uses.
    var runner: FakeRunner!
    /// The API key store every `makeWorkspace` uses.
    var keyStore: FakeKeyStore!
    /// The capture service every `makeWorkspace` uses. Nothing is captured.
    var captureService: FakeCaptureService!
    private var heldEngines: [HeldEngine] = []

    override func setUp() async throws {
        let base = FileManager.default.temporaryDirectory
        directory = base.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let vaultFolder = directory.appendingPathComponent("vault", isDirectory: true)
        try FileManager.default.createDirectory(at: vaultFolder, withIntermediateDirectories: true)
        // A suite name that is a path keeps the plist in the test's folder.
        suiteName = directory.appendingPathComponent("defaults").path
        defaults = UserDefaults(suiteName: suiteName)
        service = TestVaultService(url: vaultFolder.appendingPathComponent("sessions.sqlite"))
        runner = FakeRunner()
        keyStore = FakeKeyStore()
        captureService = FakeCaptureService()
        heldEngines = []
    }

    override func tearDown() async throws {
        // Release anything a failed test left waiting, and fail the test if a gate had to
        // give up by itself.
        service.openGate?.signal()
        service.openGate?.signal()
        service.keyStateGate?.signal()
        service.keyStateGate?.signal()
        XCTAssertFalse(service.gateTimedOut, "An open or key-state gate was never signalled")
        if let gate = service.storeGate {
            let timedOut = await gate.timedOut
            await gate.release()
            XCTAssertFalse(timedOut, "A store gate was never released")
        }
        for engine in heldEngines {
            let timedOut = await engine.timedOut
            await engine.releaseAll()
            XCTAssertFalse(timedOut, "A held answer was never released")
        }
        let runnerTimedOut = await runner.timedOut
        await runner.releaseAll()
        XCTAssertFalse(runnerTimedOut, "A held code check was never released")
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }

    /// The vault's folder. It holds nothing but the vault's own files.
    var vaultFolder: URL {
        service.url.deletingLastPathComponent()
    }

    func makeSaved(messages: MessageLog? = nil) -> SavedData {
        let log = messages ?? MessageLog()
        return SavedData(service: service, defaults: defaults, report: { log.append($0) })
    }

    /// The default `confirmExit` and `confirmDeleteEverything` fail the test, so no test can show
    /// a real alert and wait. `vaultService` replaces `service`, for a test whose store fails on purpose.
    func makeWorkspace(
        engine: any AnswerEngine = FakeEngine(),
        vaultService: (any VaultService)? = nil,
        confirmExit: @escaping @MainActor (SessionExit) -> Bool = { exit in
            XCTFail("Unexpected end-of-session question: \(exit)")
            return false
        },
        confirmDeleteEverything: @escaping @MainActor () -> Bool = {
            XCTFail("Unexpected Delete everything question")
            return false
        }
    ) -> Workspace {
        // "Check connections" gets a fixture verifier, so no test reaches the real VM.
        Workspace(engine: engine, vaultService: vaultService ?? service, codeRunner: runner, keyStore: keyStore,
                  captureService: captureService, defaults: defaults, confirmExit: confirmExit,
                  confirmDeleteEverything: confirmDeleteEverything, verifierCheck: {
                      VerifierAvailability.Status(state: .ready, reason: "Fixture verifier ready.")
                  })
    }

    func makeHeldEngine(route: String = "Held · model", local: Bool = false,
                        streamsBeforeHold: Bool = true) -> HeldEngine {
        let engine = HeldEngine(route: route, local: local, streamsBeforeHold: streamsBeforeHold)
        heldEngines.append(engine)
        return engine
    }

    /// Wait for the run in progress, if any, to finish.
    func finish(_ workspace: Workspace) async {
        await workspace.answers.runInProgress?.value
    }

    /// A vault holding one saved answer, whose key is then taken away.
    func seedVaultAndLoseTheKey() async throws {
        let vault = try Vault.open(at: service.url, keys: service.keys)
        try await vault.save(entry("q"))
        service.keys.stored = nil
    }

    func entry(_ question: String, date: Date = Date()) -> SessionEntry {
        SessionEntry(date: date, mode: "Technical", question: question, answer: "a", model: "m",
                     firstTokenMS: nil, elapsedMS: 1)
    }

    /// Poll `condition` every 10 ms for up to 2 s.
    func waitUntil(
        _ condition: @MainActor () async -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        for _ in 0..<200 {
            if await condition() {
                return
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Timed out waiting", file: file, line: line)
    }
}

/// Collects status-line messages.
@MainActor
final class MessageLog {
    private(set) var messages: [String] = []

    func append(_ message: String) {
        messages.append(message)
    }
}

/// Answers the end-of-session question (DESK-24) and records each one asked. It never
/// shows an alert.
@MainActor
final class ExitAnswers {
    private(set) var asked: [SessionExit] = []
    var answer: Bool
    /// Runs while the question is "showing", before the answer is returned.
    var onAsk: (() -> Void)?

    init(_ answer: Bool) {
        self.answer = answer
    }

    func ask(_ exit: SessionExit) -> Bool {
        asked.append(exit)
        onAsk?()
        return answer
    }
}

/// Stands in for the window delegate SwiftUI installs, and records what it is sent.
@MainActor
final class RecordingWindowDelegate: NSObject, NSWindowDelegate {
    private(set) var calls: [String] = []
    var allowsClose = true

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        calls.append("shouldClose")
        return allowsClose
    }

    func windowDidResize(_ notification: Notification) {
        calls.append("didResize")
    }

    func windowWillClose(_ notification: Notification) {
        calls.append("willClose")
    }
}

/// A switch a test can turn off while an operation is held.
@MainActor
final class Flag {
    var value: Bool

    init(_ value: Bool) {
        self.value = value
    }
}
