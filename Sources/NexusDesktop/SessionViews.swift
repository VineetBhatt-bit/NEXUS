// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI
import NexusCapture
import NexusIntelligence
import NexusStorage
import NexusVerification

// MARK: - Prompt Editor

/// A labelled text box. An optional accessory sits at the trailing end of the label's line, such as
/// a character count, so it neither moves the box nor the controls above it when it appears.
struct PromptEditor<Accessory: View>: View {
    let label: String
    @Binding var text: String
    var mono: Bool
    var height: CGFloat
    /// What assistive apps read for the box when the page shows the same label more than once.
    var accessibleName: String?
    let accessory: Accessory
    /// The box has keyboard focus, so it draws the focus ring other wells draw (MOCK-FOCUS).
    @FocusState private var focused: Bool

    init(label: String, text: Binding<String>, mono: Bool = false, height: CGFloat = 88,
         accessibleName: String? = nil, @ViewBuilder accessory: () -> Accessory) {
        self.label = label
        self._text = text
        self.mono = mono
        self.height = height
        self.accessibleName = accessibleName
        self.accessory = accessory()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !label.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    if Accessory.self != EmptyView.self {
                        Spacer(minLength: 8)
                        accessory
                    }
                }
            }
            TextEditor(text: $text)
                .font(mono ? .system(.body, design: .monospaced) : .body)
                .scrollContentBackground(.hidden)
                .focused($focused)
                .padding(8)
                .frame(minHeight: height, maxHeight: max(height, 260))
                .frame(height: height)
                .wellBackground(cornerRadius: 10)
                .wellFocusRing(focused, cornerRadius: 10)
                .accessibilityLabel(accessibleName ?? label)
        }
    }
}

extension PromptEditor where Accessory == EmptyView {
    init(label: String, text: Binding<String>, mono: Bool = false, height: CGFloat = 88,
         accessibleName: String? = nil) {
        self.init(label: label, text: text, mono: mono, height: height, accessibleName: accessibleName) {
            EmptyView()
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

                // Which screen text a Live answer attached (OCR-NOT-FROZEN).
                if origin == .live, let used = studio.screenTextUsed {
                    Label(used.note, systemImage: "text.viewfinder")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // The route badge above shows the thinking dots, so no spinner here.
                if studio.busy && studio.answer.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Thinking through your request…")
                            .font(.callout.weight(.medium))
                        Text(AnswerSession.streamingLine(route: studio.route))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    .transition(.opacity)
                }

                if !studio.answer.isEmpty {
                    FormattedAnswer(text: studio.answer, streaming: studio.busy)
                }

                if !studio.busy && !studio.answer.isEmpty && !followUps.isEmpty, let onFollowUp {
                    HairlineDivider()
                        .padding(.top, 4)
                    SessionWrapLayout(spacing: 8, rowSpacing: 8) {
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
            .animation(.easeInOut(duration: 0.22), value: studio.busy)
        }
    }

    private var responseHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                routeBadge
                Spacer(minLength: 12)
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
                GeneratingIndicator(text: studio.route.isEmpty ? "Selecting model…" : studio.route)
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(NexusTheme.accent)
                        .font(.caption)
                    // The same size as the busy badge's words, so the badge does not jump.
                    Text(studio.route)
                        .font(.system(size: 12, weight: .medium))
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
    /// Which answer this is, for its copy buttons' names, when a page shows more than one answer.
    var answerName: String?

    var body: some View {
        let blocks = text.components(separatedBy: "\u{60}\u{60}\u{60}")
        let codeBlocks = blocks.count / 2
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, part in
                if index % 2 == 0 {
                    // The blank lines around a code fence would add empty lines on top of the
                    // stack's spacing, so they are trimmed.
                    let prose = part.trimmingCharacters(in: .newlines)
                    if !prose.isEmpty || (streaming && index == blocks.indices.last) {
                        HStack(alignment: .bottom, spacing: 0) {
                            Text(verbatim: prose)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                            if streaming && index == blocks.indices.last {
                                StreamingCursor()
                            }
                        }
                    }
                } else {
                    // Read as "Copy generated code to editor" reads it (VER-12).
                    let fence = CodeFence.parts(of: part)
                    CodeBlock(code: fence.code, language: fence.language, block: (index + 1) / 2,
                              blocks: codeBlocks, answerName: answerName)
                }
            }
        }
    }

