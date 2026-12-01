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
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(.background.opacity(0.65))
                        RoundedRectangle(cornerRadius: 10)
                            .fill(.ultraThinMaterial.opacity(0.45))
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.18), .secondary.opacity(0.20), .white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                )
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
            Card("Response", glow: studio.busy ? NexusTheme.mint : NexusTheme.cyan) {
                responseHeader

                if studio.busy && studio.answer.isEmpty {
                    HStack(spacing: 10) {
                        LiquidGlassFigure(active: true)
                            .frame(width: 44, height: 44)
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
                    GlassDivider()
                        .padding(.top, 4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        GlassCluster(spacing: 8) {
                            HStack(spacing: 8) {
                                ForEach(followUps, id: \.0) { title, prompt in
                                    Button {
                                        onFollowUp(prompt)
                                    } label: {
                                        Label(title, systemImage: "sparkles")
                                            .font(.caption.weight(.medium))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                    }
                                    .buttonStyle(.plain)
                                    .liquidGlassCapsule(tint: NexusTheme.mint, interactive: true)
                                }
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
                        .font(.caption.monospaced())
                        .foregroundStyle(NexusTheme.adaptiveMint)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .liquidGlassCapsule(tint: NexusTheme.mint)
            } else {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                    Text(studio.route)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .liquidGlassCapsule()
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
                        .font(.caption.weight(.medium))
                        .foregroundStyle(copiedAll ? .green : .secondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .liquidGlassCapsule(interactive: true)
            }

            if studio.busy {
                Button("Cancel") { studio.cancelAnswer() }
                    .glassSecondaryButton()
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
            .liquidGlassCapsule()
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

struct StreamingCursor: View {
    @State private var visible = true

    var body: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(NexusTheme.mint)
            .frame(width: 2.5, height: 15)
            .opacity(visible ? 1 : 0.15)
            .animation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true), value: visible)
            .onAppear { visible = false }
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
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .liquidGlassCapsule(tint: .teal)
                        .foregroundStyle(.teal)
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
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(copied ? .green : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.plain)
                .liquidGlassCapsule(interactive: true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(0.04))

            GlassDivider()

            ScrollView(.horizontal, showsIndicators: false) {
                Text(FormattedAnswer.highlight(code))
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.quaternary.opacity(0.35))
                RoundedRectangle(cornerRadius: 12)
                    .fill(.ultraThinMaterial.opacity(0.55))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
        )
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
            Card("Capture controls", glow: capturing ? .red : NexusTheme.cyan) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 14) {
                        consentAndLocaleControls
                        Spacer(minLength: 10)
                        VStack(spacing: 4) {
                            LiquidGlassFigure(
                                active: studio.busy && studio.runKind == .live,
                                capturing: capturing,
                                audioLevel: capture.audioLevel
                            )
                            .frame(width: 64, height: 64)
                            Text(liveStateLabel(capturing: capturing))
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    consentAndLocaleControls
                }

                GlassDivider()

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
                    GlassDivider()
                    captureContextGrid
                }
            }

            if let review = studio.spokenReview {
                SpokenQuestionCard(capture: capture, review: review)
            }

            Card("Question", glow: NexusTheme.mint) {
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
                        GlassCluster(spacing: 8) {
                            HStack(spacing: 8) {
                                ForEach(starterPrompts, id: \.0) { title, prompt in
                                    Button {
                                        studio.question = prompt
                                    } label: {
                                        Label(title, systemImage: "wand.and.stars")
                                            .font(.caption.weight(.medium))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                    }
                                    .buttonStyle(.plain)
                                    .liquidGlassCapsule(tint: NexusTheme.cyan, interactive: true)
                                }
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
                    .glassProminentButton()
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

    private func liveStateLabel(capturing: Bool) -> String {
        if studio.busy && studio.runKind == .live {
            return "Generating"
        }
        if capture.isMicrophoneActive && capture.isScreenActive {
            return "Listening + OCR"
        }
        if capture.isMicrophoneActive {
            return "Listening"
        }
        if capture.isScreenActive {
            return "Screen active"
        }
        return studio.authorized ? "Ready" : "Consent needed"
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
        GlassCluster(spacing: 10) {
            HStack(spacing: 10) {
                CaptureButton(
                    label: capture.isMicrophonePending ? "Cancel mic request" : (capture.isMicrophoneActive ? "Stop mic" : "Start mic"),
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
                    label: capture.isScreenPending ? "Cancel sharing request" : (capture.isScreenActive ? "Stop sharing" : "Choose window or display…"),
                    icon: capture.isScreenActive ? "stop.circle.fill" : "rectangle.on.rectangle",
                    active: capture.isScreenActive
                ) {
                    if capture.isScreenActive || capture.isScreenPending {
                        capture.stopScreen()
                    } else {
                        Task { await capture.chooseScreen(includeSystemAudio: studio.includeSystemAudio, locale: studio.speechLocale) }
                    }
                }
            }
        }
    }

    private var captureContextGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 300), spacing: 14)],
            alignment: .leading,
            spacing: 14
        ) {
            if !capture.transcript.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Live transcript", systemImage: "text.bubble")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        // Reviewing sends nothing, so it is allowed while an answer runs (DESK-R1).
                        Button(studio.spokenReview == nil ? "Review spoken question…" : "Review again…") {
                            studio.reviewSpokenQuestion()
                        }
                        .disabled(!studio.authorized)
                        .help("Freeze the transcript for review. Nothing is sent. An open review is replaced.")
                        .font(.caption)
                        .glassSecondaryButton()
                        .controlSize(.small)
                    }
                    ScrollView {
                        Text(capture.transcript)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 130)
                    .padding(10)
                    .background(.background.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.12)))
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
                    .background(.background.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.12)))

                    HStack(spacing: 10) {
                        Toggle("Attach this OCR text", isOn: $studio.useOCR)
                        Spacer()
                        Button("Freeze image for review") {
                            studio.useImage = false
                            capture.freezeImage()
                        }
                        .glassSecondaryButton()
                        .controlSize(.small)
                    }

                    if let jpeg = capture.frozenJPEG, let img = NSImage(data: jpeg) {
                        Image(nsImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 170)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.18)))
                        HStack {
                            Toggle("Attach reviewed image", isOn: $studio.useImage)
                            Spacer()
                            Button("Discard image") {
                                studio.useImage = false
                                capture.discardImage()
                            }
                            .glassSecondaryButton()
                            .controlSize(.small)
                        }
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
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(count > 2000 ? .orange : .secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .liquidGlassCapsule()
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

    var body: some View {
        Button(action: action) {
            Label(label, systemImage: icon)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .foregroundStyle(active ? .red : .primary)
        .liquidGlassCapsule(tint: active ? .red : nil, interactive: true)
    }
}

struct Meter: View {
    let level: Double
    @State private var samples = Array(repeating: 0.0, count: 26)

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(samples.indices, id: \.self) { i in
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [NexusTheme.mint, NexusTheme.cyan],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: 2.5, height: 3 + 22 * samples[i])
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .liquidGlassCapsule()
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
        Card("Practice round", glow: NexusTheme.violet) {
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
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.10)))

            PromptEditor(label: "Your response", text: $studio.candidate, height: 116)

            GlassCluster(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        let prompt = "Give feedback on my answer, suggest a clearer speaking point and ask a follow-up.\n"
                            + "Interviewer: \(studio.mockQuestion)\nMy response: \(studio.candidate)"
                        studio.ask(prompt, as: .mock, page: .mock)
                    } label: {
                        Label("Review my response", systemImage: "sparkles")
                    }
                    .glassProminentButton()
                    .disabled(studio.busy || studio.candidate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button("Next question") {
                        studio.mockIndex += 1
                        studio.candidate = ""
                    }
                    .glassSecondaryButton()
                    .disabled(studio.busy)
                }
            }
        }

        ResponsePanel(origin: .mock)

        if !studio.mockReviews.isEmpty {
            Card("Practice report", glow: NexusTheme.cyan) {
                ForEach(studio.mockReviews) { review in
                    DisclosureGroup(review.question) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(review.response)
                                .italic()
                                .foregroundStyle(.secondary)
                            GlassDivider()
                            Text(review.feedback)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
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
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(NexusTheme.violet)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .liquidGlassCapsule(tint: NexusTheme.violet)
    }
}

// MARK: - Coding Panel

struct CodingPanel: View {
    @EnvironmentObject var studio: Workspace
    @State private var seed = 1

    var body: some View {
        Card("Problem", glow: NexusTheme.cyan) {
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
            .glassProminentButton()
            .disabled(studio.busy || studio.problem.isEmpty)
        }

        ResponsePanel(origin: .coding)

        Card("Isolated verification", glow: studio.checking ? .orange : NexusTheme.mint) {
            if studio.runKind == .coding {
                let sections = studio.answer.components(separatedBy: "\u{60}\u{60}\u{60}")
                if sections.count >= 3, let code = sections[1].split(separator: "\n", maxSplits: 1).last {
                    Button {
                        studio.draftCode = String(code)
                        studio.report = nil
                    } label: {
                        Label("Copy generated code to editor", systemImage: "arrow.down.doc")
                    }
                    .glassSecondaryButton()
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

            GlassCluster(spacing: 10) {
                HStack(spacing: 10) {
                    Button("Add test case") {
                        studio.caseRows.append(CaseRow())
                    }
                    .glassSecondaryButton()
                    .disabled(studio.caseRows.count >= 8)

                    if studio.checking {
                        ProgressView().controlSize(.small)
                        Button("Cancel tests") { studio.cancelCheck() }
                            .glassSecondaryButton()
                    } else {
                        Button {
                            studio.verify()
                        } label: {
                            Label("Run isolated tests", systemImage: "play.fill")
                        }
                        .glassProminentButton()
                        .disabled(studio.draftCode.isEmpty)
                    }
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
                .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.12)))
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
