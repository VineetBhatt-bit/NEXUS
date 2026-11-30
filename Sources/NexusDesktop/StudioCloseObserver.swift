// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

enum AnalysisRegion: String, CaseIterable {
    case full = "Full", left = "Left half", right = "Right half", center = "Center"
    var rect: CGRect {
        switch self {
        case .full: return CGRect(x: 0, y: 0, width: 1, height: 1)
        case .left: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .right: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .center: return CGRect(x: 0.15, y: 0.15, width: 0.7, height: 0.7)
        }
    }
}

/// SwiftUI can keep a scene's views in memory after a window closes. Register for the
/// enclosing studio window's close notification without replacing SwiftUI's window delegate.
struct StudioCloseObserver: NSViewRepresentable {
    let onClose: @MainActor () -> Void

    func makeNSView(context: Context) -> StudioCloseView { StudioCloseView(onClose: onClose) }
    func updateNSView(_ view: StudioCloseView, context: Context) { view.onClose = onClose }
}

final class StudioCloseView: NSView {
    var onClose: @MainActor () -> Void
    init(onClose: @escaping @MainActor () -> Void) {
        self.onClose = onClose
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSWindow.willCloseNotification, object: nil)
        if let window {
            center.addObserver(self, selector: #selector(windowClosed), name: NSWindow.willCloseNotification, object: window)
        }
    }

    @objc private func windowClosed() { onClose() }
}
