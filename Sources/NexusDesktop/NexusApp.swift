// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

@main
struct NexusApp: App {
    @NSApplicationDelegateAdaptor(AppLifecycle.self) var delegate
    @StateObject var studio = Workspace()

    var body: some Scene {
        Window("NEXUS AI", id: "studio") {
            StudioWindow(answerPanel: delegate.answerPanel)
                .environmentObject(studio)
                .frame(minWidth: 740, minHeight: 560)
                // Quitting asks first when this session has work (DESK-24).
                .onAppear { delegate.studio = studio }
        }
        .defaultSize(width: 1180, height: 790)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandMenu("Session") {
                Button("Open Live Session") { studio.page = .live }
                    .keyboardShortcut("l", modifiers: [.command, .shift])
                Button("End Session…") { studio.requestEnd() }
                    .keyboardShortcut(".", modifiers: [.command, .shift])
                Divider()
                Button("Show Answer Panel") { delegate.answerPanel.show(for: studio) }
                    .keyboardShortcut("p", modifiers: [.command, .option])
            }
        }
        Settings {
            ScrollView {
                SettingsPanel(page: .privacy)
                    .environmentObject(studio)
                    .padding(24)
            }
            .frame(width: 540, height: 420)
        }
    }
}

@MainActor
final class AppLifecycle: NSObject, NSApplicationDelegate {
    /// The studio's session, set when the studio window appears. Until then there can be
    /// no session work, so quitting goes ahead.
    weak var studio: Workspace?
    /// The floating answer panel. Opened only from the Session menu, and closed with the studio.
    let answerPanel = AnswerPanelController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// Every quit reaches here: ⌘Q, the Dock, logout and restart, and closing the last
    /// window. With session work it asks first (DESK-24).
    ///
    /// The answer is immediate, never `.terminateLater`. Never await here, and never call
    /// `NSApp.terminate` from a `Task` or a main-queue block: main-actor work waits while the
    /// question shows. A confirmed quit does not end the session itself; closing the studio
    /// window during termination does (DESK-23).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let studio else {
            return .terminateNow
        }
        return studio.mayEndSession(.quit) ? .terminateNow : .terminateCancel
    }
}

// MARK: - Studio Window

struct StudioWindow: View {
    @EnvironmentObject var studio: Workspace
    /// Closed when the studio closes, so the session ends in one place (DESK-23).
    var answerPanel: AnswerPanelController?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let workspace = studio
        let panel = answerPanel

        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Insignia()
                        .frame(width: 30, height: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("NEXUS AI")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Interview studio")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 12)

                Button {
                    studio.page = .models
                } label: {
                    SidebarStatusBar(studio: studio)
                }
                .buttonStyle(.plain)
                .help("Show the local models")
                .padding(.horizontal, 14)
                .padding(.bottom, 8)

                List(selection: Binding<Page?>(
                    get: { studio.page },
                    set: { if let value = $0 { studio.page = value } }
                )) {
                    Section("Workspace") { sidebarRows([.dashboard, .live, .coding, .mock]) }
                    Section("Library") { sidebarRows([.knowledge, .history, .analytics]) }
                    Section("System") { sidebarRows([.models, .privacy, .api, .performance, .about]) }
                }
                .listStyle(.sidebar)
            }
            .navigationSplitViewColumnWidth(min: 185, ideal: 212, max: 255)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if studio.page != .dashboard {
                        PageHeader(page: studio.page)
                    }

                    switch studio.page {
                    case .dashboard:
                        Dashboard()
                    case .live:
                        LivePanel(capture: studio.capture)
                    case .coding:
                        CodingPanel()
                    case .mock:
                        MockPanel()
                    case .history, .analytics, .performance, .knowledge:
                        LibraryPanel(page: studio.page)
                    case .privacy, .api, .models, .about:
                        SettingsPanel(page: studio.page)
                    }

