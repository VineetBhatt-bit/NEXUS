// Copyright (c) 2026 Vineet Bhatt
import AppKit
import NexusCapture
import NexusIntelligence
import SwiftUI

/// The spoken-question review on the Live page (DESK-R1). It shows the question and the exact
/// transcript excerpt that "Answer spoken question" will send, and sends nothing until asked.
struct SpokenQuestionCard: View {
    @EnvironmentObject var studio: Workspace
    @ObservedObject var capture: CaptureController
    let review: SpokenQuestionReview
    /// The user's Ask shortcut, ⌘↩ unless changed in Settings.
    @ObservedObject var shortcuts = ShortcutSettings.shared

    /// Small print wider than this is hard to read on a wide window, so notes stop here.
    private static let readableWidth: CGFloat = 640

    var body: some View {
        Card("Spoken question") {
            header
            questionEditor
            HairlineDivider()
            linesList
            HairlineDivider()
            excerptPreview
            alsoSent
            sharingWarnings
            actions
        }
    }

    // MARK: Parts

    private var header: some View {
        let newer = review.newerSpeech(in: capture.lines)
        let frozen = review.frozenAt.formatted(date: .omitted, time: .standard)
        let after = studio.reviewScreenText == nil
            ? "Speech after this is not included."
            : "Speech and screen text after this are not included."
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("Frozen at \(frozen). " + after)
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if newer > 0 {
                Button("Review newer speech (\(newer))") {
                    studio.reviewSpokenQuestion()
                }
                .secondaryActionButton()
                .controlSize(.small)
                .fixedSize()
                .help("Freeze the transcript again. Your edits to this review are replaced.")
            }
        }
    }

    private var questionEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            PromptEditor(label: "Question to answer", text: questionBinding, height: 60)
            note("Suggested from the transcript, usually the interviewer's newest question. Edit it if it "
                 + "was misheard. It is saved with the answer when history is on.")
            if review.sentQuestion != review.question.trimmingCharacters(in: .whitespacesAndNewlines) {
                WarningCallout("Will be sent as: " + review.sentQuestion)
            }
        }
    }

    private var linesList: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                sectionLabel("Tick the lines to send as the transcript")
                note("The question line is always sent as transcribed; editing the question does not change it. "
                     + "To leave it out, use another line as the question and untick it, or discard the review.")
            }
            // A bordered box, so a list taller than the box reads as scrolled rather than cut off.
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(review.lines) { line in
                        lineRow(line)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 180)
            .wellBackground(cornerRadius: 10)
        }
    }

    /// One heard line: its checkbox, the source and the words, which wrap under the source in a
    /// narrow window, and any tags on a line of their own under the words.
    private func lineRow(_ line: TranscriptLine) -> some View {
        let isQuestion = line.id == review.anchor
        let leftOut = review.leftOutToFit.contains(line.id)
        // A line can read the same as another, such as "Okay." heard twice; its place tells them apart.
        let number = (review.lines.firstIndex { $0.id == line.id } ?? 0) + 1
        let sameLine = review.lines.filter { $0.rendered == line.rendered }.count > 1
        let sameWords = review.lines.filter { $0.text == line.text }.count > 1
        let source = Text(line.source)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
        let words = Text(verbatim: line.text)
            .font(.callout)
            // Not greyed out: the words must stay readable, and the tag says they were left out.
            .foregroundStyle(.primary)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Toggle(isOn: selection(for: line.id)) {
                EmptyView()
            }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .disabled(isQuestion)
            // No accessibility value: SwiftUI gives a checkbox's custom value to assistive apps as
            // its value description, empty or not, which VoiceOver may speak instead of "checked"
            // or "unchecked" (M3). The tags go in the label.
            .accessibilityLabel(Self.checkboxLabel(for: line, isQuestion: isQuestion, leftOut: leftOut,
                                                   number: sameLine ? number : nil))
            VStack(alignment: .leading, spacing: 4) {
                (source + Text(verbatim: "  ") + words)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if isQuestion || !line.isFinal || leftOut {
                    HStack(spacing: 8) {
                        if isQuestion {
                            tag("Question", tint: NexusTheme.accent)
                        }
                        if !line.isFinal {
                            tag("still being transcribed")
                        }
                        if leftOut {
                            tag("left out to fit")
                        }
                    }
                }
            }
            Spacer(minLength: 8)
            if !isQuestion {
                Button("Use as question") {
                    studio.spokenReview?.useAsQuestion(line.id)
                }
                .buttonStyle(.link)
                .font(.caption.weight(.medium))
                .fixedSize()
                .accessibilityLabel(AccessibilityNames.transcriptLine("Use as question: " + line.text,
                                                                      number: number, repeated: sameWords))
            }
        }
    }

    private var excerptPreview: some View {
        let size = review.excerpt.utf8.count.formatted()
        let limit = TranscriptExcerpt.byteLimit.formatted()
        return VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Will be sent as the transcript (\(size) of \(limit) bytes)")
            ScrollView {
                Text(verbatim: review.excerpt)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 140)
            .padding(12)
            .wellBackground(cornerRadius: 10)
            if review.hasMaskedText || !review.leftOutToFit.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if review.hasMaskedText {
                        note("[redacted] replaces text the filter matched.")
                    }
                    if !review.leftOutToFit.isEmpty {
                        note("Older ticked lines were left out to fit.")
                    }
                }
            }
            // What the filter cannot hide, and what a small local window shortens (DESK-R1).
            VStack(alignment: .leading, spacing: 8) {
                iconRow("eye.slash") {
                    note("The filter hides sk- keys, GitHub tokens and AWS key IDs, values written after "
                         + "\u{201C}password:\u{201D}, \u{201C}secret=\u{201D} or \u{201C}api_key:\u{201D}, email "
                         + "addresses, and the word after \u{201C}Bearer\u{201D}. It does not hide secrets said "
                         + "aloud, names or spoken numbers: untick lines you do not want to send.")
                }
                iconRow("scissors") {
                    note("If the local window is too small, earlier turns, OCR text and the profile are shortened "
                         + "first, then the oldest lines are dropped, and the answer's label says "
                         + "\u{201C}transcript shortened\u{201D}.")
                }
            }
            .padding(.top, 4)
        }
    }

    /// The other sources the answer sends, as a group of its own under a divider.
    @ViewBuilder private var alsoSent: some View {
        let notes = attachmentNotes
        let screen = studio.reviewScreenText
        if imageData != nil || screen != nil || !notes.isEmpty {
            HairlineDivider()
            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("Also sent")
                if let screen {
                    frozenScreenText(screen)
                }
                if let data = imageData, let image = NSImage(data: data) {
                    HStack(spacing: 8) {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(NexusTheme.hairline))
                        Text("The reviewed image")
                            .font(.callout)
                    }
                }
                ForEach(notes, id: \.self) { text in
                    iconRow("paperclip") {
                        Text(text)
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    /// The screen text frozen with the review, which answering sends instead of a newer reading
    /// (OCR-NOT-FROZEN), and when it was read from the Live page. Like any screen text, the prompt may
    /// shorten it to fit.
    private func frozenScreenText(_ screen: ScreenTextSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            iconRow("paperclip") {
                Text(Workspace.frozenScreenTextNote(screen))
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                Text(verbatim: screen.attached.trimmingCharacters(in: .newlines))
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 100)
            .padding(12)
            .wellBackground(cornerRadius: 10)
        }
    }

    @ViewBuilder private var sharingWarnings: some View {
        let warnings = studio.spokenSharingWarnings
        if !warnings.isEmpty {
            WarningCallout(warnings)
        }
    }

    /// The buttons, then the status; the status moves under the buttons when the row is too narrow.
    private var actions: some View {
        SessionWrapLayout(spacing: 12, rowSpacing: 8) {
            Button {
                studio.answerSpokenQuestion()
            } label: {
                Label(review.answeredAt == nil ? "Answer spoken question" : "Answer again", systemImage: "waveform")
            }
            .primaryActionButton()
            .keyboardShortcut(studio.returnAnswersSpokenReview ? shortcuts.keyboardShortcut(for: .ask) : nil)
            .disabled(studio.busy || !studio.authorized || !review.canSend)

            Button("Discard") {
                studio.discardSpokenReview()
            }
            .secondaryActionButton()

            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
    }

    // MARK: Helpers

    /// What assistive apps read for a line's checkbox: what ticking it does, the line, its place in
    /// the list when `number` is given (for a line that reads the same as another), then the tags
    /// the card shows under it, in the same order. Whether it is ticked is the checkbox's own value,
    /// which nothing replaces.
    static func checkboxLabel(for line: TranscriptLine, isQuestion: Bool, leftOut: Bool,
                              number: Int? = nil) -> String {
        var label = (isQuestion ? "Question line, always sent: " : "Send ") + line.rendered
        if let number {
            label = AccessibilityNames.transcriptLine(label, number: number, repeated: true)
        }
        if !line.isFinal {
            label += ", still being transcribed"
        }
        if leftOut {
            label += ", left out to fit"
        }
        return label
    }

    private var status: String {
        // Withdrawing consent removes the card, so it never needs to ask for consent itself.
        if studio.busy {
            return "An answer is being generated."
        }
        if !review.canSend {
            return "Enter the question to send."
        }
        if let answered = review.answeredAt {
            return "Answered at " + answered.formatted(date: .omitted, time: .standard) + "."
        }
        return studio.mode.rawValue + " · " + studio.config.mode.rawValue + " inference"
            + AskShortcutCaption.suffix(shortcuts.shortcut(for: .ask), answersSpokenQuestion: false)
    }

    private var imageData: Data? {
        studio.useImage ? capture.frozenJPEG : nil
    }

    private var attachmentNotes: [String] {
        var notes: [String] = []
        if studio.reviewMissesScreenText {
            notes.append("No screen text was shown when this review was frozen, so none is sent. Click "
                         + "\u{201C}Review again\u{2026}\u{201D} to include the screen text shown now.")
        }
        if studio.useProfile && !studio.sessionProfile.isEmpty {
            notes.append("Your confirmed profile.")
        }
        if studio.useJobDescription && !studio.attachableJobDescription.isEmpty {
            notes.append("The job description.")
        }
        let earlier = studio.spokenEarlierTurnsSent
        if earlier > 0 {
            let turns = earlier == 1
                ? "1 earlier Live question and answer"
                : "\(earlier) earlier Live questions and answers"
            // A cloud request has no window to fit; a local one may send fewer, shortened.
            notes.append(studio.config.mode == .cloud ? turns + "." : "Up to " + turns + ".")
        }
        return notes
    }

    private var questionBinding: Binding<String> {
        Binding(
            get: { studio.spokenReview?.question ?? "" },
            set: { studio.spokenReview?.question = $0 }
        )
    }

    private func selection(for id: TranscriptLine.ID) -> Binding<Bool> {
        Binding(
            get: { studio.spokenReview?.selected.contains(id) ?? false },
            set: { studio.spokenReview?.setSelected(id, $0) }
        )
    }

    /// The label over a part of the card, in the same style as a text field's label, read as a heading.
    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }

    /// Privacy-relevant guidance, so at callout size rather than caption size.
    private func note(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: Self.readableWidth, alignment: .leading)
    }

    /// A small symbol before a line of text. The symbol only repeats what the words say, so assistive
    /// apps skip it.
    private func iconRow<Content: View>(_ symbol: String, tint: Color? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.secondary))
                .frame(width: 16)
                .accessibilityHidden(true)
            content()
        }
    }

    /// A line's tag: "Question" in the accent colour, the others neutral. The words are the tag.
    private func tag(_ text: String, tint: Color? = nil) -> some View {
        Text(text)
            .font(.system(size: 11, weight: tint == nil ? .medium : .semibold))
            .foregroundStyle(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary))
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .pillBackground(tint: tint)
            .fixedSize()
    }
}

extension KeyboardShortcut {
    /// ⌘↩, which answers the Live page's typed question or, while one waits, the spoken-question review.
    static let generateShortcut = KeyboardShortcut(.return, modifiers: .command)
}
