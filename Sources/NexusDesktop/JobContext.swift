// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusIntelligence

// MARK: - Workspace: job description and generated questions

extension Workspace {
    /// The job description being edited (job-description context), forwarded from `SavedData`.
    var jobDescription: String {
        get { saved.jobDescription }
        set { saved.jobDescription = newValue }
    }

    /// The job description as last saved or loaded, or "" when the vault holds none.
    var savedJobDescription: String {
        saved.savedJobDescription
    }

    /// What a request that includes the job description attaches: the text being edited, without surrounding
    /// white space and cut to `JobDescription.characterLimit`, saved or not. Empty when there is none.
    var attachableJobDescription: String {
        JobDescription.prepared(saved.jobDescription)
    }

    /// Saves the job description in the encrypted vault, or deletes the saved one when the text is empty.
    func saveJobDescription() async {
        await saved.saveJobDescription()
    }

    /// The latest run asks for a new practice question (question bank).
    var runGeneratesQuestion: Bool {
        answers.runGeneratesQuestion
    }

    /// The label over the Mock page's question.
    var mockQuestionLabel: String {
        mock.questionLabel
    }

    /// The Mock page's switch that includes the job description in "New question".
    var mockUsesJobDescription: Bool {
        get { mock.useJobDescription }
        set { mock.useJobDescription = newValue }
    }

    /// "New question" on the Mock page (question bank): asks the model for one new practice question for the
    /// current track, with the job description only when the Mock page's own switch includes it.
    ///
    /// It goes the way every answer goes, through `AnswerSession` and the engine, so a cloud request needs the
    /// session's cloud consent and is checked against the sharing switches as any other: an included job
    /// description needs "Allow job description in cloud requests". The request carries no earlier turn. The
    /// reply becomes the current question only through `QuestionBank.extract`, never a turn or a saved
    /// answer. Like "Next question", it clears the reply when it starts.
    func generateMockQuestion() {
        guard !answers.busy else {
            return
        }
        let bank = mock.questionBankRequest(jobDescription: attachableJobDescription)
        var request = AnswerRequest(
            prompt: QuestionBank.requestLabel,
            mode: .mock,
            origin: .mock,
            page: .mock,
            language: language.displayName,
            attachments: LiveAttachments(),
            configuration: config
        )
        request.questionBank = bank
        let held: Set<ContextSource> = bank.jobDescription.isEmpty ? [] : [.jobDescription]
        request.onAnswer = mock.questionRecorder(held: held, run: { [weak self] in self?.answers.lastRecord })
        mock.reply = ""
        answers.ask(request)
    }
}

// MARK: - Knowledge page

/// What the Knowledge page says about the job description. Provisional: the words await the owner's review.
enum JobDescriptionText {
    static let explanation = "Optional. Paste the posting for the role you are preparing for. It is treated as "
        + "untrusted text: masked like the profile, cut to \(JobDescription.characterLimit.formatted()) "
        + "characters, and sent only as evidence, when you include it on the Live page or for a new Mock "
        + "question. Of those characters, \(promptLimit): fewer of them in accented or non-Latin text, and less "
        + "when a prompt must shrink to fit. A cloud request needs its own sharing switch. It is kept in the "
        + "encrypted vault only if you save it."

    static let shortened = "Only the first \(JobDescription.characterLimit.formatted()) characters are used and "
        + "saved. Of those, \(promptLimit)."

    /// The prompt's own clip (`JobDescription.promptByteLimit`), which counts bytes, not characters.
    private static let promptLimit = "a prompt carries at most \(JobDescription.promptByteLimit.formatted()) bytes"

    /// Whether the text being edited is saved, as the card says it under the Save button.
    static func saveState(edited: String, saved: String) -> String {
        let prepared = JobDescription.prepared(edited)
        if prepared == saved {
            return saved.isEmpty ? "" : "Saved in the encrypted vault."
        }
        if prepared.isEmpty {
            return "Not saved: saving now deletes the saved job description."
        }
        return "Not saved. It is used only when you include it, and kept only if you save it."
    }
}

/// The Knowledge page's job description, beside the profile (job-description context).
struct JobDescriptionCard: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        Card("Job description") {
            Text(JobDescriptionText.explanation)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            JobDescriptionEditor(text: $studio.jobDescription)

            if JobDescription.isShortened(studio.jobDescription) {
                Text(JobDescriptionText.shortened)
                    .font(.caption)
                    .foregroundStyle(NexusTheme.warning)
            }

            HairlineDivider()

            SessionWrapLayout(spacing: 12, rowSpacing: 8) {
                Button("Save job description") {
                    Task { await studio.saveJobDescription() }
                }
                .primaryActionButton()
                .disabled(studio.attachableJobDescription == studio.savedJobDescription)

                let state = JobDescriptionText.saveState(edited: studio.jobDescription,
                                                         saved: studio.savedJobDescription)
                if !state.isEmpty {
                    Text(state)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// The job description text in a well, with a hint while it is empty, as the profile's editor has.
private struct JobDescriptionEditor: View {
    @Binding var text: String

    var body: some View {
        TextEditor(text: $text)
            .font(.body)
            .scrollContentBackground(.hidden)
            .padding(8)
            .frame(height: 160)
            .background(alignment: .topLeading) {
                if text.isEmpty {
                    Text("Paste a job description here.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 13)
                        .padding(.top, 8)
                        .padding(.trailing, 16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .wellBackground(cornerRadius: 10)
            .accessibilityLabel("Job description")
    }
}

// MARK: - Live page

/// The Live page's switch that includes the job description, beside "Include confirmed profile".
struct JobDescriptionToggle: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        Toggle("Include job description", isOn: $studio.useJobDescription)
            .disabled(studio.attachableJobDescription.isEmpty)
            .toggleStyle(.checkbox)
    }
}

// MARK: - Mock page

/// "New question" on the Mock page (question bank).
struct NewQuestionButton: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        Button {
            studio.generateMockQuestion()
        } label: {
            Label("New question", systemImage: "wand.and.stars")
        }
        .secondaryActionButton()
        .disabled(studio.busy)
        .help("Ask the model for one new practice question for this track. It is not checked.")
    }
}

/// Under the Mock page's buttons: the switch that includes the job description in "New question", and the
/// request's progress while it runs, since the model's raw reply is not shown as a response.
struct QuestionBankStatus: View {
    @EnvironmentObject var studio: Workspace

    private var generating: Bool {
        studio.busy && studio.runKind == .mock && studio.runGeneratesQuestion
    }

    var body: some View {
        Toggle("Include job description in new questions", isOn: $studio.mockUsesJobDescription)
            .disabled(studio.attachableJobDescription.isEmpty || studio.busy)
            .toggleStyle(.checkbox)
        if generating {
            HStack(spacing: 12) {
                GeneratingIndicator(text: studio.route.isEmpty ? "Asking for a new question…" : studio.route)
                Button("Cancel") { studio.cancelAnswer() }
                    .secondaryActionButton()
                    .controlSize(.small)
            }
        }
    }
}
