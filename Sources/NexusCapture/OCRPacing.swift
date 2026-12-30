// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// When screen analysis reads a frame that differs from the frame it read last. Pure: the caller
/// passes the time, in seconds of system uptime, and nothing here waits or reads.
///
/// - A large change (`FrameChange.isLarge`) is read at the chosen rate: once the chosen interval has
///   passed since the last read. Reading one returns small changes to the chosen rate too.
/// - A small change is read once the small-change interval has passed. It starts at the chosen
///   interval and doubles after each read of a small change, up to `longestInterval`, so a screen that
///   is nearly static (a blinking caret, a ticking clock) is read less and less often, while a small
///   change still waits at most `longestInterval`.
/// - No interval is ever shorter than the chosen one, so reads never come faster than the user's
///   chosen rate. An identical frame is never read and leaves the pacing as it is.
struct OCRPacing: Equatable, Sendable {
    /// The longest a small change waits after the last read, in seconds, unless the chosen interval
    /// is longer still.
    static let longestWait: TimeInterval = 4

    enum Decision: Equatable, Sendable {
        /// Read the frame now.
        case read
        /// Hold the frame back; the change is due at this time.
        case wait(until: TimeInterval)
    }

    /// The rate the user chose.
    private(set) var rate: ScreenAnalysisRate
    /// The shortest time from the last read to the read of a small change, now.
    private(set) var smallChangeInterval: TimeInterval
    /// When the last frame was read; nil before the first read.
    private(set) var lastRead: TimeInterval?

    init(rate: ScreenAnalysisRate) {
        self.rate = rate
        smallChangeInterval = 1 / rate.framesPerSecond
    }

    /// The time between two frames at the chosen rate.
    var chosenInterval: TimeInterval {
        1 / rate.framesPerSecond
    }

    /// The most the small-change interval grows to.
    var longestInterval: TimeInterval {
        max(chosenInterval, Self.longestWait)
    }

    /// Whether a frame whose change since the last read is `large` (or small) is read at `now`.
    func decision(large: Bool, at now: TimeInterval) -> Decision {
        guard let lastRead else {
            return .read
        }
        let due = lastRead + (large ? chosenInterval : smallChangeInterval)
        return now >= due ? .read : .wait(until: due)
    }

    /// Records a read at `now` of a `large` change (or of a new region, which counts as large) or of a
    /// small one.
    mutating func recordRead(large: Bool, at now: TimeInterval) {
        lastRead = now
        smallChangeInterval = large ? chosenInterval : min(smallChangeInterval * 2, longestInterval)
    }

    /// The user chose `rate`. It applies to the next decision, and small changes start again from it.
    mutating func choose(_ rate: ScreenAnalysisRate) {
        self.rate = rate
        smallChangeInterval = chosenInterval
    }
}

/// The one deferred check of the latest frame that screen analysis keeps, so a change the pacing held
/// back is read when it is due even if no newer frame arrives: ScreenCaptureKit sends no new complete
/// frame while the screen stays as it is. Scheduling a check replaces the one before.
///
/// Not thread-safe: call it only on the queue the checks run on, which orders every use of
/// `generation`.
final class FrameRecheck {
    /// Added to each delay, so a check does not run a moment before it is due.
    static let margin: TimeInterval = 0.01

    private var generation = 0

    /// Cancels the scheduled check and, when `due` is not nil, runs `check` on `queue` at `due`, in
    /// seconds of system uptime, unless another call replaces it first.
    func replace(at due: TimeInterval?, on queue: DispatchQueue,
                 now: TimeInterval = ProcessInfo.processInfo.systemUptime, check: @escaping () -> Void) {
        generation += 1
        guard let due else {
            return
        }
        let scheduled = generation
        let delay = max(0, due - now) + Self.margin
        queue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.generation == scheduled else {
                return
            }
            check()
        }
    }

    /// Cancels the scheduled check.
    func cancel() {
        generation += 1
    }
}