    /// The code coloured by token: comments, strings, numbers, keywords and types of the fence's language
    /// (CodeTokenizer). With no language, a cautious C-like reading.
    static func highlight(_ code: String, language: String? = nil) -> AttributedString {
        CodeHighlighter.attributed(code, fence: language)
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
    /// This block's place among the answer's code blocks, which its copy button's name gives.
    var block = 1
    var blocks = 1
    var answerName: String?
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(language.flatMap { $0.isEmpty ? nil : $0.lowercased() } ?? "code")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                    withAnimation { copied = true }
                    Task {
                        try? await Task.sleep(nanoseconds: 1_800_000_000)
                        withAnimation { copied = false }
                    }
                } label: {
                    // "Copied", as on the Response card's own copy button.
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(ChipButtonStyle())
                // An answer can hold several blocks, and a page several answers (AccessibilityNames).
                .accessibilityLabel(copied
                                    ? "Copied"
                                    : AccessibilityNames.copyCode(language: language, block: block, of: blocks,
                                                                  answer: answerName))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            HairlineDivider()

            ScrollView(.horizontal, showsIndicators: false) {
                // The line break before the closing fence is not shown as an empty last line;
                // "Copy" still copies the code as it came.
                Text(FormattedAnswer.highlight(shownCode, language: language))
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .wellBackground(cornerRadius: 10)
    }

    private var shownCode: String {
        var text = code
        while text.hasSuffix("\n") {
            text.removeLast()
        }
        return text
    }
}

// MARK: - Live Panel

struct LivePanel: View {
    @EnvironmentObject var studio: Workspace
    @ObservedObject var capture: CaptureController
    /// The user's Ask shortcut, ⌘↩ unless changed in Settings.
    @ObservedObject var shortcuts = ShortcutSettings.shared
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
        // The screen text this page draws now: asking attaches this copy, never a newer reading (OCR-NOT-FROZEN).
        let shownScreen = studio.shownScreenText

        VStack(alignment: .leading, spacing: NexusTheme.cardSpacing) {
            captureCard(capturing: capturing)

            if let review = studio.spokenReview {
                SpokenQuestionCard(capture: capture, review: review)
            }

            questionCard

            ResponsePanel(origin: .live, followUps: followUps) { prompt in
                studio.ask(prompt, as: studio.mode, page: .live, image: capture.frozenJPEG, screen: shownScreen)
            }
        }
    }

    // MARK: Capture

    /// The page's state beside the card's title; consent and speech settings; then the capture buttons
    /// with their status right under them, the permissions, and what has been captured.
    private func captureCard(capturing: Bool) -> some View {
        // The title is drawn here rather than by Card, so the state pill shares its line at every
        // window width instead of sitting alone above the consent switch in a narrow window.
        Card("") {
            HStack(alignment: .center, spacing: 12) {
                Text("Capture controls")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                liveStatePill(capturing: capturing)
            }

            consentAndLocaleControls

            HairlineDivider()

            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        captureActionButtons
                        Spacer(minLength: 12)
                        Meter(level: capture.audioLevel)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        captureActionButtons
                        Meter(level: capture.audioLevel)
                    }
                }
                .disabled(!studio.authorized)

                CapturePauseControls(capture: capture)

