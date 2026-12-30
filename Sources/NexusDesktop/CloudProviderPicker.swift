// Copyright (c) 2026 Vineet Bhatt
import NexusIntelligence
import SwiftUI

/// The Cloud provider card's choice of protocol (M5, native providers): OpenAI-compatible, Anthropic
/// or Gemini, with Groq as an OpenAI-compatible preset.
///
/// Picking a kind, or the Groq preset, goes through `InferenceConfiguration.chooseCloudProvider` and
/// `apply(_:)`, which withdraw cloud consent and sharing. The Workspace then stops an answer that could
/// still reach a cloud provider (CRIT-1). Save provider remembers the kind with the endpoint.
struct CloudProviderPicker: View {
    @EnvironmentObject var studio: Workspace

    var body: some View {
        HStack(spacing: 12) {
            Picker("Cloud provider kind", selection: kind) {
                ForEach(CloudProviderKind.allCases) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .labelsHidden()
            .fixedSize()
            if studio.config.cloudProvider == .openAICompatible {
                Button("Use Groq") {
                    studio.config.apply(.groq)
                }
                .secondaryActionButton()
                .help("Fills in Groq's OpenAI-compatible endpoint, " + CloudProviderPreset.groq.endpoint + ".")
            }
        }
    }

    private var kind: Binding<CloudProviderKind> {
        Binding(
            get: { studio.config.cloudProvider },
            set: { studio.config.chooseCloudProvider($0) }
        )
    }
}
