// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

/// The Session menu's commands (DESK-25). Each brings the studio window forward before it acts,
/// so the "End this session?" question, or the Live page, appears where the user can see it,
/// also when the studio is minimised, hidden or on another Space.
@MainActor
struct SessionMenu {
    let studio: Workspace
    /// Brings the studio forward. The app's is `StudioPresenter.present`; tests inject their own.
    let presentStudio: @MainActor () -> Void

    func openLiveSession() {
        presentStudio()
        studio.page = .live
    }

    func endSession() {
        presentStudio()
        studio.requestEnd()
    }
}

/// Brings the studio window forward: shows the app if it is hidden, activates it, restores the
/// window from the Dock if it is minimised, and orders it to the front, which takes the user to
/// its Space. With no studio window on screen or in the Dock, it opens the studio scene.
///
/// The Session menu and the answer panel's buttons use it (DESK-25).
@MainActor
final class StudioPresenter {
    /// The studio's window, set when the studio's content moves into it.
    weak var window: NSWindow?
    /// Opens the studio scene. The studio sets it, because only a SwiftUI view can open a scene.
    var openStudio: (@MainActor () -> Void)?

    func present() {
        if NSApp.isHidden {
            NSApp.unhide(nil)
        }
        NSApp.activate()
        // A closed window can outlive its scene, so only one on screen or in the Dock is reused.
        guard let window, window.isVisible || window.isMiniaturized else {
            openStudio?()
            return
        }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
    }
}

/// Tells `presenter` which window the studio is in. It draws nothing and takes no clicks.
struct StudioWindowReader: NSViewRepresentable {
    let presenter: StudioPresenter

    func makeNSView(context: Context) -> ReaderView {
        ReaderView(presenter: presenter)
    }

    func updateNSView(_ view: ReaderView, context: Context) {}

    final class ReaderView: NSView {
        private let presenter: StudioPresenter

        init(presenter: StudioPresenter) {
            self.presenter = presenter
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) {
            nil
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window {
                presenter.window = window
            }
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }
    }
}
