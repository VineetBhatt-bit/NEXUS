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

    var body: some View {
        Card("Spoken question", glow: NexusTheme.violet) {
            header
            questionEditor
            GlassDivider()
            linesList
            GlassDivider()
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
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("Frozen at \(frozen). Speech after this is not included.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if newer > 0 {
                Button("Review newer speech (\(newer))") {
                    studio.reviewSpokenQuestion()
                }
                .glassSecondaryButton()
                .controlSize(.small)
                .help("Freeze the transcript again. Your edits to this review are replaced.")
            }
        }
    }

    private var questionEditor: some View {
        VStack(alignment: .leading, spacing: 6) {
            PromptEditor(label: "Question to answer", text: questionBinding, height: 60)
            Text("Suggested from the transcript, usually the interviewer's newest question. Edit it if it "
                 + "was misheard. It is saved with the answer when history is on.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if review.sentQuestion != review.question.trimmingCharacters(in: .whitespacesAndNewlines) {
                Text(verbatim: "Will be sent as: " + review.sentQuestion)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var linesList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Tick the lines to send as the transcript")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            note("The question line is always sent as transcribed; editing the question does not change it. "
                 + "To leave it out, use another line as the question and untick it, or discard the review.")
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(review.lines) { line in
                        lineRow(line)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 180)
        }
    }

    private func lineRow(_ line: TranscriptLine) -> some View {
        let isQuestion = line.id == review.anchor
        let leftOut = review.leftOutToFit.contains(line.id)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Toggle(isOn: selection(for: line.id)) {
                EmptyView()
            }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .disabled(isQuestion)
            .accessibilityLabel((isQuestion ? "Question line, always sent: " : "Send ") + line.rendered)
            .accessibilityValue(leftOut ? "left out to fit" : (line.isFinal ? "" : "still being transcribed"))
            Text(line.source)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(verbatim: line.text)
                .font(.callout)
                .foregroundStyle(leftOut ? .tertiary : .primary)
                .textSelection(.enabled)
            if isQuestion {
                Text("Question")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(NexusTheme.violet)
            }
            if !line.isFinal {
                Text("still being transcribed")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if leftOut {
                Text("left out to fit")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if !isQuestion {
                Button("Use as question") {
                    studio.spokenReview?.useAsQuestion(line.id)
                }
                .buttonStyle(.link)
                .font(.caption)
                .accessibilityLabel("Use as question: " + line.text)
            }
        }
    }

    private var excerptPreview: some View {
        let size = review.excerpt.utf8.count.formatted()
        let limit = TranscriptExcerpt.byteLimit.formatted()
        return VStack(alignment: .leading, spacing: 6) {
            Text("Will be sent as the transcript (\(size) of \(limit) bytes)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            ScrollView {
                Text(verbatim: review.excerpt)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 140)
            .padding(8)
            .background(.background.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.12)))
            if review.hasMaskedText {
                note("[redacted] replaces text the filter matched.")
            }
            if !review.leftOutToFit.isEmpty {
                note("Older ticked lines were left out to fit.")
            }
            note("The filter hides sk- keys, GitHub tokens and AWS key IDs, values written after "
                 + "\u{201C}password:\u{201D}, \u{201C}secret=\u{201D} or \u{201C}api_key:\u{201D}, email "
                 + "addresses, and the word after \u{201C}Bearer\u{201D}. It does not hide secrets said aloud, "
                 + "names or spoken numbers: untick lines you do not want to send.")
            note("If the local window is too small, earlier turns, OCR text and the profile are shortened "
                 + "first, then the oldest lines are dropped, and the answer's label says "
                 + "\u{201C}transcript shortened\u{201D}.")
        }
    }

    @ViewBuilder private var alsoSent: some View {
        let notes = attachmentNotes
        if imageData != nil || !notes.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Also sent")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                if let data = imageData, let image = NSImage(data: data) {
                    HStack(spacing: 8) {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        Text("The reviewed image")
                            .font(.callout)
                    }
                }
                ForEach(notes, id: \.self) { text in
                    Text(text)
                        .font(.callout)
                }
            }
        }
    }

    @ViewBuilder private var sharingWarnings: some View {
        let warnings = studio.spokenSharingWarnings
        if !warnings.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(warnings, id: \.self) { text in
                    Label(text, systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Button {
                studio.answerSpokenQuestion()
            } label: {
                Label(review.answeredAt == nil ? "Answer spoken question" : "Answer again", systemImage: "waveform")
            }
            .glassProminentButton()
            .keyboardShortcut(studio.returnAnswersSpokenReview ? .generateShortcut : nil)
            .disabled(studio.busy || !studio.authorized || !review.canSend)

            Button("Discard") {
                studio.discardSpokenReview()
            }
            .glassSecondaryButton()

            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Helpers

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
        return studio.mode.rawValue + " · " + studio.config.mode.rawValue + " inference · ⌘↩"
    }

    private var imageData: Data? {
        studio.useImage ? capture.frozenJPEG : nil
    }

    private var attachmentNotes: [String] {
        var notes: [String] = []
        if studio.attachesScreenText {
            notes.append("The current OCR text from the selected region, read when you send. It is not part of "
                         + "this review.")
        }
        if studio.useProfile && !studio.sessionProfile.isEmpty {
            notes.append("Your confirmed profile.")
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

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

extension KeyboardShortcut {
    /// ⌘↩, which answers the Live page's typed question or, while one waits, the spoken-question review.
    static let generateShortcut = KeyboardShortcut(.return, modifiers: .command)
}