                    if !studio.message.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "info.circle")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(studio.message)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .wellBackground(cornerRadius: 10)
                    }
                }
                .frame(maxWidth: 1080, alignment: .leading)
                .padding(26)
                .frame(maxWidth: .infinity)
            }
            .background(NexusTheme.canvas)
            .softTopScrollEdge()
            .navigationTitle(studio.page.rawValue)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    if studio.busy {
                        HStack(spacing: 6) {
                            AIThinkingDots()
                            Text("Generating")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(NexusTheme.accent)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .pillBackground(tint: NexusTheme.accent)
                        .transition(.opacity)
                    }
                }
                // A status, not a button: on macOS 26 and later it stays out of the glass background
                // the toolbar shares with "End session".
                if #available(macOS 26.0, *) {
                    ToolbarItem { CaptureIndicator(capture: studio.capture, inToolbar: true) }
                        .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem { CaptureIndicator(capture: studio.capture, inToolbar: true) }
                }
                ToolbarItem {
                    Button("End session", systemImage: "stop.circle") { studio.requestEnd() }
                        .labelStyle(.titleAndIcon)
                        .help("End this session and clear all in-progress work")
                }
            }
            .animation(.easeInOut(duration: 0.2), value: studio.busy)
        }
        .alert("End this session?", isPresented: $studio.confirmingEnd) {
            Button("End session", role: .destructive) { studio.confirmEnd() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Capture stops, and this session's questions and answers, transcript, code and test cases, and "
                 + "practice replies and reviews are cleared. Cloud consent is withdrawn and inference returns to "
                 + "local. Saved history and your profile are kept.")
        }
        .tint(NexusTheme.accent)
        .task { await studio.bootstrap() }
        // The answer panel's buttons bring this window forward. The panel never takes focus,
        // so the app is activated first.
        .onAppear {
            let open = openWindow
            panel?.showStudio = {
                NSApp.activate()
                open(id: "studio")
            }
        }
        // Closing this window ends the session, after asking when it has work (DESK-23,
        // DESK-24), and closes the answer panel. Closing Settings or the panel does neither.
        .background(StudioCloseObserver(onClose: {
            workspace.end()
            panel?.close()
        }, shouldClose: { workspace.mayEndSession(.closeWindow) }))
    }

    @ViewBuilder
    func sidebarRows(_ pages: [Page]) -> some View {
        ForEach(pages) { page in
            Label(page.rawValue, systemImage: page.symbol)
                .tag(page)
                .padding(.vertical, 2)
        }
    }
}

// MARK: - Sidebar status

/// The local model's state at the top of the sidebar. A click opens Models.
struct SidebarStatusBar: View {
    @ObservedObject var studio: Workspace

    var body: some View {
        let model = studio.models.first
        HStack(spacing: 7) {
            Circle()
                .fill(model == nil ? NexusTheme.warning : NexusTheme.accent)
                .frame(width: 6, height: 6)
            Text(model.map { model in
                let short = model.name.components(separatedBy: ":").first ?? model.name
                return short.count > 20 ? String(short.prefix(18)) + "…" : short
            } ?? (studio.modelStatus.isEmpty ? "No model" : studio.modelStatus))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if studio.busy {
                ProgressView()
                    .controlSize(.mini)
                    .help("An answer is being generated")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .wellBackground(cornerRadius: 8)
    }
}

// MARK: - Page header

/// A page's title and a one-line summary of what it is for.
struct PageHeader: View {
    let page: Page

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(page.rawValue)
                .font(.system(size: 26, weight: .bold))
                .tracking(-0.3)
                .accessibilityAddTraits(.isHeader)
            if !page.summary.isEmpty {
                Text(page.summary)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 2)
    }
}

extension Page {
    /// One line under the page title.
    var summary: String {
        switch self {
        case .dashboard:
            return ""
        case .live:
            return "Capture the conversation, review a spoken question, and answer it."
        case .coding:
            return "Generate a solution and run it against test cases in an isolated container."
        case .mock:
            return "Rehearse an answer and get feedback on it."
        case .knowledge:
            return "Resume and project facts, reviewed before they are used."
        case .history:
            return "Answers saved in encrypted history on this Mac."
        case .analytics:
            return "Completed answers by interview mode."
        case .models:
            return "Local models served by Ollama on this Mac."
        case .privacy:
            return "What is kept, for how long, and what may leave this Mac."
        case .api:
            return "An optional cloud provider. Nothing is sent to it without your consent."
        case .performance:
            return "Request counts for this app run, and answer latency for this session."
        case .about:
            return "Version, ownership and licence."
        }
    }
}