                if !capture.status.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(capture.status)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            DisclosureGroup {
                VStack(alignment: .leading, spacing: 8) {
                    permissionRow("Microphone", state: access.microphone, pane: "Microphone")
                    permissionRow("Speech recognition", state: access.speech, pane: "SpeechRecognition")
                    permissionRow("Screen recording", state: access.screen, pane: "ScreenCapture")
                }
                .padding(.top, 8)
            } label: {
                Text("macOS capture permissions")
                    .font(.callout)
            }
            .onChange(of: scenePhase) { _, value in
                if value == .active {
                    access = .current()
                }
            }
            .onChange(of: capture.status) { _, _ in
                access = .current()
            }

            if !capture.transcript.isEmpty || capture.isScreenActive {
                HairlineDivider()
                captureContextGrid
            }
        }
    }

    // MARK: Question

    private var questionCard: some View {
        // The screen text this page draws now: asking attaches this copy, never a newer reading (OCR-NOT-FROZEN).
        let shownScreen = studio.shownScreenText
        return Card("Question") {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    modePicker
                    Spacer(minLength: 12)
                    profileToggle
                    JobDescriptionToggle()
                }
                VStack(alignment: .leading, spacing: 8) {
                    modePicker
                    profileToggle
                    JobDescriptionToggle()
                }
            }

            PromptEditor(label: "What would you like to work through?", text: $studio.question) {
                characterCount
            }

            if studio.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                // Wraps in a narrow window, so no suggestion is hidden past the card's edge.
                SessionWrapLayout(spacing: 8, rowSpacing: 8) {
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

            SessionWrapLayout(spacing: 12, rowSpacing: 8) {
                Button {
                    studio.ask(studio.question, as: studio.mode, page: .live, image: capture.frozenJPEG,
                               screen: shownScreen)
                } label: {
                    // As on the Coding page: the toolbar shows that an answer is being generated.
                    Label(studio.busy && studio.runKind == .live ? "Generating…" : "Generate answer",
                          systemImage: "sparkles")
                }
                .primaryActionButton()
                // While a spoken question waits for review, ⌘↩ answers it instead (DESK-R1).
                .keyboardShortcut(studio.returnAnswersSpokenReview ? nil : shortcuts.keyboardShortcut(for: .ask))
                .disabled(studio.busy || studio.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Text(studio.config.mode.rawValue + " inference"
                     + AskShortcutCaption.suffix(shortcuts.shortcut(for: .ask),
                                                 answersSpokenQuestion: studio.returnAnswersSpokenReview))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 4)
        }
    }

    private func permissionRow(_ title: String, state: String, pane: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
            Spacer(minLength: 12)
            Text(state)
                .foregroundStyle(.secondary)
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane) {
                Link("Settings", destination: url)
                    .accessibilityLabel("Open " + title + " settings")
            }
        }
        .font(.callout)
    }

    private var consentAndLocaleControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Turning it off stops capture in the model, whatever page is shown (M3).
            Toggle("I have consent to capture this session and use live assistance.", isOn: $studio.authorized)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 20) {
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
        // Its own width, so its label lines up with the consent switch above instead of floating
        // in the middle of a wider frame.
        .fixedSize()
    }

    /// The buttons go through the model, which refuses a start without consent (M3).
    private var captureActionButtons: some View {
        HStack(spacing: 8) {
            CaptureButton(
                label: capture.isMicrophonePending
                    ? "Cancel mic request"
                    : (capture.isMicrophoneActive || capture.isMicrophonePaused ? "Stop mic" : "Start mic"),
                icon: capture.isMicrophoneActive || capture.isMicrophonePaused ? "mic.slash.fill" : "mic.fill",
                active: capture.isMicrophoneActive
            ) {
                studio.toggleMicrophone()
            }

            CaptureButton(
                label: capture.isScreenPending
                    ? "Cancel sharing request"
                    : (capture.isScreenActive || capture.isScreenPaused
                        ? "Stop sharing" : "Choose window or display…"),
                icon: capture.isScreenActive || capture.isScreenPaused
                    ? "stop.circle.fill" : "rectangle.on.rectangle",
                active: capture.isScreenActive
            ) {
                studio.toggleScreen()
            }
        }
    }

    /// The transcript and the screen text side by side when both are present and there is room;
    /// one alone takes the whole width.
    @ViewBuilder private var captureContextGrid: some View {
        if !capture.transcript.isEmpty && capture.isScreenActive {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                captureContext
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                captureContext
            }
        }
    }

    @ViewBuilder private var captureContext: some View {
        if !capture.transcript.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Text("Live transcript")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 12)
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
                .padding(12)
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
                .padding(12)
                .wellBackground(cornerRadius: 10)

                toggleAndButton {
                    Toggle("Attach this OCR text", isOn: $studio.useOCR)
                } button: {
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
                    toggleAndButton {
                        Toggle("Attach reviewed image", isOn: $studio.useImage)
                    } button: {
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

    /// A switch with its button at the far end of the line, or the button under the switch when the
    /// column is too narrow for both, so neither label is squeezed onto two lines.
    private func toggleAndButton<Switch: View, Action: View>(
        @ViewBuilder _ makeSwitch: () -> Switch,
        @ViewBuilder button makeButton: () -> Action
    ) -> some View {
        let toggle = makeSwitch()
        let button = makeButton()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                toggle
                Spacer(minLength: 12)
                button
            }
            VStack(alignment: .leading, spacing: 8) {
                toggle
                button
            }
        }
    }

    private var modePicker: some View {
        Picker("Interview mode", selection: $studio.mode) {
            ForEach(InterviewMode.allCases) { Text($0.rawValue).tag($0) }
        }
        .frame(maxWidth: 260, alignment: .leading)
    }

    private var profileToggle: some View {
        Toggle("Include confirmed profile", isOn: $studio.useProfile)
            .disabled(studio.sessionProfile.isEmpty)
            .toggleStyle(.checkbox)
    }

    /// Past this many characters the count warns that the question is long.
    static let longQuestion = 2000

    /// The count's words. Past `longQuestion` they say "long", so the orange is not the only cue.
    static func characterCountText(_ count: Int) -> String {
        count > longQuestion ? "\(count.formatted()) chars · long" : "\(count.formatted()) chars"
    }

    /// The same for assistive apps, in full words.
    static func characterCountLabel(_ count: Int) -> String {
        count > longQuestion ? "\(count.formatted()) characters, long" : "\(count.formatted()) characters"
    }

    /// The question's length, at the end of the box's label. Plain text at the label's size, so the
    /// box does not move when the count appears with the first character. Orange when it is long.
    @ViewBuilder private var characterCount: some View {
        let count = studio.question.count
        if count > 0 {
            Text(Self.characterCountText(count))
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(count > Self.longQuestion ? NexusTheme.warning : .secondary)
                .contentTransition(.numericText())
                .accessibilityLabel(Self.characterCountLabel(count))
                .help(count > Self.longQuestion ? "A long question takes longer to answer." : "")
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
                    .frame(width: 2.5, height: 3 + 17 * samples[i])
            }
        }
        // A fixed height, so the pill matches the capture buttons and does not grow while bars rise.
        .frame(height: 22)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .pillBackground()
        .onChange(of: level) { _, value in
            samples.removeFirst()
            samples.append(max(0, min(1, value)))
        }
        .accessibilityLabel("Audio level")
        .accessibilityValue("\(Int(level * 100)) percent")
    }
}

