// Copyright (c) 2026 Vineet Bhatt
import Foundation
import ScreenCaptureKit

/// The capture status line's words for a screen capture error (CAP-13).
///
/// ScreenCaptureKit's refusal of screen recording gets a plain message that names the problem and
/// says where to allow it: the permissions guide, which the app's Privacy page reopens with its
/// "Show permissions guide" button, and that guide's "Open System Settings" link in the "Screen
/// recording" row. The desktop tests check those names against the app's own. Every other error
/// keeps its own description, unchanged, so no error is hidden.
///
/// Which error macOS gives when screen recording is refused has not been seen on screen: the
/// mapping follows the SDK's `SCStreamErrorUserDeclined` (-3801), "The user chose not to authorize
/// capture".
public enum ScreenCaptureErrorText {
    /// Shown when macOS refuses screen recording. Provisional: awaits the owner's approval.
    public static let permissionDenied = "Screen recording is not allowed for NEXUS AI. To allow it, choose "
        + "Show permissions guide in Privacy, then Open System Settings in its Screen recording row."

    /// Shown when a running screen stream stops because macOS refused screen recording.
    /// Provisional: awaits the owner's approval.
    public static let endedByPermission = "Screen capture ended. " + permissionDenied

    /// The words that began the status line for a stream that stopped with an error, before CAP-13,
    /// and still do for every error but a refused permission.
    static let endedPrefix = "Screen capture ended: "

    /// Whether `error` is ScreenCaptureKit's refusal of screen recording (`SCStreamError.userDeclined`).
    public static func isPermissionDenial(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == SCStreamErrorDomain && error.code == SCStreamError.Code.userDeclined.rawValue
    }

    /// The status line for `error`: a screen start that failed, or, when `ended` is true, a running
    /// stream that stopped. A refused permission gets the plain message; any other error its own
    /// description, after "Screen capture ended: " when `ended` is true, as before.
    public static func status(for error: Error, ended: Bool = false) -> String {
        if isPermissionDenial(error) {
            return ended ? endedByPermission : permissionDenied
        }
        return ended ? endedPrefix + error.localizedDescription : error.localizedDescription
    }
}
