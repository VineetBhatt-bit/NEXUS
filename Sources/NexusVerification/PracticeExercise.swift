// Copyright (c) 2026 Vineet Bhatt
import Foundation

public enum PracticeExercise: String, CaseIterable, Identifiable, Sendable {
    case greatestCommonDivisor = "Greatest common divisor"
    case maximumSubarray = "Maximum subarray"
    public var id: Self { self }
    public var problem: String {
        switch self {
        case .greatestCommonDivisor:
            return "Read two space-separated integers in [0, 100]. Print their greatest common divisor. Define gcd(0, 0) as 0."
        case .maximumSubarray:
            return "Read a nonempty line of space-separated integers. Print the largest sum of a nonempty contiguous subarray."
        }
    }

    /// Fixed edge cases plus deterministic generated inputs, checked by small exhaustive oracles.
    public func cases(seed: UInt64 = 1) -> [VerificationCase] {
        var state = seed
        func next(_ upperBound: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 32) % UInt64(upperBound))
        }
        switch self {
        case .greatestCommonDivisor:
            let a = next(10) + 1, b = next(10) + 1, k = next(6) + 1
            let pairs = [(0, 0), (0, 17), (21, 21), (17, 19), (a, b), (b, a), (a * k, b * k), (next(100), next(100))]
            return pairs.map { left, right in
                let largest = (1...max(1, max(left, right))).last { left % $0 == 0 && right % $0 == 0 } ?? 1
                return .init(input: "\(left) \(right)\n", expectedOutput: String(left == 0 && right == 0 ? 0 : largest))
            }
        case .maximumSubarray:
            var arrays = [[-4], [0], [-5, -2, -9], [3, -4, 5, -1, 2], [2, 3]]
            for _ in 0..<3 {
                let length = next(7) + 1
                arrays.append((0..<length).map { _ in next(21) - 10 })
            }
            return arrays.map { values in
                var best = Int.min
                for start in values.indices {
                    var sum = 0
                    for value in values[start...] {
                        sum += value
                        best = max(best, sum)
                    }
                }
                return .init(input: values.map(String.init).joined(separator: " ") + "\n", expectedOutput: String(best))
            }
        }
    }
}
