// Copyright (c) 2026 Vineet Bhatt
import AVFoundation
import CoreGraphics
import Speech

/// Nonprompting values for the privacy controls. The system picker can grant one
/// selection even when the application has no blanket screen recording permission.
public struct CapturePermissionSnapshot {
    public let microphone: String
    public let speech: String
    public let screen: String

    public static func current() -> Self {
        let microphone: String
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: microphone = "Allowed"
        case .notDetermined: microphone = "Ask on first use"
        case .denied: microphone = "Denied"
        case .restricted: microphone = "Restricted"
        @unknown default: microphone = "Unknown"
        }
        let speech: String
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: speech = "Allowed"
        case .notDetermined: speech = "Ask on first use"
        case .denied: speech = "Denied"
        case .restricted: speech = "Restricted"
        @unknown default: speech = "Unknown"
        }
        let screen = CGPreflightScreenCaptureAccess() ? "Full screen access allowed" : "Choose a source in the system picker"
        return Self(microphone: microphone, speech: speech, screen: screen)
    }
}

struct CaptureAuthorization {
    var microphone: @MainActor () async -> Bool
    var speech: @MainActor () async -> Bool

    static let system = CaptureAuthorization(
        microphone: { await AVCaptureDevice.requestAccess(for: .audio) },
        speech: {
            let status = SFSpeechRecognizer.authorizationStatus()
            guard status == .notDetermined else { return status == .authorized }
            return await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
            }
        }
    )
}
