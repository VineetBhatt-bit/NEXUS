// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Which installed model answers a local request. `InferenceEngine` asks here for every local
/// answer, and the app asks here to name the model a request would use (M3), so the two cannot
/// disagree.
public enum LocalRouting {
    /// The installed model a local request uses.
    ///
    /// A preferred model, when one is set, is used if it is installed and refused if it is not;
    /// another model never replaces it, and its size is not checked against `memory`. Without one,
    /// the request's difficulty decides: the smallest model for a quick question, the largest for a
    /// deep one, and a coding model for code. A request with an image needs a model that reads
    /// images.
    ///
    /// Without a preferred model the choice is also memory-aware: only models that fit in `memory`
    /// are considered while any eligible one does, so a deep question takes the largest model that
    /// fits. When none fits, the smallest eligible model is used, as the least likely to swap or
    /// fail to load, and the app warns that it does not fit.
    ///
    /// - Throws: `InferenceFailure.noLocalModel`, `.noVisionModel` or `.deniedModel`.
    public static func model(for request: InterviewRequest, in models: [LocalModel], preferred: String,
                             memory: MemoryBudget = .thisMac) throws -> LocalModel {
        try Difficulty.classify(request).choose(models, preferred: preferred, vision: request.image != nil,
                                                memory: memory)
    }
}
