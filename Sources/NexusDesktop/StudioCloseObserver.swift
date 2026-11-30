// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

/// Calls `onClose` when the window showing this view closes (DESK-23), and asks
/// `shouldClose` first when the user tries to close it (DESK-24).
///
/// SwiftUI can keep a scene's views in memory after its window closes, so `onDisappear`
/// does not reliably run. This observes the enclosing window's `willCloseNotification`
/// instead. Closing any other window, such as Settings, neither asks nor ends the session.
///
/// The close button and `performClose(_:)` ask `shouldClose`. `NSWindow.close()` and the
/// window closes during termination do not; they still call `onClose`.
struct StudioCloseObserver: NSViewRepresentable {
    let onClose: @MainActor () -> Void
    var shouldClose: @MainActor () -> Bool = { true }

    func makeNSView(context: Context) -> StudioCloseView {
        StudioCloseView(onClose: onClose, shouldClose: shouldClose)
    }

    func updateNSView(_ view: StudioCloseView, context: Context) {
        view.onClose = onClose
        view.shouldClose = shouldClose
        view.installGuard()
    }
}

/// The AppKit view behind `StudioCloseObserver`. It watches only the window it is in, and
/// follows itself to a new window. It never takes mouse events.
final class StudioCloseView: NSView {
    var onClose: @MainActor () -> Void
    var shouldClose: @MainActor () -> Bool {
        get { closeGuard.shouldClose }
        set { closeGuard.shouldClose = newValue }
    }

    private let closeGuard: StudioCloseGuard
    /// The window whose delegate the guard stands in front of.
    private weak var guardedWindow: NSWindow?

    init(onClose: @escaping @MainActor () -> Void, shouldClose: @escaping @MainActor () -> Bool = { true }) {
        self.onClose = onClose
        self.closeGuard = StudioCloseGuard(shouldClose: shouldClose)
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if guardedWindow !== newWindow {
            removeGuard()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        // Stop watching the previous window before watching the new one.
        center.removeObserver(self, name: NSWindow.willCloseNotification, object: nil)
        center.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: nil)
        guard let window else {
            return
        }
        center.addObserver(self, selector: #selector(windowWillClose(_:)),
                           name: NSWindow.willCloseNotification, object: window)
        center.addObserver(self, selector: #selector(windowBecameKey(_:)),
                           name: NSWindow.didBecomeKeyNotification, object: window)
        installGuard()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    /// Put the guard in front of the window's delegate, unless it is there already. Another
    /// view's guard is replaced, not wrapped, so the user is never asked twice.
    func installGuard() {
        guard let window, window.delegate !== closeGuard else {
            return
        }
        var original = window.delegate
        if let other = original as? StudioCloseGuard {
            original = other.original
        }
        closeGuard.original = original
        window.delegate = closeGuard
        guardedWindow = window
    }

    /// Give the window its own delegate back, and let go of it.
    private func removeGuard() {
        if let window = guardedWindow, window.delegate === closeGuard {
            window.delegate = closeGuard.original
        }
        closeGuard.original = nil
        guardedWindow = nil
    }

    @objc private func windowWillClose(_ notification: Notification) {
        onClose()
    }

    /// Restores the guard if something replaced the window's delegate since.
    @objc private func windowBecameKey(_ notification: Notification) {
        guard window?.delegate != nil else {
            return
        }
        installGuard()
    }
}

/// Stands in front of a window's own delegate (SwiftUI's, for the studio) so that closing
/// can ask first (DESK-24). It answers `windowShouldClose(_:)` itself, then lets the
/// original delegate keep its say, and forwards every other delegate message to it.
///
/// AppKit calls window delegates on the main thread. `responds(to:)` and
/// `forwardingTarget(for:)` only read `original`.
final class StudioCloseGuard: NSObject, NSWindowDelegate {
    /// Held strongly while the guard is installed. The window keeps sending the original's
    /// delegate messages to the guard, and a freed original would make those crash.
    /// `StudioCloseView` lets go of it when it gives the window its delegate back.
    var original: NSWindowDelegate?
    var shouldClose: @MainActor () -> Bool

    init(shouldClose: @escaping @MainActor () -> Bool) {
        self.shouldClose = shouldClose
        super.init()
    }

    override func responds(to selector: Selector!) -> Bool {
        if super.responds(to: selector) {
            return true
        }
        return original?.responds(to: selector) ?? false
    }

    override func forwardingTarget(for selector: Selector!) -> Any? {
        if let original, original.responds(to: selector) {
            return original
        }
        return super.forwardingTarget(for: selector)
    }

    @MainActor
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard shouldClose() else {
            return false
        }
        return original?.windowShouldClose?(sender) ?? true
    }
}
