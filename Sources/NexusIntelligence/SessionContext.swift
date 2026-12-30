// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Session context: how many earlier turns from the same page a prompt carries, newest first.
///
/// A request carries the page's newest `RequestBuilder.historyLimit` turns. Its prompt sends the
/// newest `historyTurnLimit` of those that it may: a cloud prompt only turns that may be shared
/// (DATA-7), and a prompt too large for its budget fewer still. Fewer turns send less earlier text,
/// locally and to a cloud provider; more give follow-up questions more context but take more of the
/// window or the cloud prompt budget.
public extension InferenceConfiguration {
    /// The default, and the behaviour before the setting existed: the newest four earlier turns.
    static let defaultHistoryTurns = 4
    /// The most a prompt carries: every earlier turn a request carries.
    static let maximumHistoryTurns = RequestBuilder.historyLimit
    /// The choices the Models page offers: none, and every number up to the most.
    static let historyTurnChoices = Array(0...maximumHistoryTurns)

    /// `historyTurns` within 0...`maximumHistoryTurns`: what a prompt is allowed to carry.
    var historyTurnLimit: Int {
        Self.clampedHistoryTurns(historyTurns)
    }

    /// `turns` within 0...`maximumHistoryTurns`.
    static func clampedHistoryTurns(_ turns: Int) -> Int {
        min(max(turns, 0), maximumHistoryTurns)
    }
}
