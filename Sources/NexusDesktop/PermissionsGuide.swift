// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusCapture

/// The permissions guide (permissions onboarding): what NEXUS AI asks macOS for, why, and each
/// permission's state now. It only reads states (`CapturePermissionStates.current()`): it never
/// asks for a permission and never starts capture. Capture asks, after consent, when it starts.
enum PermissionsGuide {
    enum Item: String, CaseIterable, Identifiable {
        case microphone = "Microphone"
        case speechRecognition = "Speech recognition"
        case screenRecording = "Screen recording"
        case systemAudio = "System audio"

        var id: Self { self }
    }

    /// How a state reads at a glance: the colour of its status.
    enum Tone: Equatable {
        /// Allowed.
        case allowed
        /// Not allowed yet, but nothing is wrong: macOS asks when capture starts, or the system
        /// picker grants one source.
        case pending
        /// Turned off or prevented: capture that needs it cannot start until it is allowed.
        case blocked
    }

    struct Row: Equatable, Identifiable {
        let item: Item
        /// Why the app asks: the usage string macOS shows in its prompt.
        let why: String
        /// The state in a few words.
        let status: String
        let tone: Tone
        /// What the state means and what to do, when there is anything to say.
        let detail: String?
        /// The System Settings pane where the user changes it.
        let settingsURL: URL

        var id: Item { item }
    }

    /// One row per permission, for the states read now.
    static func rows(_ states: CapturePermissionStates) -> [Row] {
        Item.allCases.map { item in
            let access = self.access(item, in: states)
            return Row(item: item, why: why(item), status: status(access), tone: tone(access),
                       detail: detail(item, access: access, states: states), settingsURL: settingsURL(item))
        }
    }

    /// The state of `item`. System audio comes from the window or display picked for screen
    /// analysis and is transcribed on this Mac, so it follows screen recording, and is blocked
    /// when speech recognition is.
    static func access(_ item: Item, in states: CapturePermissionStates) -> PermissionAccess {
        switch item {
        case .microphone:
            return states.microphone
        case .speechRecognition:
            return states.speechRecognition
        case .screenRecording:
            return states.screenRecording
        case .systemAudio:
            if [.denied, .restricted].contains(states.speechRecognition) {
                return states.speechRecognition
            }
            return states.screenRecording
        }
    }

    /// The Info.plist key whose usage string `why` repeats. `PermissionsGuideTests` checks that
    /// packaging/Info.plist holds the same words.
    static func usageKey(_ item: Item) -> String {
        switch item {
        case .microphone:
            return "NSMicrophoneUsageDescription"
        case .speechRecognition:
            return "NSSpeechRecognitionUsageDescription"
        case .screenRecording:
            return "NSScreenCaptureUsageDescription"
        case .systemAudio:
            return "NSAudioCaptureUsageDescription"
        }
    }

    /// Why the app asks, in the words of the bundle's usage string.
    static func why(_ item: Item) -> String {
        switch item {
        case .microphone:
            return "Transcribe your voice during a session you choose to record."
        case .speechRecognition:
            return "Transcribe authorized interview audio on this Mac."
        case .screenRecording:
            return "Analyze the window or display you select for this session."
        case .systemAudio:
            return "Transcribe system audio only when you select it in capture controls."
        }
    }

    /// The pane of System Settings › Privacy & Security for `item`. System audio is recorded with
    /// the shared screen, so it is changed under screen recording.
    static func settingsURL(_ item: Item) -> URL {
        let pane: String
        switch item {
        case .microphone:
            pane = "Microphone"
        case .speechRecognition:
            pane = "SpeechRecognition"
        case .screenRecording, .systemAudio:
            pane = "ScreenCapture"
        }
        // A fixed scheme and a fixed pane name always make a valid URL.
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane)!
    }

    static func status(_ access: PermissionAccess) -> String {
        switch access {
        case .allowed:
            return "Allowed"
        case .notYetAsked:
            return "Not asked yet"
        case .denied:
            return "Denied"
        case .restricted:
            return "Restricted"
        case .notGranted:
            return "Not allowed for all screens"
        case .unknown:
            return "Unknown"
        }
    }

    static func tone(_ access: PermissionAccess) -> Tone {
        switch access {
        case .allowed:
            return .allowed
        case .notYetAsked, .notGranted, .unknown:
            return .pending
        case .denied, .restricted:
            return .blocked
        }
    }

    static func detail(_ item: Item, access: PermissionAccess, states: CapturePermissionStates) -> String? {
        if item == .systemAudio && [.denied, .restricted].contains(states.speechRecognition) {
            return "System audio is transcribed with speech recognition, which is "
                + status(states.speechRecognition).lowercased() + ". Allow speech recognition first."
        }
        switch access {
        case .allowed:
            return item == .systemAudio ? "Recorded with the window or display you pick, only when you turn on "
                + "Include system audio." : nil
        case .notYetAsked:
            return "macOS asks the first time you start capture, after you give consent on the Live session page."
        case .denied:
            return "Turn it on in System Settings, then come back to NEXUS AI."
        case .restricted:
            return "A device policy, such as a management profile or Screen Time, prevents it. "
                + "Only an administrator can change that."
        case .notGranted:
            let source = item == .systemAudio
                ? "System audio comes with the window or display you pick in the system picker, one at a time."
                : "You can still pick one window or display at a time in the system picker."
            return source + " After changing this in System Settings, macOS may ask you to quit and reopen NEXUS AI."
        case .unknown:
            return "macOS reported a state this version does not know. Check it in System Settings."
        }
    }
}
