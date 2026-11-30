// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

/// Calls `onClose` when the window showing this view closes (DESK-23).
///
/// SwiftUI can keep a scene's views in memory after its window closes, so `onDisappear`
/// does not reliably run. This observes the enclosing window's `willCloseNotification`
/// instead, without replacing the window delegate that SwiftUI installs. Closing any other
/// window, such as Settings, does not call it.
struct StudioCloseObserver: NSViewRepresentable {
    let onClose: @MainActor () -> Void

    func makeNSView(context: Context) -> StudioCloseView {
        StudioCloseView(onClose: onClose)
    }

    func updateNSView(_ view: StudioCloseView, context: Context) {
        view.onClose = onClose
    }
}

/// The AppKit view behind `StudioCloseObserver`. It observes only the window it is in,
/// and follows itself to a new window. It never takes mouse events.
final class StudioCloseView: NSView {
    var onClose: @MainActor () -> Void

    init(onClose: @escaping @MainActor () -> Void) {
        self.onClose = onClose
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        // Stop observing the previous window before observing the new one.
        center.removeObserver(self, name: NSWindow.willCloseNotification, object: nil)
        if let window {
            center.addObserver(self, selector: #selector(windowWillClose(_:)),
                               name: NSWindow.willCloseNotification, object: window)
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    @objc private func windowWillClose(_ notification: Notification) {
        onClose()
    }
}
