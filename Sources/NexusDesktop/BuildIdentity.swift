// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// The version and build number the About page shows (release criterion 16), read from the app
/// bundle's Info.plist, which `scripts/build-app.sh` copies from packaging/Info.plist. No version
/// number is written in code.
///
/// Only NEXUS AI's own Info.plist is read. Under `swift test` the main bundle is the xctest tool,
/// whose embedded Info.plist carries Xcode's version, and a `swift run` binary has no Info.plist;
/// both show `unknownVersion` rather than another program's number.
struct BuildIdentity: Equatable {
    /// `CFBundleIdentifier` in packaging/Info.plist.
    static let appBundleIdentifier = "dev.vineetbhatt.nexusai"
    /// Shown when the app's own Info.plist gives no version.
    static let unknownVersion = "Unknown (not running from the app bundle)"

    /// This process's main bundle, read once.
    static let current = BuildIdentity(infoDictionary: Bundle.main.infoDictionary)

    /// `CFBundleShortVersionString`, or nil when it is missing or empty.
    let version: String?
    /// `CFBundleVersion`, or nil when it is missing or empty.
    let build: String?

    /// Reads `info` only if it is NEXUS AI's own Info.plist.
    init(infoDictionary info: [String: Any]?) {
        guard let info, info["CFBundleIdentifier"] as? String == Self.appBundleIdentifier else {
            version = nil
            build = nil
            return
        }
        version = Self.text(info["CFBundleShortVersionString"])
        build = Self.text(info["CFBundleVersion"])
    }

    /// "1.0.0 (1)": the version and, in brackets, the build number. The version alone when there
    /// is no build number, and `unknownVersion` when there is no version.
    var versionText: String {
        guard let version else {
            return Self.unknownVersion
        }
        guard let build else {
            return version
        }
        return "\(version) (\(build))"
    }

    private static func text(_ value: Any?) -> String? {
        guard let string = value as? String else {
            return nil
        }
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
