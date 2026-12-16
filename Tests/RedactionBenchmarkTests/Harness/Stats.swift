// Copyright (c) 2026 Vineet Bhatt
// The redaction benchmark's statistics (PROTOCOL.md, "Statistics"; owner decisions 5 and 6 of 2026-12-16): Wilson
// score intervals, the Bonferroni z, medians and nearest-rank percentiles.

import Foundation

enum Stats {
    /// The Wilson score interval for `successes` of `trials`, clamped to [0, 1]; nil when there are no trials.
    static func wilson(successes: Int, trials: Int, z: Double = 1.96) -> (low: Double, high: Double)? {
        guard trials > 0 else {
            return nil
        }
        precondition(successes >= 0 && successes <= trials, "successes outside 0...trials")
        let n = Double(trials)
        let p = Double(successes) / n
        let zSquared = z * z
        let denominator = 1 + zSquared / n
        let centre = (p + zSquared / (2 * n)) / denominator
        let half = z * (p * (1 - p) / n + zSquared / (4 * n * n)).squareRoot() / denominator
        return (max(0, centre - half), min(1, centre + half))
    }

    /// The two-sided normal quantile for confidence 1 - 0.05/k: the inverse standard normal CDF at 1 - 0.05/(2k).
    /// It is computed from the upper tail 0.05/(2k) directly, which is the same value without the rounding that
    /// forming 1 - 0.05/(2k) first would add.
    static func bonferroniZ(intervals k: Int) -> Double {
        precondition(k >= 1, "a statement makes at least one interval")
        return upperNormalQuantile(0.05 / (2 * Double(k)))
    }

    /// The z for which a standard normal variable exceeds z with probability `tail`, that is the inverse CDF at
    /// 1 - tail. Found by bisection on the upper tail 0.5 * erfc(z / sqrt 2), which falls as z rises, until the
    /// interval cannot be split further, so its accuracy is that of `erfc` (far better than 1e-6).
    static func upperNormalQuantile(_ tail: Double) -> Double {
        precondition(tail > 0 && tail < 1, "tail outside (0, 1)")
        var low = -40.0
        var high = 40.0
        for _ in 0..<2_000 {
            let middle = (low + high) / 2
            if middle == low || middle == high {
                break
            }
            if 0.5 * erfc(middle / 2.0.squareRoot()) > tail {
                low = middle
            } else {
                high = middle
            }
        }
        return (low + high) / 2
    }

    /// The middle value, or the mean of the two middle values when the count is even; nil for none.
    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else {
            return nil
        }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        if sorted.count % 2 == 1 {
            return sorted[middle]
        }
        return (sorted[middle - 1] + sorted[middle]) / 2
    }

    /// The nearest-rank percentile: the value at 1-based rank ceil(percent / 100 * n) of the values sorted
    /// ascending, the rank at least 1; nil for none. The product percent * n is formed before the division, so an
    /// integral percent gives the exact rank (dividing first makes ceil(7 / 100 * 100) 8, not 7).
    static func nearestRankPercentile(_ values: [Double], _ percent: Double) -> Double? {
        guard !values.isEmpty else {
            return nil
        }
        precondition(percent >= 0 && percent <= 100, "percent outside 0...100")
        let sorted = values.sorted()
        let rank = Int((percent * Double(sorted.count) / 100).rounded(.up))
        return sorted[min(sorted.count, max(1, rank)) - 1]
    }
}
