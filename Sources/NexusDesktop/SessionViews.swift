// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI
import NexusCapture
import NexusIntelligence
import NexusStorage
import NexusVerification

// MARK: - Prompt Editor

struct PromptEditor: View {
    let label: String
    @Binding var text: String
    var mono = false
    var height: CGFloat = 88

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !label.isEmpty {
                Text(label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            TextEditor(text: $text)
                .font(mono ? .system(.body, design: .monospaced) : .body)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: height, maxHeight: max(height, 260))
                .frame(height: height)
                .wellBackground(cornerRadius: 10)
                .accessibilityLabel(label)
        }
    }
}

// MARK: - Response Panel

struct ResponsePanel: View {
    @EnvironmentObject var studio: Workspace
    let origin: Page
    var followUps: [(String, String)] = []
    var onFollowUp: ((String) -> Void)?
    @State private var copiedAll = false

    var body: some View {
        if studio.runKind == origin && (studio.busy || !studio.answer.isEmpty) {
            Card("Response") {
                responseHeader

                if studio.busy && studio.answer.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Thinking through your request…")
                                .font(.callout.weight(.medium))
                            Text("Streaming tokens from \(studio.route.isEmpty ? "selected model" : studio.route)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                    .transition(.opacity)
                }

                if !studio.answer.isEmpty {
                    FormattedAnswer(text: studio.answer, streaming: studio.busy)
                }

                if !studio.busy && !studio.answer.isEmpty && !followUps.isEmpty, let onFollowUp {
                    HairlineDivider()
                        .padding(.top, 4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(followUps, id: \.0) { title, prompt in
                                Button {
                                    onFollowUp(prompt)
                                } label: {
                                    Label(title, systemImage: "sparkles")
                                }
                                .buttonStyle(ChipButtonStyle())
                            }
                        }
                    }
                }
            }
            .animation(.easeInOut(duration: 0.22), value: studio.busy)
        }
    }

    private var responseHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                routeBadge
                Spacer()
                telemetryAndActions
            }
            VStack(alignment: .leading, spacing: 8) {
                routeBadge
                telemetryAndActions
            }
        }
    }

    private var routeBadge: some View {
        Group {
            if studio.busy {
                HStack(spacing: 6) {
                    AIThinkingDots()
                    Text(studio.route.isEmpty ? "Selecting model…" : studio.route)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(NexusTheme.accent)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .pillBackground(tint: NexusTheme.accent)
            } else {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(NexusTheme.accent)
                        .font(.caption)
                    Text(studio.route)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .pillBackground()
            }
        }
    }

    private var telemetryAndActions: some View {
        HStack(spacing: 8) {
            if !studio.busy,
               let latest = studio.current.last,
               latest.answer == studio.answer {
                latencyPill(entry: latest)
            }

            if !studio.answer.isEmpty && !studio.busy {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(studio.answer, forType: .string)
                    withAnimation { copiedAll = true }
                    Task {
                        try? await Task.sleep(nanoseconds: 1_800_000_000)
                        withAnimation { copiedAll = false }
                    }
                } label: {
                    Label(copiedAll ? "Copied" : "Copy response", systemImage: copiedAll ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(ChipButtonStyle())
            }

            if studio.busy {
                Button("Cancel") { studio.cancelAnswer() }
                    .secondaryActionButton()
                    .controlSize(.small)
            }
        }
    }

    @ViewBuilder
    private func latencyPill(entry: SessionEntry) -> some View {
        let totalSeconds = entry.elapsedMS / 1000.0
        let firstTokenText = entry.firstTokenMS.map {
            String(format: "%.1fs TTFT · ", $0 / 1000.0)
        } ?? ""
        Text(firstTokenText + String(format: "%.1fs", totalSeconds))
            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .pillBackground()
            .contentTransition(.numericText())
    }
}

// MARK: - Formatted Answer & Code Block

struct FormattedAnswer: View {
    let text: String
    var streaming: Bool = false

    var body: some View {
        let blocks = text.components(separatedBy: "\u{60}\u{60}\u{60}")
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, part in
                if index % 2 == 0 {
                    if !part.trimmingCharacters(in: .newlines).isEmpty || (streaming && index == blocks.indices.last) {
                        HStack(alignment: .bottom, spacing: 0) {
                            Text(verbatim: part)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                            if streaming && index == blocks.indices.last {
                                StreamingCursor()
                            }
                        }
                    }
                } else {
                    let rawCode = part.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
                        .last.map(String.init) ?? part
                    let langLine = part.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? ""
                    let lang = langLine.trimmingCharacters(in: .whitespaces)
                    CodeBlock(code: rawCode, language: lang.isEmpty ? nil : lang)
                }
            }
        }
    }

    static func highlight(_ code: String) -> AttributedString {
        var result = AttributedString(code)
        guard code.utf8.count < 50_000 else { return result }
        let keywords = #/\b(func|def|fn|let|var|class|struct|SELECT|FROM|WHERE|if|else|return|for|while|import|int|public|static|const|function|try|case|switch|enum|package)\b/#
        for match in code.matches(of: keywords) {
            if let range = Range(match.range, in: result) {
                result[range].foregroundColor = .teal
            }
        }
        return result
    }
}

