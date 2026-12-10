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
    nonisolated static let frameName = "NEXUS AI Answer Panel"

    /// The name this controller keeps the frame under: `frameName` in the app. Tests pass a new
    /// name each time, so a frame saved by an earlier run, or by another panel in the same test
    /// process, cannot affect them. The test runner's defaults are separate from the app's.
    let savedFrameName: String

    init(savedFrameName: String = AnswerPanelController.frameName) {
        self.savedFrameName = savedFrameName
    }

    /// The panel, once built. It is kept after closing and shown again on the next request.
    private(set) var panel: NSPanel?
    /// Brings the studio window to the front. The studio sets it, because only a view in the
    /// studio's scene can open that scene.
    var showStudio: (@MainActor () -> Void)?

    /// Builds the panel for `workspace` the first time, without showing it. The app has one
    /// `Workspace`, so later calls return the same panel.
    @discardableResult
    func prepare(for workspace: Workspace) -> NSPanel {
        if let panel {
            return panel
        }
        let content = AnswerPanelView(capture: workspace.capture,
                                      onReview: { [weak self] in
                                          self?.reviewInStudio(workspace)
                                      },
                                      onOpenStudio: { [weak self] in
                                          self?.showStudio?()
                                      })
            .environmentObject(workspace)
        let panel = Self.makePanel(rootView: content)
        self.panel = panel
        return panel
    }

    /// Shows the panel above other windows, where the user last left it, without taking focus.
    func show(for workspace: Workspace) {
        let panel = prepare(for: workspace)
        if panel.frameAutosaveName.isEmpty {
            if !panel.setFrameUsingName(savedFrameName) {
                panel.center()
            }
            panel.setFrameAutosaveName(savedFrameName)
        }
        panel.orderFront(nil)
    }

    /// Closes the panel. Closing it never asks and never ends the session.
    func close() {
        panel?.close()
    }

    /// Brings the studio forward on its Live page with a review of the spoken question. Nothing
    /// is sent: answering stays a separate step in the studio's review card, where the excerpt
    /// and its warnings are shown (DESK-R1).
    ///
    /// An open review is shown as it is, never replaced, so the user's edits to it are kept.
    /// Freezing newer speech stays in the card, which warns that edits are replaced. Without an
    /// open review it opens one; if that is refused, the studio's message strip says why.
    func reviewInStudio(_ workspace: Workspace) {
        if workspace.spokenReview == nil {
            workspace.reviewSpokenQuestion()
        }
        workspace.page = .live
        showStudio?()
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

/// What the panel shows, worked out from the session. Separate from the view so tests can
/// check it.
struct AnswerPanelState: Equatable {
    /// How many transcript lines the panel shows, newest last.
    static let lineLimit = 4

    /// The newest transcript lines that have text, oldest first.
    var lines: [TranscriptLine]
    /// The Live page's answer, or "" when the latest answer belongs to another page.
    var answer: String
    /// A Live answer is being generated.
    var answering: Bool
    /// The Live answer's route label, shown only while the answer runs or has text, as in the
    /// studio. A run that failed before it chose a model leaves a stale label.
    var route: String
    /// The Live answer stopped before it finished: cancelled, stopped or failed partway. Only a
    /// finished answer is added to the session's turns.
    var unfinished: Bool
    /// A spoken-question review is open in the studio. The panel's button then shows it.
    var reviewing: Bool
    /// The review button can act: consent is given and something was heard. An open review
    /// implies both, because withdrawing consent discards it and only ending the session clears
    /// the transcript.
    var canReview: Bool

    @MainActor
    init(studio: Workspace, capture: CaptureController) {
        lines = Array(capture.lines.filter { SessionWork.hasText($0.text) }.suffix(Self.lineLimit))
        let live = studio.runKind == .live
        answer = live ? studio.answer : ""
        answering = live && studio.busy
        route = live && (studio.busy || !studio.answer.isEmpty) ? studio.route : ""
        unfinished = live && !studio.busy && !studio.answer.isEmpty && studio.current.last?.answer != studio.answer
        reviewing = studio.spokenReview != nil
        canReview = studio.authorized && !lines.isEmpty
    }
}

/// The panel's content. It observes the capture controller directly, because `Workspace` does
/// not relay capture changes. Speech and model output are untrusted, so they are shown verbatim.
/// It binds no keyboard shortcut: ⌘↩ belongs to the studio (DESK-R1).
struct AnswerPanelView: View {
    @EnvironmentObject var studio: Workspace
    @ObservedObject var capture: CaptureController
    let onReview: @MainActor () -> Void
    let onOpenStudio: @MainActor () -> Void
    @State private var copied = false

    var body: some View {
        let state = AnswerPanelState(studio: studio, capture: capture)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                CaptureIndicator(capture: capture)
                Spacer(minLength: 0)
                if state.answering {
                    AIThinkingDots()
                    Text("Generating")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(NexusTheme.accent)
                }
            }

            heading("Transcript")
            if state.lines.isEmpty {
                Text("Nothing heard yet.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(state.lines) { line in
                        Text(verbatim: line.rendered)
                            .font(.system(size: 13))
                            .foregroundStyle(line.isFinal ? .primary : .secondary)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                            // Selectable text drops an accessibility label, so assistive apps get
                            // this plain text instead, which says whether the line is finished.
                            // They lose the selectable view's text features, such as selecting
                            // within the line. The line keeps that view, so selecting with the
                            // mouse should still work; not yet checked on screen.
                            .accessibilityRepresentation {
                                Text(verbatim: line.isFinal ? line.rendered : line.rendered + ", still being heard")
                            }
                    }
                }
            }

            HairlineDivider()

            HStack(spacing: 8) {
                heading("Answer")
                if !state.route.isEmpty {
                    Text(verbatim: state.route)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if !state.answer.isEmpty && !state.answering {
                    Button(copied ? "Copied" : (state.unfinished ? "Copy partial answer" : "Copy answer")) {
                        copy(state.answer)
                    }
                    .secondaryActionButton()
                    .controlSize(.small)
                }
            }
            if state.answer.isEmpty && !state.answering {
                Text("Live answers appear here. Review a spoken question in the studio to get one.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    Text(verbatim: state.answer.isEmpty ? "Thinking…" : state.answer)
                        .font(.system(size: 14))
                        .lineSpacing(2)
                        .foregroundStyle(state.answer.isEmpty ? .secondary : .primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if state.unfinished {
                    Text("This answer stopped before it finished. The studio says why.")
                        .font(.caption)
                        .foregroundStyle(NexusTheme.warning)
                }
            }

            HStack(spacing: 8) {
                Button(state.reviewing ? "Show review" : "Review spoken question…", action: onReview)
                    .primaryActionButton()
                    .disabled(!state.canReview)
                    .help(state.reviewing
                          ? "Show the open review in the studio. Nothing is sent."
                          : "Open a review of the newest spoken question in the studio. Nothing is sent.")
                Button("Open studio", action: onOpenStudio)
                    .secondaryActionButton()
                Spacer(minLength: 0)
            }
            .controlSize(.small)
        }
        .padding(16)
        .frame(minWidth: 300, minHeight: 220, alignment: .topLeading)
    }

    /// A section label, shown in capitals and read by assistive apps as written.
    private func heading(_ title: String) -> some View {
        SectionLabel(title)
            .accessibilityAddTraits(.isHeader)
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            copied = false
        }
    }
}
