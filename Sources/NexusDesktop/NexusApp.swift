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
        let capturing = studio.capture.isMicrophoneActive
            || studio.capture.isScreenActive
            || studio.capture.isSystemAudioActive
        let workspace = studio
        let panel = answerPanel

        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 11) {
                    Insignia()
                        .frame(width: 38, height: 38)
                        .shadow(color: NexusTheme.mint.opacity(0.25), radius: 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("NEXUS AI")
                            .font(.system(size: 16, weight: .bold))
                            .tracking(1.1)
                        Text("Interview studio")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 20)
                .padding(.bottom, 12)

                Button {
                    studio.page = .models
                } label: {
                    SidebarStatusBar(studio: studio)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 14)
                .padding(.bottom, 10)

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
            ZStack {
                AmbientGlow(active: studio.busy, capturing: capturing)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if studio.page != .dashboard {
                            Text(studio.page.rawValue)
                                .font(.system(size: 32, weight: .semibold))
                                .accessibilityAddTraits(.isHeader)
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
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(studio.message)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(.white.opacity(0.10), lineWidth: 0.75)
                            )
                        }
                    }
                    .frame(maxWidth: 1120, alignment: .leading)
                    .padding(26)
                    .frame(maxWidth: .infinity)
                }
                .softTopScrollEdge()
            }
            .navigationTitle(studio.page.rawValue)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    if studio.busy {
                        HStack(spacing: 6) {
                            AIThinkingDots()
                            Text("Generating")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(NexusTheme.adaptiveMint)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule(tint: NexusTheme.mint)
                        .transition(.opacity)
                    }
                }
                ToolbarItem { CaptureIndicator(capture: studio.capture) }
                ToolbarItem {
                    Button("End session", systemImage: "stop.circle") { studio.requestEnd() }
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
        .tint(Color(red: 0.24, green: 0.46, blue: 0.40))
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

// MARK: - Sidebar Status Bar

struct SidebarStatusBar: View {
    @ObservedObject var studio: Workspace

    var body: some View {
        HStack(spacing: 0) {
            let hasModel = studio.models.first != nil
            Circle()
                .fill(hasModel ? Color.green : Color.orange)
                .frame(width: 6, height: 6)
                .shadow(color: hasModel ? .green.opacity(0.6) : .orange.opacity(0.5), radius: 3)

            Text(studio.models.first.map { model in
                let short = model.name.components(separatedBy: ":").first ?? model.name
                return short.count > 18 ? String(short.prefix(16)) + "…" : short
            } ?? (studio.modelStatus.isEmpty ? "No model" : studio.modelStatus))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.leading, 6)

            Spacer()

            if studio.busy {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.75)
                    .help("AI is responding")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .liquidGlassCapsule(tint: studio.busy ? NexusTheme.mint : nil)
    }
}
