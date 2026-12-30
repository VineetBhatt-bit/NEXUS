// Copyright (c) 2026 Vineet Bhatt
import CoreGraphics
import CoreMedia
import CoreVideo
import ScreenCaptureKit

/// How often screen analysis reads the shared window, application or display, in frames per
/// second. ScreenCaptureKit delivers at most this many frames, and each frame is read on device.
/// A slower rate uses less energy; a change on screen takes longer to reach the screen text.
public enum ScreenAnalysisRate: Double, CaseIterable, Sendable, Identifiable {
    case onePerTwoSeconds = 0.5
    case onePerSecond = 1
    case twoPerSecond = 2

    /// The rate used until the user chooses another: two frames per second, as before the rate
    /// could be chosen.
    public static let standard = ScreenAnalysisRate.twoPerSecond

    public var id: Self { self }

    public var framesPerSecond: Double { rawValue }

    /// The offered rate nearest to `framesPerSecond`, after clamping it to the slowest and the
    /// fastest offered rate. A tie goes to the slower rate, which reads the screen less often.
    /// A value that is not a number gives the standard rate.
    public init(clamping framesPerSecond: Double) {
        guard !framesPerSecond.isNaN else {
            self = .standard
            return
        }
        let rates = Self.allCases
        let slowest = rates.map(\.rawValue).min() ?? Self.standard.rawValue
        let fastest = rates.map(\.rawValue).max() ?? Self.standard.rawValue
        let clamped = min(max(framesPerSecond, slowest), fastest)
        var nearest = Self.standard
        var distance = Double.infinity
        // `allCases` runs from the slowest rate, so on a tie the slower one is kept.
        for rate in rates where abs(rate.rawValue - clamped) < distance {
            nearest = rate
            distance = abs(rate.rawValue - clamped)
        }
        self = nearest
    }

    /// The shortest time between two frames, as ScreenCaptureKit's `minimumFrameInterval` takes it.
    public var minimumFrameInterval: CMTime {
        switch self {
        case .onePerTwoSeconds:
            return CMTime(value: 2, timescale: 1)
        case .onePerSecond:
            return CMTime(value: 1, timescale: 1)
        case .twoPerSecond:
            return CMTime(value: 1, timescale: 2)
        }
    }
}

/// What a screen-analysis stream asks ScreenCaptureKit for. Pure: it builds a configuration and
/// starts nothing, so tests can check it without a screen source or a permission.
enum ScreenStreamSettings {
    /// The longest side of a captured frame, in pixels.
    static let longestSide: CGFloat = 2560

    /// Frames at the source's pixel scale but at most `longestSide` pixels on the longer side, with
    /// even sides, at `rate`; system audio at 16 kHz mono only when `capturesAudio`. Nil when the
    /// source has no visible area.
    static func configuration(
        contentSize size: CGSize,
        pointPixelScale: CGFloat,
        rate: ScreenAnalysisRate,
        capturesAudio: Bool
    ) -> SCStreamConfiguration? {
        guard size.width > 0, size.height > 0 else {
            return nil
        }
        let configuration = SCStreamConfiguration()
        let scale = min(pointPixelScale, longestSide / max(size.width, size.height))
        configuration.width = max(2, Int(size.width * scale) / 2 * 2)
        configuration.height = max(2, Int(size.height * scale) / 2 * 2)
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.minimumFrameInterval = rate.minimumFrameInterval
        configuration.queueDepth = 3
        configuration.showsCursor = false
        configuration.capturesAudio = capturesAudio
        configuration.excludesCurrentProcessAudio = true
        configuration.sampleRate = 16_000
        configuration.channelCount = 1
        return configuration
    }
}