/// The caret after a streaming answer. It blinks, and stays still when Reduce Motion is on.
struct StreamingCursor: View {
    @State private var visible = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(NexusTheme.accent)
            .frame(width: 2.5, height: 15)
            .opacity(visible || reduceMotion ? 1 : 0.15)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.45).repeatForever(autoreverses: true),
                       value: visible)
            .onAppear {
                visible = false
            }
            .padding(.leading, 2)
    }
}

struct CodeBlock: View {
    let code: String
    let language: String?
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if let lang = language, !lang.isEmpty {
                    Text(lang.lowercased())
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                } else {
                    Text("code")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                    withAnimation { copied = true }
                    Task {
                        try? await Task.sleep(nanoseconds: 1_800_000_000)
                        withAnimation { copied = false }
                    }
                } label: {
                    Label(copied ? "Copied!" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(ChipButtonStyle())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)

            HairlineDivider()

            ScrollView(.horizontal, showsIndicators: false) {
                Text(FormattedAnswer.highlight(code))
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .wellBackground(cornerRadius: 10)
    }
}

// MARK: - Live Panel

struct LivePanel: View {
    @EnvironmentObject var studio: Workspace
    @ObservedObject var capture: CaptureController
    @Environment(\.scenePhase) private var scenePhase
    @State private var access = CapturePermissionSnapshot.current()

    private let starterPrompts: [(String, String)] = [
        ("Approach & complexity", "Walk through an optimal approach and analyze time and space complexity."),
        ("System tradeoffs", "Discuss architecture options, bottlenecks, and key tradeoffs."),
        ("Debug this issue", "Identify the likely root cause from the screen context and explain how to fix it.")
    ]

    private let followUps: [(String, String)] = [
        ("More concise", "Summarize the key speaking points concisely in bullet points."),
        ("Edge cases", "List important edge cases and failure modes to watch for."),
        ("Complexity", "Break down the exact time and space complexity.")
    ]

    var body: some View {
        let capturing = capture.isMicrophoneActive || capture.isScreenActive || capture.isSystemAudioActive

        VStack(alignment: .leading, spacing: 18) {
            Card("Capture controls") {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        consentAndLocaleControls
                        Spacer(minLength: 10)
                        liveStatePill(capturing: capturing)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        liveStatePill(capturing: capturing)
                        consentAndLocaleControls
                    }
                }

                HairlineDivider()

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        captureActionButtons
                        Spacer()
                        Meter(level: capture.audioLevel)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        captureActionButtons
                        Meter(level: capture.audioLevel)
                    }
                }
                .disabled(!studio.authorized)

                DisclosureGroup("macOS capture permissions") {
                    VStack(alignment: .leading, spacing: 7) {
                        permissionRow("Microphone", state: access.microphone, pane: "Microphone")
                        permissionRow("Speech recognition", state: access.speech, pane: "SpeechRecognition")
                        permissionRow("Screen recording", state: access.screen, pane: "ScreenCapture")
                    }.padding(.top, 6)
                }
                .onChange(of: scenePhase) { _, value in if value == .active { access = .current() } }
                .onChange(of: capture.status) { _, _ in access = .current() }