// MARK: - Wrapping row

/// Lays its subviews out left to right and starts a new row when the next one does not fit, so a
/// row of buttons, chips or tags wraps in a narrow window instead of being cut off or squeezed onto
/// two lines. Each subview gets its ideal width, or the whole row if it is wider (text then wraps),
/// and is centred vertically in its row.
struct SessionWrapLayout: Layout {
    var spacing: CGFloat = 8
    var rowSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // The width offered, not the bounds: the bounds are the measured width, and arranging in them
        // again could wrap a full row differently by a rounding error.
        let frames = arrange(subviews, width: proposal.width ?? bounds.width).frames
        for (subview, frame) in zip(subviews, frames) {
            let origin = CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY)
            subview.place(at: origin, proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var rows: [[(index: Int, size: CGSize)]] = [[]]
        var rowWidths: [CGFloat] = [0]
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            if size.width > width {
                size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            }
            let last = rows.count - 1
            let rowIsEmpty = rows[last].isEmpty
            let needed = rowIsEmpty ? size.width : rowWidths[last] + spacing + size.width
            if needed > width && !rowIsEmpty {
                rows.append([(index: index, size: size)])
                rowWidths.append(size.width)
            } else {
                rows[last].append((index: index, size: size))
                rowWidths[last] = needed
            }
        }

