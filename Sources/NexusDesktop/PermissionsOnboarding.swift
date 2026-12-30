// Copyright (c) 2026 Vineet Bhatt
import SwiftUI

/// Shows the permissions guide once, at the first launch (permissions onboarding). Privacy
/// reopens it at any time (`PermissionsGuideCard`).
///
/// The guide counts as shown once it is presented, so it does not come back at the next launch
/// even when the app quits while it is open. Provisional: whether it should instead return until
/// the user closes it awaits the owner's decision.
@MainActor
final class PermissionsOnboarding: ObservableObject {
    /// The preference that remembers the guide was shown.
    static let shownKey = "permissionsGuideShown"

    @Published var presented = false
    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Whether the guide was ever presented on this Mac.
    var wasShown: Bool {
        defaults.bool(forKey: Self.shownKey)
    }

    /// At launch: present the guide when it was never presented, and remember that it was. Does
    /// nothing after that.
    func presentIfFirstLaunch() {
        guard !wasShown else {
            return
        }
        defaults.set(true, forKey: Self.shownKey)
        presented = true
    }
}

/// Presents the permissions guide as a sheet at the first launch. Only the app's studio window
/// uses it; a test that hosts `StudioWindow` does not, so no test shows the sheet by itself.
struct FirstLaunchPermissionsGuide: ViewModifier {
    @StateObject private var onboarding: PermissionsOnboarding

    init(defaults: UserDefaults = .standard) {
        _onboarding = StateObject(wrappedValue: PermissionsOnboarding(defaults: defaults))
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $onboarding.presented) {
                PermissionsGuideView()
            }
            .onAppear {
                onboarding.presentIfFirstLaunch()
            }
    }
}

extension View {
    /// The first-launch permissions guide (permissions onboarding).
    func permissionsGuideOnFirstLaunch() -> some View {
        modifier(FirstLaunchPermissionsGuide())
    }
}
