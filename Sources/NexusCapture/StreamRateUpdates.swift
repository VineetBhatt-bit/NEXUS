// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Gives a running screen-analysis stream the rate the user chose, one change at a time.
///
/// - Changes are applied in order and never two at once. A change asked for while another is being
///   applied waits for it, then applies the rate asked for by then, so a quick series of changes always
///   ends at the latest rate, never an older one.
/// - A rate that differs from the one the stream started with is applied as soon as it is asked for,
///   which covers a change made while the stream was still starting: the controller asks for the
///   current rate once the stream runs.
/// - `applied` is the rate the stream was last configured with. When a change fails, `applied` keeps
///   the rate before it and `failure` says why, until the stream is at the rate asked for again.
///
/// It touches no stream itself: `apply` does. Tests pass a closure that records the rates.
@MainActor
final class StreamRateUpdates {
    typealias Apply = @MainActor (ScreenAnalysisRate) async throws -> Void

    /// The rate the stream was last configured with.
    private(set) var applied: ScreenAnalysisRate
    /// Why the latest change was not applied, or nil when the stream runs at the rate asked for or a
    /// change is still being applied.
    private(set) var failure: String?
    /// The task applying changes, so a test can wait for it; nil when none runs.
    private(set) var running: Task<Void, Never>?
    private var wanted: ScreenAnalysisRate
    private var ended = false
    private let apply: Apply

    /// For a stream that started at `rate`.
    init(startedAt rate: ScreenAnalysisRate, apply: @escaping Apply) {
        applied = rate
        wanted = rate
        self.apply = apply
    }

    /// Asks for `rate`. It is applied at once, or after the change being applied.
    func request(_ rate: ScreenAnalysisRate) {
        guard !ended else {
            return
        }
        wanted = rate
        guard running == nil else {
            return
        }
        running = Task { [weak self] in
            await self?.applyWanted()
        }
    }

    /// The stream stopped: nothing more is applied.
    func end() {
        ended = true
    }

    private func applyWanted() async {
        while !ended, wanted != applied {
            let rate = wanted
            do {
                try await apply(rate)
                applied = rate
                failure = nil
            } catch {
                failure = error.localizedDescription
                // Retry only for a rate asked for while this one failed.
                if wanted == rate {
                    break
                }
            }
        }
        if wanted == applied {
            failure = nil
        }
        running = nil
    }
}