        var frames = Array(repeating: CGRect.zero, count: subviews.count)
        var top: CGFloat = 0
        for row in rows where !row.isEmpty {
            let height = row.map { $0.size.height }.max() ?? 0
            var left: CGFloat = 0
            for item in row {
                let origin = CGPoint(x: left, y: top + (height - item.size.height) / 2)
                frames[item.index] = CGRect(origin: origin, size: item.size)
                left += item.size.width + spacing
            }
            top += height + rowSpacing
        }
        let widest = rowWidths.max() ?? 0
        return (frames, CGSize(width: widest, height: max(0, top - rowSpacing)))
    }
}

// MARK: - Mock Panel

struct MockPanel: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        Card("Practice round") {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    trackPicker
                    Spacer(minLength: 12)
                    questionBadge
                }
                VStack(alignment: .leading, spacing: 8) {
                    trackPicker
                    questionBadge
                }
            }

            // The interviewer's question sits on the card, not in a well, so it does not look like a
            // second text field above the one for the response.
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: "quote.opening")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(studio.mockQuestion)
                    .font(.title2.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)

            StarHelperSection()

            PromptEditor(label: "Your response", text: $studio.candidate, height: 116)

            // Three buttons do not fit one row in the narrowest window, so the row wraps (M5).
            SessionWrapLayout(spacing: 12, rowSpacing: 8) {
                Button {
                    studio.ask(studio.mockReviewPrompt, as: .mock, page: .mock)
                } label: {
                    Label("Review my response", systemImage: "sparkles")
                }
                .primaryActionButton()
                .disabled(studio.busy || replyIsBlank)

                // Provisional (M5): the button's name and every word of the rubric estimate below wait
                // for the owner's approval, with docs/RUBRIC.md. It is opt-in and leaves the review above
                // unchanged.
                Button {
                    studio.scoreMockAnswer()
                } label: {
                    Label("Score against the rubric", systemImage: "checklist")
                }
                .secondaryActionButton()
                .disabled(studio.busy || replyIsBlank)

                Button("Next question") {
                    studio.mockIndex += 1
                    studio.candidate = ""
                }
                .secondaryActionButton()
                .disabled(studio.busy)

                NewQuestionButton()
            }

            QuestionBankStatus()
        }

        // A rubric score's text is the model's raw reply; the estimate card shows what it means. So is a
        // generated question's, which shows as the question above.
        if !studio.runScoresRubric && !studio.runGeneratesQuestion {
            ResponsePanel(origin: .mock)
        }

        RubricEstimateCard()

        if !studio.mockReviews.isEmpty {
            Card("Practice report") {
                let questions = studio.mockReviews.map(\.question)
                ForEach(Array(studio.mockReviews.enumerated()), id: \.element.id) { index, review in
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 12) {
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
                        .padding(.top, 8)
                    } label: {
                        // The same question can be reviewed more than once (AccessibilityNames).
                        Text(review.question)
                            .accessibilityLabel(AccessibilityNames.practiceReview(questions: questions, index: index))
                    }
                }
            }
        }
    }

    private var replyIsBlank: Bool {
        studio.candidate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var trackPicker: some View {
        Picker("Interview track", selection: $studio.mockTopic) {
            ForEach(InterviewMode.allCases.filter { $0 != .mock && $0 != .live }) {
                Text($0.rawValue).tag($0)
            }
        }
        .frame(maxWidth: 260, alignment: .leading)
        .disabled(studio.busy)
    }

    private var questionBadge: some View {
        Text(studio.mockQuestionLabel)
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .pillBackground()
    }
}

