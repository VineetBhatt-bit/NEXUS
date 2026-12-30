// Copyright (c) 2026 Vineet Bhatt
import AVFoundation
import CoreGraphics
import Speech

/// One macOS privacy permission's state, as the system's status calls report it (permissions
/// onboarding). Reading a state never asks for the permission: nothing here shows a system prompt
/// or starts capture.
public enum PermissionAccess: Sendable, Equatable {
    /// The user allowed it.
    case allowed
    /// The user has not been asked yet. macOS asks the first time capture starts.
    case notYetAsked
    /// The user turned it off.
    case denied
    /// A device policy, such as a management profile or Screen Time, prevents it.
    case restricted
    /// Screen recording only: not allowed for every screen and window. macOS does not say whether
    /// the user was ever asked. The system picker can still share one window or display at a time.
    case notGranted
    /// The system reported a state this version of the app does not know.
    case unknown
}

/// The capture permissions' states, read with the system's status calls, none of which prompts.
public struct CapturePermissionStates: Sendable, Equatable {
    public let microphone: PermissionAccess
    public let speechRecognition: PermissionAccess
    public let screenRecording: PermissionAccess

    public init(microphone: PermissionAccess, speechRecognition: PermissionAccess, screenRecording: PermissionAccess) {
        self.microphone = microphone
        self.speechRecognition = speechRecognition
        self.screenRecording = screenRecording
    }

    /// The states now, from `AVCaptureDevice.authorizationStatus(for: .audio)`,
    /// `SFSpeechRecognizer.authorizationStatus()` and `CGPreflightScreenCaptureAccess()`. They only
    /// read: none asks for a permission or shows a prompt.
    public static func current() -> Self {
        Self(microphone: access(AVCaptureDevice.authorizationStatus(for: .audio)),
             speechRecognition: access(SFSpeechRecognizer.authorizationStatus()),
             screenRecording: screenAccess(preflight: CGPreflightScreenCaptureAccess()))
    }

    /// The microphone's state from AVFoundation's status.
    public static func access(_ status: AVAuthorizationStatus) -> PermissionAccess {
        switch status {
        case .authorized:
            return .allowed
        case .notDetermined:
            return .notYetAsked
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .unknown
        }
    }

    /// Speech recognition's state from the Speech framework's status.
    public static func access(_ status: SFSpeechRecognizerAuthorizationStatus) -> PermissionAccess {
        switch status {
        case .authorized:
            return .allowed
        case .notDetermined:
            return .notYetAsked
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .unknown
        }
    }

    /// Screen recording's state from `CGPreflightScreenCaptureAccess()`, which can only say whether
    /// every screen and window may be recorded.
    public static func screenAccess(preflight: Bool) -> PermissionAccess {
        preflight ? .allowed : .notGranted
    }
}
