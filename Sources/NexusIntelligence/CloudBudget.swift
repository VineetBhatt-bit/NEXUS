// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// How much of the cloud prompt budget a cloud request's messages may use, in estimated tokens: the
/// budget less the chat template's reserve and, with a reviewed image, the image's reserve. These
/// are the reserves a local request takes (`LocalBudget`).
///
/// A cloud request is fitted to it as a local request is fitted to its window (INFE-1): the
/// attachments are shortened first, and a request whose question alone does not fit is refused
/// before anything is sent. Providers count tokens with their own tokenizers, which the app does
/// not have. `TokenEstimate` was measured above the real count for most text with one local model,
/// so the budget errs towards refusing; a provider may still refuse a prompt that passes it.
struct CloudBudget: Equatable {
    /// The budgets the engine accepts. The API configuration page offers
    /// `InferenceConfiguration.cloudPromptChoices`.
    static let range = 4_096...1_048_576

    let inputTokens: Int

    init(promptTokens: Int, image: Bool) throws {
        guard Self.range.contains(promptTokens) else {
            throw InferenceFailure.invalid("Choose a cloud prompt budget of 4,096–1,048,576 tokens under "
                                           + "API configuration.")
        }
        inputTokens = promptTokens - LocalBudget.templateReserve - (image ? LocalBudget.imageReserve : 0)
    }
}
