// Copyright (c) 2026 Vineet Bhatt
import NexusCapture

/// What starts and stops capture for the workspace, and whether each source is running or
/// requested. `CaptureController` is the real one. Tests inject a fake, so no microphone,
/// recognizer or screen picker is used.
///
/// Only `Workspace` calls the start methods, after checking the session's consent (M3).
@MainActor
protocol CaptureService: AnyObject {
    var isMicrophoneActive: Bool { get }
    /// A microphone start was asked for and has not finished: a permission prompt may be showing.
    var isMicrophonePending: Bool { get }
    var isScreenActive: Bool { get }
    /// A screen start was asked for and has not finished: the picker may be showing.
    var isScreenPending: Bool { get }

    func startMicrophone(locale: CaptureLanguage) async
    func chooseScreen(includeSystemAudio: Bool, locale: CaptureLanguage) async
    func stopMicrophone()
    func stopScreen()
    /// Stops every source, including a start still waiting for a prompt or the picker.
    func stopAll()
}

extension CaptureController: CaptureService {}