                if !capture.status.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(capture.status)
                            .foregroundStyle(.secondary)
                            .font(.callout)
                    }
                }

                if !capture.transcript.isEmpty || capture.isScreenActive {
                    HairlineDivider()
                    captureContextGrid
                }
            }

            if let review = studio.spokenReview {
                SpokenQuestionCard(capture: capture, review: review)
            }

            Card("Question") {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        modePicker
                        Spacer()
                        contextAndCountStrip
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        modePicker
                        contextAndCountStrip
                    }
                }

                PromptEditor(label: "What would you like to work through?", text: $studio.question)

                if studio.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(starterPrompts, id: \.0) { title, prompt in
                                Button {
                                    studio.question = prompt
                                } label: {
                                    Label(title, systemImage: "wand.and.stars")
                                }
                                .buttonStyle(ChipButtonStyle())
                            }
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        studio.ask(studio.question, as: studio.mode, page: .live, image: capture.frozenJPEG)
                    } label: {
                        HStack(spacing: 6) {
                            if studio.busy && studio.runKind == .live {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "sparkles")
                            }
                            Text(studio.busy && studio.runKind == .live ? "Generating…" : "Generate answer")
                        }
                    }
                    .primaryActionButton()
                    // While a spoken question waits for review, ⌘↩ answers it instead (DESK-R1).
                    .keyboardShortcut(studio.returnAnswersSpokenReview ? nil : .generateShortcut)
                    .disabled(studio.busy || studio.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Text(studio.config.mode.rawValue + " inference"
                         + (studio.returnAnswersSpokenReview ? " · ⌘↩ answers the spoken question" : " · ⌘↩"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            ResponsePanel(origin: .live, followUps: followUps) { prompt in
                studio.ask(prompt, as: studio.mode, page: .live, image: capture.frozenJPEG)
            }
        }
    }

    private func permissionRow(_ title: String, state: String, pane: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(state).foregroundStyle(.secondary)
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane) {
                Link("Settings", destination: url).accessibilityLabel("Open " + title + " settings")
            }
        }.font(.callout)
    }

    private var consentAndLocaleControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("I have consent to capture this session and use live assistance.", isOn: $studio.authorized)
                .onChange(of: studio.authorized) { _, allowed in
                    if !allowed { capture.stopAll() }
                }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    speechPicker
                    Toggle("Include system audio", isOn: $studio.includeSystemAudio)
                        .disabled(capture.isScreenActive || capture.isScreenPending)
                }
                VStack(alignment: .leading, spacing: 8) {
                    speechPicker
                    Toggle("Include system audio", isOn: $studio.includeSystemAudio)
                        .disabled(capture.isScreenActive || capture.isScreenPending)
                }
            }
        }
    }

    /// The Live page's state as a pill. Red while anything is captured, as in the toolbar and the
    /// answer panel; green while an answer is generated with nothing captured; grey otherwise. The
    /// words always say what the colour says.
    private func liveStatePill(capturing: Bool) -> some View {
        let generating = studio.busy && studio.runKind == .live
        let text = Self.liveStateLabel(generating: generating,
                                       microphone: capture.isMicrophoneActive,
                                       screen: capture.isScreenActive,
                                       authorized: studio.authorized)
        let dot: Color = capturing ? NexusTheme.danger : (generating ? NexusTheme.accent : .secondary)
        return StatusPill(text: text, dot: dot)
    }

    /// The pill's words. While an answer is generated during capture, both are named.
    static func liveStateLabel(generating: Bool, microphone: Bool, screen: Bool, authorized: Bool) -> String {
        var captured: String?
        if microphone && screen {
            captured = "Listening + OCR"
        } else if microphone {
            captured = "Listening"
        } else if screen {
            captured = "Screen active"
        }
        if generating {
            return captured.map { "Generating · " + $0 } ?? "Generating"
        }
        return captured ?? (authorized ? "Ready" : "Consent needed")
    }

    private var speechPicker: some View {
        Picker("Speech", selection: $studio.speechLocale) {
            Text("Automatic").tag(CaptureLanguage.automatic)
            Text("English").tag(CaptureLanguage.english)
            Text("Hindi").tag(CaptureLanguage.hindi)
        }
        .frame(maxWidth: 215)
    }

    private var captureActionButtons: some View {
        HStack(spacing: 10) {
            CaptureButton(
                label: capture.isMicrophonePending
                    ? "Cancel mic request"
                    : (capture.isMicrophoneActive ? "Stop mic" : "Start mic"),
                icon: capture.isMicrophoneActive ? "mic.slash.fill" : "mic.fill",
                active: capture.isMicrophoneActive
            ) {
                if capture.isMicrophoneActive || capture.isMicrophonePending {
                    capture.stopMicrophone()
                } else {
                    Task { await capture.startMicrophone(locale: studio.speechLocale) }
                }
            }

            CaptureButton(
                label: capture.isScreenPending
                    ? "Cancel sharing request"
                    : (capture.isScreenActive ? "Stop sharing" : "Choose window or display…"),
                icon: capture.isScreenActive ? "stop.circle.fill" : "rectangle.on.rectangle",
                active: capture.isScreenActive
            ) {
                if capture.isScreenActive || capture.isScreenPending {
                    capture.stopScreen()
                } else {
                    Task {
                        await capture.chooseScreen(includeSystemAudio: studio.includeSystemAudio,
                                                   locale: studio.speechLocale)
                    }
                }
            }
        }
    }

    /// The transcript and the screen text side by side when both are present and there is room;
    /// one alone takes the whole width.
    @ViewBuilder private var captureContextGrid: some View {
        if !capture.transcript.isEmpty && capture.isScreenActive {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], alignment: .leading, spacing: 14) {
                captureContext
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                captureContext
            }
        }
    }

    @ViewBuilder private var captureContext: some View {
        if !capture.transcript.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Live transcript")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    // Reviewing sends nothing, so it is allowed while an answer runs (DESK-R1).
                    Button(studio.spokenReview == nil ? "Review spoken question…" : "Review again…") {
                        studio.reviewSpokenQuestion()
                    }
                    .disabled(!studio.authorized)
                    .help("Freeze the transcript for review. Nothing is sent. An open review is replaced.")
                    .font(.caption)
                    .secondaryActionButton()
                    .controlSize(.small)
                }
                ScrollView {
                    Text(capture.transcript)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 130)
                .padding(10)
                .wellBackground(cornerRadius: 10)
            }
        }

        if capture.isScreenActive {
            VStack(alignment: .leading, spacing: 8) {
                Picker("Analysis region", selection: $studio.captureRegion) {
                    ForEach(AnalysisRegion.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                if !capture.screenSummary.isEmpty {
                    Text(capture.screenSummary)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                ScrollView {
                    Text(capture.screenText)
                        .textSelection(.enabled)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 140)
                .padding(10)
                .wellBackground(cornerRadius: 10)

                HStack(spacing: 10) {
                    Toggle("Attach this OCR text", isOn: $studio.useOCR)
                    Spacer()
                    Button("Freeze image for review") {
                        studio.useImage = false
                        capture.freezeImage()
                    }
                    .secondaryActionButton()
                    .controlSize(.small)
                }

                if let jpeg = capture.frozenJPEG, let img = NSImage(data: jpeg) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 170)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(NexusTheme.hairline))
                    HStack {
                        Toggle("Attach reviewed image", isOn: $studio.useImage)
                        Spacer()
                        Button("Discard image") {
                            studio.useImage = false
                            capture.discardImage()
                        }
                        .secondaryActionButton()
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    private var modePicker: some View {
        Picker("Interview mode", selection: $studio.mode) {
            ForEach(InterviewMode.allCases) { Text($0.rawValue).tag($0) }
        }
        .frame(maxWidth: 260)
    }

    private var contextAndCountStrip: some View {
        HStack(spacing: 8) {
            Toggle("Include confirmed profile", isOn: $studio.useProfile)
                .disabled(studio.sessionProfile.isEmpty)
                .toggleStyle(.checkbox)

            let count = studio.question.count
            if count > 0 {
                Text("\(count) chars")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(count > 2000 ? NexusTheme.warning : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .pillBackground()
                    .contentTransition(.numericText())
            }
        }
    }
}

// MARK: - Capture Button & Meter

struct CaptureButton: View {
    let label: String
    let icon: String
    let active: Bool
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    /// How the button's label is coloured. A colour set on the label itself overrides the style's
    /// grey for a disabled button, so the button decides here.
    enum Tone: Equatable {
        case unavailable
        case capturing
        case ready
    }

    static func tone(enabled: Bool, active: Bool) -> Tone {
        if !enabled {
            return .unavailable
        }
        return active ? .capturing : .ready
    }

    var body: some View {
        Button(action: action) {
            Label(label, systemImage: icon)
                .foregroundStyle(labelStyle)
        }
        .secondaryActionButton()
    }

    private var labelStyle: AnyShapeStyle {
        switch Self.tone(enabled: isEnabled, active: active) {
        case .unavailable:
            return AnyShapeStyle(.secondary)
        case .capturing:
            return AnyShapeStyle(NexusTheme.danger)
        case .ready:
            return AnyShapeStyle(.primary)
        }
    }
}

struct Meter: View {
    let level: Double
    @State private var samples = Array(repeating: 0.0, count: 26)

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(samples.indices, id: \.self) { i in
                Capsule()
                    .fill(NexusTheme.accent.opacity(0.35 + 0.65 * samples[i]))
                    .frame(width: 2.5, height: 3 + 20 * samples[i])
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .pillBackground()
        .frame(height: 30)
        .onChange(of: level) { _, value in
            samples.removeFirst()
            samples.append(max(0, min(1, value)))
        }
        .accessibilityLabel("Audio level")
        .accessibilityValue("\(Int(level * 100)) percent")
    }
}

// MARK: - Mock Panel

struct MockPanel: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        Card("Practice round") {
            ViewThatFits(in: .horizontal) {
                HStack {
                    trackPicker
                    Spacer()
                    questionBadge
                }
                VStack(alignment: .leading, spacing: 8) {
                    trackPicker
                    questionBadge
                }
            }

            Text(studio.mockQuestion)
                .font(.title2.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .wellBackground(cornerRadius: 12)

            PromptEditor(label: "Your response", text: $studio.candidate, height: 116)

            HStack(spacing: 10) {
                Button {
                    let prompt = "Give feedback on my answer, suggest a clearer speaking point and ask a "
                        + "follow-up.\n"
                        + "Interviewer: \(studio.mockQuestion)\nMy response: \(studio.candidate)"
                    studio.ask(prompt, as: .mock, page: .mock)
                } label: {
                    Label("Review my response", systemImage: "sparkles")
                }
                .primaryActionButton()
                .disabled(studio.busy || studio.candidate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("Next question") {
                    studio.mockIndex += 1
                    studio.candidate = ""
                }
                .secondaryActionButton()
                .disabled(studio.busy)
            }
        }

        ResponsePanel(origin: .mock)

        if !studio.mockReviews.isEmpty {
            Card("Practice report") {
                ForEach(studio.mockReviews) { review in
                    DisclosureGroup(review.question) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(review.response)
                                .italic()
                                .foregroundStyle(.secondary)
                            HairlineDivider()
                            Text(review.feedback)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .wellBackground(cornerRadius: 10)
                        .textSelection(.enabled)
                    }
                }
            }
        }
    }

    private var trackPicker: some View {
        Picker("Interview track", selection: $studio.mockTopic) {
            ForEach(InterviewMode.allCases.filter { $0 != .mock && $0 != .live }) {
                Text($0.rawValue).tag($0)
            }
        }
        .frame(maxWidth: 260)
        .disabled(studio.busy)
    }

    private var questionBadge: some View {
        Text("Prompt #\(studio.mockIndex + 1)")
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .pillBackground()
    }
}

// MARK: - Coding Panel

struct CodingPanel: View {
    @EnvironmentObject var studio: Workspace
    @State private var seed = 1

    var body: some View {
        Card("Problem") {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    languagePicker
                    Spacer()
                    exerciseMenu
                }
                VStack(alignment: .leading, spacing: 8) {
                    languagePicker
                    exerciseMenu
                }
            }

            PromptEditor(label: "Problem statement and constraints", text: $studio.problem)

            Button {
                studio.ask(studio.problem, as: .algorithms, page: .coding)
            } label: {
                let title = studio.busy && studio.runKind == .coding
                    ? "Generating…"
                    : "Generate solution"
                Label(title, systemImage: "sparkles")
            }
            .primaryActionButton()
            .disabled(studio.busy || studio.problem.isEmpty)
        }

        ResponsePanel(origin: .coding)

        Card("Isolated verification") {
            if studio.runKind == .coding {
                let sections = studio.answer.components(separatedBy: "\u{60}\u{60}\u{60}")
                if sections.count >= 3, let code = sections[1].split(separator: "\n", maxSplits: 1).last {
                    Button {
                        studio.draftCode = String(code)
                        studio.report = nil
                    } label: {
                        Label("Copy generated code to editor", systemImage: "arrow.down.doc")
                    }
                    .secondaryActionButton()
                }
            }

            PromptEditor(label: "Source code", text: $studio.draftCode, mono: true, height: 155)

            ForEach($studio.caseRows) { $row in
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .bottom, spacing: 10) {
                        PromptEditor(label: "Standard input", text: $row.input, mono: true, height: 42)
                        PromptEditor(label: "Expected output", text: $row.expected, mono: true, height: 42)
                        removeCaseButton(id: row.id)
                    }
                    VStack(alignment: .trailing, spacing: 8) {
                        PromptEditor(label: "Standard input", text: $row.input, mono: true, height: 42)
                        PromptEditor(label: "Expected output", text: $row.expected, mono: true, height: 42)
                        removeCaseButton(id: row.id)
                    }
                }
            }

            HStack(spacing: 10) {
                Button("Add test case") {
                    studio.caseRows.append(CaseRow())
                }
                .secondaryActionButton()
                .disabled(studio.caseRows.count >= 8)

                if studio.checking {
                    ProgressView().controlSize(.small)
                    Button("Cancel tests") { studio.cancelCheck() }
                        .secondaryActionButton()
                } else {
                    Button {
                        studio.verify()
                    } label: {
                        Label("Run isolated tests", systemImage: "play.fill")
                    }
                    .primaryActionButton()
                    .disabled(studio.draftCode.isEmpty)
                }
            }

            if let report = studio.report {
                VStack(alignment: .leading, spacing: 6) {
                    Text(report.summary)
                        .bold()
                    Text(report.details)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .wellBackground(cornerRadius: 10)
            }
        }
        .onChange(of: studio.draftCode) { _, _ in
            studio.cancelCheck()
            studio.report = nil
        }
        .onChange(of: studio.language) { _, _ in
            studio.cancelCheck()
            studio.report = nil
        }
        .onChange(of: studio.caseRows.map { [$0.input, $0.expected] }) { _, _ in
            studio.cancelCheck()
            studio.report = nil
        }
    }

    private var languagePicker: some View {
        Picker("Language", selection: $studio.language) {
            ForEach(CodingLanguage.allCases) { Text($0.displayName).tag($0) }
        }
        .frame(maxWidth: 230)
    }

    private var exerciseMenu: some View {
        Menu("Load practice exercise") {
            ForEach(PracticeExercise.allCases) { exercise in
                Button(exercise.rawValue) {
                    studio.problem = exercise.problem
                    seed += 1
                    studio.caseRows = exercise.cases(seed: UInt64(seed)).map {
                        CaseRow(input: $0.input, expected: $0.expectedOutput)
                    }
                    studio.report = nil
                }
            }
        }
        .frame(maxWidth: 220)
    }

    @ViewBuilder
    private func removeCaseButton(id: CaseRow.ID) -> some View {
        if studio.caseRows.count > 1 {
            Button {
                studio.caseRows.removeAll { $0.id == id }
            } label: {
                Image(systemName: "minus.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 10)
            .accessibilityLabel("Remove test case")
        }
    }
}
