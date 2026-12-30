// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// How much of this Mac's memory a local model may take (memory-aware selection).
///
/// A model fits when its size, as Ollama lists it, is at most the physical memory less a share
/// kept free for macOS, other apps, this app and Ollama's context cache. The size Ollama lists is
/// that of the quantised weights, so a more strongly quantised build of a model fits sooner.
///
/// The 25 % share is provisional: the owner has not chosen one. It is a rule of thumb, not a
/// measurement. Ollama also needs room for the context window (816 MiB for a 16,384-token window
/// of `qwen3-coder:30b`, docs/INFERENCE.md), so a model just inside the limit can still swap.
public struct MemoryBudget: Sendable, Equatable {
    /// The share of physical memory kept free, in percent. Provisional.
    public static let provisionalReservePercent = 25

    /// The Mac's memory in bytes.
    public let physicalMemory: UInt64
    /// The share kept free, in percent, from 0 to 99.
    public let reservePercent: Int

    /// A budget for `physicalMemory` bytes. A reserve outside 0–99 % is clamped to that range.
    public init(physicalMemory: UInt64, reservePercent: Int = MemoryBudget.provisionalReservePercent) {
        self.physicalMemory = physicalMemory
        self.reservePercent = min(max(reservePercent, 0), 99)
    }

    /// This Mac's physical memory, from `ProcessInfo.physicalMemory`, with the provisional reserve.
    public static var thisMac: MemoryBudget {
        MemoryBudget(physicalMemory: ProcessInfo.processInfo.physicalMemory)
    }

    /// The largest model, in bytes, that fits.
    public var modelLimit: Int64 {
        let kept = UInt64(100 - reservePercent)
        // Divided first so that the product cannot overflow; the remainder keeps it exact.
        let bytes = physicalMemory / 100 * kept + physicalMemory % 100 * kept / 100
        return Int64(clamping: bytes)
    }

    /// Whether `model` fits.
    public func fits(_ model: LocalModel) -> Bool {
        model.size <= modelLimit
    }
}
