// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusCapture

/// One source's Pause or Resume button on the Live page, and what a paused source says.
struct CapturePauseItem: Equatable, Identifiable {
    enum Source: Equatable {
        case microphone
        case screen
    }

    let source: Source
    let paused: Bool

    var id: Source { source }

    var title: String {
        switch source {
        case .microphone:
            return paused ? "Resume mic" : "Pause mic"
        case .screen:
            return paused ? "Resume sharing" : "Pause sharing"
        }
    }

    var icon: String {
        paused ? "play.fill" : "pause.fill"
    }

    /// What assistive apps hear for the "Paused" pill beside a paused source.
    var pausedLabel: String {
        switch source {
        case .microphone:
            return "Microphone paused"
        case .screen:
            return "Screen analysis paused"
        }
    }

    /// A button for each running or paused source, the microphone first. A source still waiting
    /// for a prompt or the picker gets none: it can be cancelled, not paused.
    static func items(microphoneActive: Bool, microphonePaused: Bool,
                      screenActive: Bool, screenPaused: Bool) -> [CapturePauseItem] {
        var items: [CapturePauseItem] = []
        if microphoneActive || microphonePaused {
            items.append(CapturePauseItem(source: .microphone, paused: microphonePaused && !microphoneActive))
        }
        if screenActive || screenPaused {
            items.append(CapturePauseItem(source: .screen, paused: screenPaused && !screenActive))
        }
        return items
    }
}

/// The Live page's Pause and Resume buttons, with "Paused" beside each paused source. They go
/// through the model, which refuses to resume without the session's consent (M3).
struct CapturePauseControls: View {
    @EnvironmentObject var studio: Workspace
    @ObservedObject var capture: CaptureController

    var body: some View {
        let items = CapturePauseItem.items(microphoneActive: capture.isMicrophoneActive,
                                           microphonePaused: capture.isMicrophonePaused,
                                           screenActive: capture.isScreenActive,
                                           screenPaused: capture.isScreenPaused)
        if !items.isEmpty {
            SessionWrapLayout(spacing: 12, rowSpacing: 8) {
                ForEach(items) { item in
                    HStack(spacing: 8) {
                        Button {
                            toggle(item.source)
                        } label: {
                            Label(item.title, systemImage: item.icon)
                        }
                        .secondaryActionButton()
                        if item.paused {
                            StatusPill(text: "Paused", dot: NexusTheme.warning)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(item.pausedLabel)
                        }
                    }
                }
            }
        }
    }

    private func toggle(_ source: CapturePauseItem.Source) {
        switch source {
        case .microphone:
            studio.togglePauseMicrophone()
        case .screen:
            studio.togglePauseScreen()
        }
    }
}

/// The Settings card for how often screen analysis reads the shared source.
struct ScreenAnalysisSettingsCard: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        ScreenAnalysisRatePicker(settings: studio.captureSettings)
    }
}

private struct ScreenAnalysisRatePicker: View {
    static let title = "Read the shared screen"

    @ObservedObject var settings: CaptureSettings

    var body: some View {
        Card("Screen analysis") {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Self.title)
                        .accessibilityHidden(true)
                    Text("How often NEXUS AI reads the window, application or display you share. Reading "
                         + "less often uses less energy, and the screen text takes longer to change. A change "
                         + "also applies to a source being read.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Picker(Self.title, selection: $settings.screenAnalysisRate) {
                    ForEach(ScreenAnalysisRate.allCases.reversed()) { rate in
                        Text(rate.settingsLabel)
                            .tag(rate)
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
        }
    }
}
