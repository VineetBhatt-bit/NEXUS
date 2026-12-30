// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusIntelligence

/// The Models page's "Check model" row (model health check, inventory only). Nothing is checked
/// until the button is pressed: the row starts no check when it appears.
struct ModelCheckRow: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(ModelCheckText.target(studio.modelToCheck))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 12)
                Button {
                    Task {
                        await studio.checkModel()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if studio.checkingModel {
                            // Hidden from assistive apps, so the button stays a button while it works.
                            ProgressView()
                                .controlSize(.mini)
                                .accessibilityHidden(true)
                        }
                        Text("Check model")
                    }
                }
                .secondaryActionButton()
                .controlSize(.small)
                .disabled(studio.checkingModel || studio.modelToCheck == nil)
            }
            if let report = studio.modelHealth {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Circle()
                        .fill(report.isLoadable ? NexusTheme.accent : NexusTheme.warning)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(ModelCheckText.summary(report))
                            .fixedSize(horizontal: false, vertical: true)
                        if let details = report.details {
                            Text(ModelCheckText.facts(details))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                // One element: the finding, then what Ollama said about the model.
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .wellBackground(cornerRadius: 10)
    }
}

/// An inventory row's parameter size and quantisation, and a badge when the model does not fit in
/// the memory routing uses.
struct ModelFacts: View {
    let model: LocalModel
    let memory: MemoryBudget

    var body: some View {
        HStack(spacing: 8) {
            if let labels = ModelCheckText.inventoryLabels(model) {
                Text(labels)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if !memory.fits(model) {
                Text("Exceeds memory")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(NexusTheme.warning)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .pillBackground(tint: NexusTheme.warning)
            }
        }
    }
}

/// The Dashboard's warning that the model the next request would use does not fit in memory.
struct MemoryWarningNote: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(NexusTheme.warning)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
