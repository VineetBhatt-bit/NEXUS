// Copyright (c) 2026 Vineet Bhatt
import AppKit
import NexusCapture
import SwiftUI

/// The floating answer panel: a small window that stays above other apps and on every Space,
/// so the Live session can be followed while the user works elsewhere. It is meant to show
/// over full-screen apps too; that has not been checked on screen yet.
///
/// It does not take focus: clicking it leaves the other app active, and it becomes the key
/// window only for a control that needs typing.
///
/// It is never hidden from screen sharing or recording (no concealment, CLAUDE.md). It keeps
/// AppKit's default capture setting, so it appears in any share or recording that includes it,
/// like any other window. `ConcealmentPolicyTests` and `AnswerPanelTests` check this.
///
/// Opening it: only from the studio's Session menu. macOS never reopens it at launch, so the
/// panel cannot exist before the studio has connected the quit question (DESK-24).
/// Closing it: neither asks nor ends the session. Closing the studio ends the session and
/// closes the panel too (DESK-23), so the session still ends in one place.
@MainActor
final class AnswerPanelController {
    static let title = "NEXUS AI · Answer panel"
    /// The name under which AppKit keeps the panel's position and size between launches.
    /// It stores only the frame; it never reopens the panel.
    static let frameName = "NEXUS AI Answer Panel"

    /// The panel, once built. It is kept after closing and shown again on the next request.
    private(set) var panel: NSPanel?

    /// Builds the panel for `workspace` the first time, without showing it. The app has one
    /// `Workspace`, so later calls return the same panel.
    @discardableResult
    func prepare(for workspace: Workspace) -> NSPanel {
        if let panel {
            return panel
        }
        let content = AnswerPanelView(capture: workspace.capture)
            .environmentObject(workspace)
        let panel = Self.makePanel(rootView: content)
        self.panel = panel
        return panel
    }

    /// Shows the panel above other windows, where the user last left it, without taking focus.
    func show(for workspace: Workspace) {
        let panel = prepare(for: workspace)
        if panel.frameAutosaveName.isEmpty {
            if !panel.setFrameUsingName(Self.frameName) {
                panel.center()
            }
            panel.setFrameAutosaveName(Self.frameName)
        }
        panel.orderFront(nil)
    }

    /// Closes the panel. Closing it never asks and never ends the session.
    func close() {
        panel?.close()
    }

    /// The panel's window, with no content of its own. Separate so tests can check its
    /// settings without a workspace.
    static func makePanel<Content: View>(rootView: Content) -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 440),
                            // Non-activating from the start: AppKit does not apply it reliably
                            // when added later. A regular app's activating window is not drawn
                            // over another app's full-screen Space.
                            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel],
                            backing: .buffered,
                            defer: true)
        panel.title = title
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = .floating
        // On every Space, and allowed beside full-screen apps.
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // A panel hides when its app is inactive unless told otherwise, which is exactly when
        // the user is in another app.
        panel.hidesOnDeactivate = false
        // Never reopened by macOS at launch, before the studio exists (DESK-24).
        panel.isRestorable = false
        panel.isReleasedWhenClosed = false
        panel.contentMinSize = NSSize(width: 300, height: 220)
        panel.contentView = NSHostingView(rootView: rootView)
        return panel
    }
}

/// What the panel shows. It observes the capture controller directly, because `Workspace`
/// does not relay capture changes.
struct AnswerPanelView: View {
    @EnvironmentObject var studio: Workspace
    @ObservedObject var capture: CaptureController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CaptureIndicator(capture: capture)
                Spacer(minLength: 0)
            }
            Text("Live answers appear here. Review a spoken question in the studio to get one.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(minWidth: 300, minHeight: 220, alignment: .topLeading)
    }
}
