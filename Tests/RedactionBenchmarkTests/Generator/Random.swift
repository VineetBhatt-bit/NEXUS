// Copyright (c) 2026 Vineet Bhatt
// The corpus generator's own random draws (TEMPLATE_FORMAT.md, "Generation"; PROTOCOL.md, "The corpus").
// The standard library's random APIs may change between Swift releases, so the corpus never uses them.

import CryptoKit
import Foundation

/// SplitMix64 (Steele, Lea and Flood, 2014), as in Vigna's public-domain reference `splitmix64.c`.
struct SplitMix64: Equatable {
    private(set) var state: UInt64

    init(state: UInt64) {
        self.state = state
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// The draws for one item: its own SplitMix64 stream, seeded from the split, seed, template ID and item number,
/// so that one template's items never depend on another template's.
struct DrawStream {
    private var generator: SplitMix64
    /// The item's number k. The stream carries it, so a class that depends on k (North American phone numbers
    /// alternate between fictional and generated) always sees the k the stream was seeded with.
    let itemNumber: Int

    init(state: UInt64, itemNumber: Int = 1) {
        generator = SplitMix64(state: state)
        self.itemNumber = itemNumber
    }

    /// The stream for the item `<id>#<itemNumber>` of a split (TEMPLATE_FORMAT.md, "Generation", Streams).
    init(split: TemplateSplit, seed: UInt64, templateID: String, itemNumber: Int) {
        let state = Self.initialState(split: split, seed: seed, templateID: templateID, itemNumber: itemNumber)
        self.init(state: state, itemNumber: itemNumber)
    }

    /// The first 8 bytes, big-endian, of the SHA-256 of `nexus-redaction-v1|<split>|<seed>|<id>|<k>`.
    static func initialState(split: TemplateSplit, seed: UInt64, templateID: String, itemNumber: Int) -> UInt64 {
        let splitName = split == .development ? "development" : "held-out"
        let text = "nexus-redaction-v1|\(splitName)|\(seed)|\(templateID)|\(itemNumber)"
        let digest = SHA256.hash(data: Data(text.utf8))
        return digest.prefix(8).reduce(0) { ($0 << 8) | UInt64($1) }
    }

    mutating func next() -> UInt64 {
        generator.next()
    }

    /// A uniform draw from `0..<bound`, by rejection, so there is no modulo bias.
    mutating func below(_ bound: UInt64) -> UInt64 {
        var source = generator
        let value = Self.uniform(below: bound) { source.next() }
        generator = source
        return value
    }

    /// Rejection sampling: values under 2^64 mod `bound` are drawn again, so every result is equally likely.
    static func uniform(below bound: UInt64, next: () -> UInt64) -> UInt64 {
        precondition(bound > 0, "below(0) has no values")
        let threshold = (0 &- bound) % bound
        while true {
            let value = next()
            if value >= threshold {
                return value % bound
            }
        }
    }

    /// A uniform draw from a closed range of unsigned integers, the full range included.
    mutating func value(in range: ClosedRange<UInt64>) -> UInt64 {
        let width = range.upperBound &- range.lowerBound
        if width == UInt64.max {
            return next()
        }
        return range.lowerBound + below(width + 1)
    }

    /// A uniform draw from a closed range of integers.
    mutating func int(in range: ClosedRange<Int>) -> Int {
        precondition(range.lowerBound >= 0, "only non-negative ranges are drawn")
        let low = UInt64(range.lowerBound)
        let high = UInt64(range.upperBound)
        return Int(value(in: low...high))
    }

    /// One element, drawn uniformly.
    mutating func pick<Element>(_ elements: [Element]) -> Element {
        precondition(!elements.isEmpty, "pick from an empty list")
        return elements[Int(below(UInt64(elements.count)))]
    }

    /// One scalar of an alphabet, drawn uniformly.
    mutating func scalar(from alphabet: [Unicode.Scalar]) -> Unicode.Scalar {
        pick(alphabet)
    }

    /// `count` distinct indices from `0..<size`, in the order drawn (a partial Fisher-Yates shuffle).
    mutating func distinctIndices(_ count: Int, below size: Int) -> [Int] {
        precondition(count <= size, "more indices than places")
        var pool = Array(0..<size)
        var chosen: [Int] = []
        for position in 0..<count {
            let swapWith = position + Int(below(UInt64(size - position)))
            pool.swapAt(position, swapWith)
            chosen.append(pool[position])
        }
        return chosen
    }
}
