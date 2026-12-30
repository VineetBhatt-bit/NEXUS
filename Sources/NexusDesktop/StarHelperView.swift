// Copyright (c) 2026 Vineet Bhatt
import SwiftUI

/// The Mock page's optional STAR helper, on the behavioural tracks only (`MockInterview.offersStarHelper`):
/// a field each for the Situation, Task, Action and Result, a line that names the empty ones, and a
/// button that puts the outline into "Your response", asking first when that would replace text typed
/// there. "Review my response" and "Score against the rubric" are unchanged: they send the response,
/// never the outline.
///
/// Provisional: every word here, and assembling the outline without element names, wait for the
/// owner's approval, like the wording of the rubric card.
struct StarHelperSection: View {
    @EnvironmentObject var studio: Workspace
    @State private var expanded = false
    @State private var confirmingReplace = false

    var body: some View {
        if studio.mock.offersStarHelper {
            DisclosureGroup(isExpanded: $expanded) {
                fields
                    .padding(.top, 8)
            } label: {
                Label("STAR helper (optional)", systemImage: "list.number")
                    .font(.callout)
            }
            .onAppear {
                // An outline with text opens with the page, so it is not left behind a closed group.
                if !studio.mock.star.isEmpty {
                    expanded = true
                }
            }
            .confirmationDialog("Replace your response with the STAR outline?", isPresented: $confirmingReplace) {
                Button("Replace response") {
                    studio.mock.useStarStory(replacingTypedText: true)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The text in Your response is replaced by the outline, in STAR order.")
            }
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Outline your story, then put it into your response. Nothing here is sent until it is there.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(StarElement.allCases) { element in
                PromptEditor(label: element.rawValue, text: text(for: element), height: 56) {
                    Text(element.hint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    check
                    Spacer(minLength: 12)
                    useButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    check
                    useButton
                }
            }
        }
    }

    /// The empty-element check: names the empty elements, or says every element has text.
    private var check: some View {
        let complete = studio.mock.star.emptyElements.isEmpty
        return Label {
            Text(verbatim: studio.mock.star.checkSummary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: complete ? "checkmark.circle" : "circle.dashed")
                .accessibilityHidden(true)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    private var useButton: some View {
        Button {
            if studio.mock.starWouldReplaceReply {
                confirmingReplace = true
            } else {
                studio.mock.useStarStory()
            }
        } label: {
            Label("Use as my response", systemImage: "text.append")
        }
        .secondaryActionButton()
        .disabled(studio.mock.star.isEmpty)
    }

    private func text(for element: StarElement) -> Binding<String> {
        Binding(
            get: { studio.mock.star[element] },
            set: { studio.mock.star[element] = $0 }
        )
    }
}