// MARK: - Rubric estimate

/// The rubric scores of this session's practice answers, newest first (M5). One row per criterion:
/// its name, its level in words with an "Estimate" label, the quote from the answer and one
/// improvement; or "Not scored" and why. Model text is shown verbatim as plain text, never as
/// Markdown, and no number is shown.
///
/// Provisional: the card's title and words, the "Estimate" label and showing words without numbers
/// wait for the owner's approval of docs/RUBRIC.md and the owner's decision on numbers.
struct RubricEstimateCard: View {
    @EnvironmentObject var studio: Workspace

    private var scoring: Bool {
        studio.busy && studio.runKind == .mock && studio.runScoresRubric
    }

    var body: some View {
        if scoring || !studio.mockRubricReviews.isEmpty {
            Card("Rubric estimate") {
                Text("Each level is the model's estimate, shown only when it quotes your own words.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if scoring {
                    GeneratingIndicator(text: studio.route.isEmpty ? "Scoring against the rubric…" : studio.route)
                }
                ForEach(studio.mockRubricReviews.reversed()) { review in
                    RubricReviewView(review: review)
                }
            }
        }
    }
}

/// One scored answer: its question, then its rows, or why nothing was scored.
struct RubricReviewView: View {
    let review: RubricReview

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HairlineDivider()
            Text(verbatim: review.question)
                .font(.callout.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: "Track: " + review.track.rawValue + ". Rubric: " + RubricFamily(track: review.track).name
                    + ", draft.")
                .font(.caption)
                .foregroundStyle(.secondary)
            switch review.result {
            case .scored(let rows):
                ForEach(rows) { row in
                    RubricCriterionRow(row: row)
                }
            case .notScored(let problem):
                RubricNotScoredRow(name: "Whole answer", reason: problem.explanation)
            }
            // The model's raw reply is never shown: it names levels for criteria whose quotes did not
            // ground, and any score the decoder refused (CLAUDE.md, "Practice rubric").
        }
    }
}

/// One criterion: a level in words with its evidence and improvement, or "Not scored" and why.
struct RubricCriterionRow: View {
    let row: CriterionResult

    var body: some View {
        switch row.outcome {
        case .scored(let score):
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: row.criterion.name)
                        .font(.callout.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(verbatim: score.level.name)
                        .font(.callout.weight(.medium))
                    Text("Estimate")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .pillBackground()
                }
                Text(verbatim: "\u{201C}" + score.evidence + "\u{201D}")
                    .italic()
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: score.improvement)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .wellBackground(cornerRadius: 10)
            .textSelection(.enabled)
            .accessibilityElement(children: .combine)
        case .notScored(let problem):
            RubricNotScoredRow(name: row.criterion.name, reason: problem.explanation)
        }
    }
}

