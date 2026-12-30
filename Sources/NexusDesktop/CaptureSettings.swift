// Copyright (c) 2026 Vineet Bhatt
import Foundation
import NexusCapture

/// Capture settings remembered in the injected `UserDefaults`: how often screen analysis reads the
/// chosen source. Each change is stored at once and handed to `apply`, which gives it to the
/// capture service, also while a source is read.
///
/// Not reset by ending the session, and not by "Delete everything", whose question names what it
/// resets. Provisional: whether "Delete everything" should reset it awaits the owner's decision.
@MainActor
final class CaptureSettings: ObservableObject {
    enum Keys {
        static let screenAnalysisRate = "screenAnalysisRate"
    }

    @Published var screenAnalysisRate: ScreenAnalysisRate {
        didSet {
            defaults.set(screenAnalysisRate.rawValue, forKey: Keys.screenAnalysisRate)
            apply(screenAnalysisRate)
        }
    }

    private let defaults: UserDefaults
    private let apply: @MainActor (ScreenAnalysisRate) -> Void

    /// Reads the stored rate and hands it to `apply` at once, so capture starts with it.
    init(defaults: UserDefaults, apply: @escaping @MainActor (ScreenAnalysisRate) -> Void) {
        self.defaults = defaults
        self.apply = apply
        let stored = Self.rate(stored: defaults.object(forKey: Keys.screenAnalysisRate))
        // Set the stored value directly, so `didSet` does not write it back.
        _screenAnalysisRate = Published(initialValue: stored)
        apply(stored)
    }

    /// The rate a stored value means: a number is clamped to the nearest offered rate; nothing, a
    /// switch value or anything else gives the standard rate.
    static func rate(stored value: Any?) -> ScreenAnalysisRate {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
            return .standard
        }
        return ScreenAnalysisRate(clamping: number.doubleValue)
    }
}

extension ScreenAnalysisRate {
    /// The rate's name in Settings.
    var settingsLabel: String {
        switch self {
        case .onePerTwoSeconds:
            return "Every 2 seconds"
        case .onePerSecond:
            return "Every second"
        case .twoPerSecond:
            return "Twice a second (default)"
        }
    }
}
