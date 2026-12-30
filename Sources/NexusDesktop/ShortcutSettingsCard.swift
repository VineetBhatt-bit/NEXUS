// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

/// "Keyboard shortcuts" in Settings: each main command's shortcut, which the user can change,
/// clear or reset. A change is checked against the other commands and the standard macOS
/// shortcuts before it is saved (`ShortcutMap.problem`).
struct ShortcutSettingsCard: View {
    @ObservedObject var settings = ShortcutSettings.shared
    @StateObject private var recorder = ShortcutRecorder()

    var body: some View {
        Card("Keyboard shortcuts") {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(ShortcutCommand.allCases) { command in
                    if command != ShortcutCommand.allCases.first {
                        HairlineDivider()
                    }
                    row(command)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !recorder.message.isEmpty {
                WarningCallout(recorder.message)
            }

            HairlineDivider()
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    note
                    Spacer(minLength: 12)
                    resetButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    note
                    resetButton
                }
            }
        }
        .onDisappear {
            recorder.stop()
        }
    }

    private func row(_ command: ShortcutCommand) -> some View {
        let recording = recorder.recording == command
        let current = settings.shortcut(for: command)
        return HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(command.title)
                Text(command.detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                Text(recording ? "Type a shortcut…" : current?.description ?? "None")
                    .font(.system(.body, design: .rounded).weight(.medium))
                    .foregroundStyle(recording || current == nil ? .secondary : .primary)
                    .frame(minWidth: 64, alignment: .trailing)
                    .accessibilityLabel(command.title + " shortcut: "
                                        + (recording ? "waiting for keys" : current?.description ?? "none"))
                Button(recording ? "Cancel" : "Change…") {
                    if recording {
                        recorder.stop()
                    } else {
                        recorder.start(command, settings: settings)
                    }
                }
                .secondaryActionButton()
                .controlSize(.small)
                .accessibilityLabel(recording ? "Cancel recording" : "Change the " + command.title + " shortcut")
                Button("Clear") {
                    recorder.stop()
                    settings.clear(command)
                }
                .secondaryActionButton()
                .controlSize(.small)
                .disabled(current == nil)
                .accessibilityLabel("Clear the " + command.title + " shortcut")
            }
            .fixedSize()
        }
    }

    private var note: some View {
        Text("Every shortcut uses ⌘. Press Escape to stop recording.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var resetButton: some View {
        Button("Reset to Defaults") {
            recorder.stop()
            settings.resetToDefaults()
        }
        .secondaryActionButton()
        .controlSize(.small)
        .disabled(settings.isStandard)
    }
}

/// Records the next key press as a command's shortcut. While it records, a local key-down monitor
/// takes every key press of this app, so the press reaches no menu, field or button: even ⌘Q is
/// only read, and refused as reserved. It never sees other apps' keys. Recording stops when the app
/// stops being active or a window stops being the key window, so keys typed elsewhere are not taken.
@MainActor
final class ShortcutRecorder: ObservableObject {
    /// The command being recorded, or nil.
    @Published private(set) var recording: ShortcutCommand?
    /// Why the last key press was refused, or empty.
    @Published private(set) var message = ""
    private var monitor: KeyDownMonitor?
    private let notifications: NotificationCenter
    private var observers: [NSObjectProtocol] = []

    /// `notifications` is where the app and window notifications are observed; tests pass their own.
    init(notifications: NotificationCenter = .default) {
        self.notifications = notifications
    }

    func start(_ command: ShortcutCommand, settings: ShortcutSettings) {
        stop()
        message = ""
        recording = command
        monitor = KeyDownMonitor { [weak self, weak settings] event in
            // A local monitor runs on the main thread.
            MainActor.assumeIsolated {
                guard let self, let settings else {
                    return
                }
                self.record(event, settings: settings)
            }
        }
        for name in [NSApplication.didResignActiveNotification, NSWindow.didResignKeyNotification] {
            // Delivered on the main queue, as `queue` asks.
            let observer = notifications.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.stop()
                }
            }
            observers.append(observer)
        }
    }

    func stop() {
        monitor = nil
        recording = nil
        for observer in observers {
            notifications.removeObserver(observer)
        }
        observers = []
    }

    private func record(_ event: NSEvent, settings: ShortcutSettings) {
        guard let command = recording else {
            return
        }
        let outcome = ShortcutRecording.outcome(keyCode: event.keyCode,
                                                characters: event.characters(byApplyingModifiers: []),
                                                flags: event.modifierFlags, for: command, in: settings.map)
        stop()
        switch outcome {
        case .cancelled:
            message = ""
        case .rejected(let reason):
            message = reason
        case .accepted(let shortcut):
            if let problem = settings.set(shortcut, for: command) {
                message = problem.message(for: shortcut)
            } else {
                message = ""
            }
        }
    }
}

/// A local key-down monitor that takes every key press while it exists, and is removed when it
/// is released. The recorder releases it when it stops, and so does freeing the recorder.
private final class KeyDownMonitor {
    private var token: Any?

    init(_ handle: @escaping (NSEvent) -> Void) {
        token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    deinit {
        if let token {
            NSEvent.removeMonitor(token)
        }
    }
}