/// A row that shows no level: "Not scored" and the reason.
struct RubricNotScoredRow: View {
    let name: String
    let reason: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: name)
                    .font(.callout.weight(.semibold))
                Spacer(minLength: 8)
                Text("Not scored")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: reason)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .wellBackground(cornerRadius: 10)
        .accessibilityElement(children: .combine)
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
                    Spacer(minLength: 12)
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
                if let code = CodingSession.generatedCode(in: studio.answer) {
                    Button {
                        studio.draftCode = code
                        studio.report = nil
                    } label: {
                        Label("Copy generated code to editor", systemImage: "arrow.down.doc")
                    }
                    .secondaryActionButton()
                }
            }

            PromptEditor(label: "Source code", text: $studio.draftCode, mono: true, height: 155)

            // The rows' boxes are bound by each row's id, not its position (`caseField`, DESK-9).
            ForEach(studio.caseRows) { row in
                // Every test case has the same boxes, so assistive apps also hear its number.
                let number = (studio.caseRows.firstIndex { $0.id == row.id } ?? 0) + 1
                let input = AccessibilityNames.testCaseField("Standard input", number: number)
                let expected = AccessibilityNames.testCaseField("Expected output", number: number)
                let inputText = caseField(row.id, \.input)
                let expectedText = caseField(row.id, \.expected)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .bottom, spacing: 12) {
                        PromptEditor(label: "Standard input", text: inputText, mono: true, height: 42,
                                     accessibleName: input)
                        PromptEditor(label: "Expected output", text: expectedText, mono: true, height: 42,
                                     accessibleName: expected)
                        removeCaseButton(id: row.id, number: number)
                    }
                    VStack(alignment: .trailing, spacing: 8) {
                        PromptEditor(label: "Standard input", text: inputText, mono: true, height: 42,
                                     accessibleName: input)
                        PromptEditor(label: "Expected output", text: expectedText, mono: true, height: 42,
                                     accessibleName: expected)
                        removeCaseButton(id: row.id, number: number)
                    }
                }
            }

            // The main action first, as in the other cards.
            HStack(spacing: 12) {
                if studio.checking {
                    ProgressView()
                        .controlSize(.small)
                    Button("Cancel tests") {
                        studio.cancelCheck()
                    }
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

                Button("Add test case") {
                    studio.caseRows.append(CaseRow())
                }
                .secondaryActionButton()
                .disabled(studio.caseRows.count >= 8)
            }

            if let report = studio.report {
                let symbol = Self.reportSymbol(report.status)
                VStack(alignment: .leading, spacing: 8) {
                    // The summary says the outcome; the symbol and its colour only repeat it.
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: symbol.name)
                            .foregroundStyle(symbol.tint)
                            .accessibilityHidden(true)
                        Text(report.summary)
                            .bold()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !report.details.isEmpty {
                        Text(report.details)
                            .font(.system(.callout, design: .monospaced))
                            .textSelection(.enabled)
                    }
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
        .fixedSize()
    }

    /// A symbol for a check's outcome: green for passed, orange for a failure or a check that could
    /// not run, grey when cancelled. Failures are not red, which the studio keeps for capture and for
    /// destructive buttons. The report's summary always says the outcome in words.
    private static func reportSymbol(_ status: VerificationStatus) -> (name: String, tint: Color) {
        switch status {
        case .tested:
            return ("checkmark.circle.fill", NexusTheme.accent)
        case .cancelled:
            return ("minus.circle", Color.secondary)
        case .unavailable, .invalidInput, .compileFailed, .runtimeFailed, .wrongAnswer, .limitExceeded:
            return ("exclamationmark.triangle.fill", NexusTheme.warning)
        }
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
        .fixedSize()
    }

    /// A binding to one box of the test case `id` that finds the row by its id at every read and write.
    ///
    /// `ForEach($studio.caseRows)` bound each row by its position. Text that reached a row's box after that
    /// row was removed, or after a row above it was, went to a position that no longer existed, a crash
    /// (index out of range), or that held another row, whose text it replaced (DESK-9). Now a write for a
    /// removed row is dropped, and a write for a moved row reaches that row.
    private func caseField(_ id: CaseRow.ID, _ field: WritableKeyPath<CaseRow, String>) -> Binding<String> {
        let workspace = studio
        return Binding {
            workspace.caseRows.first { $0.id == id }?[keyPath: field] ?? ""
        } set: { text in
            guard let index = workspace.caseRows.firstIndex(where: { $0.id == id }) else {
                return
            }
            workspace.caseRows[index][keyPath: field] = text
        }
    }

    @ViewBuilder
    private func removeCaseButton(id: CaseRow.ID, number: Int) -> some View {
        if studio.caseRows.count > 1 {
            Button {
                studio.caseRows.removeAll { $0.id == id }
            } label: {
                Image(systemName: "minus.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 12)
            .accessibilityLabel(AccessibilityNames.removeTestCase(number: number))
        }
    }
}
