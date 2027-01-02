// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// A cloud provider's refusal of a request: its HTTP status, the wait it asked for with a
/// Retry-After header, and a filtered excerpt of its reply. The engine reports it as
/// `InferenceFailure.rejected(status, excerpt:)` once it is not retried.
struct ProviderRejection: Error, Equatable {
    let status: Int
    /// Seconds from when the refusal arrived, or nil when the provider asked for no wait or the
    /// header could not be read.
    let retryAfter: TimeInterval?
    /// What the reply said, filtered (INT-7), or nil when it said nothing readable.
    var excerpt: ProviderErrorExcerpt? = nil
}

/// Bounded retries with exponential backoff for a cloud request's transient failures (INT-8).
///
/// - Only a lost connection and HTTP 429, 502, 503, 504 and 529 are retried. Every other HTTP 4xx and
///   5xx ends the request at once, and so does any failure after answer text has arrived, or after
///   the provider answered with a success status: the engine raises those as other error types,
///   which this policy never retries. A lost connection is therefore retried only before any
///   response arrived.
/// - Before retry `n` the request waits `initialDelay × 2^(n−1)`, at most `maximumDelay`.
/// - A Retry-After wait is honoured up to `retryAfterCap`: the request waits the longer of it and
///   the backoff. A provider that asks for longer is not retried, so the user is not kept waiting.
/// - `attempts` counts every attempt, the first included.
struct RetryPolicy: Sendable, Equatable {
    var attempts: Int
    var initialDelay: TimeInterval
    var maximumDelay: TimeInterval
    var retryAfterCap: TimeInterval

    /// Provisional values (2026-12-30), awaiting the owner's approval: three attempts in all,
    /// waits of 1 s and 2 s, and Retry-After honoured up to 10 s.
    static let cloud = RetryPolicy(attempts: 3, initialDelay: 1, maximumDelay: 8, retryAfterCap: 10)

    /// The HTTP statuses a cloud request is retried after, whatever the provider's kind. 529 is the
    /// overloaded_error of Anthropic's Messages API, which documents it as temporary.
    static let transientStatuses: Set<Int> = [429, 502, 503, 504, 529]

    enum Verdict: Equatable {
        /// Retry, waiting at least the provider's Retry-After when it gave one.
        case retry(retryAfter: TimeInterval?)
        case stop
    }

    /// Whether `error` is a transient failure worth another attempt.
    static func verdict(for error: Error) -> Verdict {
        if let rejection = error as? ProviderRejection {
            guard transientStatuses.contains(rejection.status) else {
                return .stop
            }
            return .retry(retryAfter: rejection.retryAfter)
        }
        if let error = error as? URLError, error.code == .networkConnectionLost {
            return .retry(retryAfter: nil)
        }
        return .stop
    }

    /// The exponential backoff before retry `retry`, counted from 1.
    func backoff(beforeRetry retry: Int) -> TimeInterval {
        guard retry > 0 else {
            return 0
        }
        let doublings = min(retry - 1, 30)
        return min(maximumDelay, initialDelay * Double(1 << doublings))
    }

    /// The wait before retry `retry` after `error`, or nil when the request must not be retried.
    func delay(beforeRetry retry: Int, after error: Error) -> TimeInterval? {
        guard retry > 0, retry < attempts, case .retry(let retryAfter) = Self.verdict(for: error) else {
            return nil
        }
        let backoff = backoff(beforeRetry: retry)
        guard let retryAfter else {
            return backoff
        }
        guard retryAfter <= retryAfterCap else {
            return nil
        }
        return max(backoff, retryAfter)
    }

    /// Runs `attempt` until it succeeds, fails for good or uses up the attempts.
    ///
    /// Before each retry it waits with `pause`, then calls `permit`, which throws to stop: the engine
    /// checks there that the task was not cancelled and that cloud consent and sharing still allow
    /// the request. An error from `pause` or `permit` ends the run.
    func run(pause: (TimeInterval) async throws -> Void, permit: () async throws -> Void,
             attempt: () async throws -> Void) async throws {
        var retry = 0
        while true {
            do {
                try await attempt()
                return
            } catch {
                retry += 1
                guard let wait = delay(beforeRetry: retry, after: error) else {
                    throw error
                }
                try await pause(wait)
                try await permit()
            }
        }
    }
}

/// The wait an HTTP Retry-After header asks for (RFC 9110, section 10.2.3).
enum RetryAfter {
    /// Seconds from `now`: the header's delay-seconds, or the time until its HTTP date, which is 0
    /// for a date already past. Nil when the header is absent or unreadable.
    static func seconds(_ value: String?, now: Date) -> TimeInterval? {
        guard let text = value?.trimmingCharacters(in: .whitespaces), !text.isEmpty else {
            return nil
        }
        if text.utf8.allSatisfy({ (48...57).contains($0) }) {
            // Digits only. A value too large for an integer is a very long wait, never a short one.
            return TimeInterval(text)
        }
        guard let date = httpDate(text) else {
            return nil
        }
        return max(0, date.timeIntervalSince(now))
    }

    /// The preferred IMF-fixdate, then the obsolete RFC 850 and asctime forms recipients must accept.
    private static let dateFormats = [
        "EEE, dd MMM yyyy HH:mm:ss 'GMT'",
        "EEEE, dd-MMM-yy HH:mm:ss 'GMT'",
        "EEE MMM d HH:mm:ss yyyy",
    ]

    private static func httpDate(_ text: String) -> Date? {
        // asctime pads a one-digit day with a space ("Nov  6").
        let words = text.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        for format in dateFormats {
            formatter.dateFormat = format
            if let date = formatter.date(from: words) {
                return date
            }
        }
        return nil
    }
}
