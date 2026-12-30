// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

@main
struct NexusApp: App {
    @NSApplicationDelegateAdaptor(AppLifecycle.self) var delegate
    @StateObject var studio = Workspace()
    /// The user's shortcuts for the main commands, which the Session menu reads.
    @StateObject var shortcuts = ShortcutSettings.shared

    var body: some Scene {
        Window("NEXUS AI", id: "studio") {
            StudioWindow(answerPanel: delegate.answerPanel, presenter: delegate.studioPresenter)
                .environmentObject(studio)
                .frame(minWidth: 740, minHeight: 560)
                // Quitting asks first when this session has work (DESK-24).
                .onAppear { delegate.studio = studio }
                // Once, at the first launch: what the app asks macOS for. It requests nothing.
                .permissionsGuideOnFirstLaunch()
        }
        .defaultSize(width: 1180, height: 790)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandMenu("Session") {
                Button("Open Live Session") { sessionMenu.openLiveSession() }
                    .keyboardShortcut("l", modifiers: [.command, .shift])
                Button("End Session…") { sessionMenu.endSession() }
                    .keyboardShortcut(shortcuts.keyboardShortcut(for: .endSession))
                Divider()
                CaptureMenuCommands(capture: studio.capture, menu: sessionMenu, shortcuts: shortcuts.map)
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
            .background(NexusTheme.canvas)
            .frame(width: 540, height: 420)
        }
        // Always shown: whether a session is active and what is recorded. It starts no capture.
        MenuBarExtra {
            MenuBarStatusMenu(studio: studio, capture: studio.capture,
                              openStudio: { delegate.studioPresenter.present() },
                              endSession: { sessionMenu.endSession() })
        } label: {
            MenuBarStatusLabel(capture: studio.capture)
        }
    }

    /// The Session menu brings the studio forward before it acts (DESK-25).
    private var sessionMenu: SessionMenu {
        let presenter = delegate.studioPresenter
        return SessionMenu(studio: studio, presentStudio: { presenter.present() })
    }
}

@MainActor
final class AppLifecycle: NSObject, NSApplicationDelegate {
    /// The studio's session, set when the studio window appears. Until then there can be
    /// no session work, so quitting goes ahead.
    weak var studio: Workspace?
    /// The floating answer panel. Opened only from the Session menu, and closed with the studio.
    let answerPanel = AnswerPanelController()
    /// Brings the studio forward for the Session menu and the answer panel (DESK-25).
    let studioPresenter = StudioPresenter()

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
    /// Brings this window forward (DESK-25). The app passes its own; a test gets a new one.
    var presenter = StudioPresenter()
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let workspace = studio
        let panel = answerPanel

        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                sidebarBrand

                Button {
                    studio.page = .models
                } label: {
                    SidebarStatusBar(studio: studio)
                }
                .buttonStyle(.plain)
                .help("Show the local models")
                .padding(.horizontal, Self.sidebarInset)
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
                VStack(alignment: .leading, spacing: NexusTheme.cardSpacing) {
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
                        messageStrip
                    }
                }
                .frame(maxWidth: 1080, alignment: .leading)
                // StudioRenderTests and the narrow-window checks assume 26 points each side.
                .padding(.horizontal, 26)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }
            .background(NexusTheme.canvas)
            .softTopScrollEdge()
            .navigationTitle(studio.page.rawValue)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    if studio.busy {
                        GeneratingIndicator()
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
                // Saves this session as a Markdown file, only where the user chooses.
                ToolbarItem { SessionReportButton() }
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
        // The answer panel's buttons and the Session menu bring this window forward, through the
        // presenter, which activates the app first: the panel never takes focus (DESK-25).
        .onAppear {
            let open = openWindow
            let presenter = self.presenter
            presenter.openStudio = {
                open(id: "studio")
            }
            panel?.showStudio = {
                presenter.present()
            }
        }
        .background(StudioWindowReader(presenter: presenter))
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

    /// How far the mark and the model box sit from the sidebar's leading edge. The sidebar's
    /// section headings start 14 points in (measured on the studio's screenshots), so the three
    /// share one edge.
    private static let sidebarInset: CGFloat = 14

    /// The app mark, name and subtitle at the top of the sidebar, read as one element.
    private var sidebarBrand: some View {
        HStack(spacing: 10) {
            Insignia()
                .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text("NEXUS AI")
                    .font(.system(size: 14, weight: .semibold))
                Text("Interview studio")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(.horizontal, Self.sidebarInset)
        .padding(.vertical, 12)
    }

    /// App messages, including refusals, at the bottom of every page. Primary text on a card, so
    /// a refusal or an error reads as clearly as the page above it.
    private var messageStrip: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(studio.message)
                .font(.callout)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: 12)
    }
}

// MARK: - Sidebar status

/// The model the next request would use, at the top of the sidebar (M3). A click opens Models.
struct SidebarStatusBar: View {
    @ObservedObject var studio: Workspace

    var body: some View {
        let inUse = studio.modelInUse
        // The dot and the spinner line up with the first line of text, also when it wraps.
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle()
                .fill(inUse.name == nil ? NexusTheme.warning : NexusTheme.accent)
                .frame(width: 6, height: 6)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 3.5 }
            Text(Self.title(inUse))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if studio.busy {
                ProgressView()
                    .controlSize(.mini)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 3.5 }
                    .help("An answer is being generated")
                    // In the sidebar's button: shown to assistive apps, it would make the button a
                    // busy indicator. The toolbar says "Generating".
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .wellBackground(cornerRadius: 8)
    }

    /// The model's name without its tag, shortened to fit, and "Cloud" before a cloud model; or
    /// why no model would answer.
    static func title(_ inUse: ModelInUse) -> String {
        switch inUse {
        case .local(let name, _):
            return short(name)
        case .cloud(let name):
            return "Cloud · " + short(name)
        case .unavailable(let reason):
            return reason.isEmpty ? "No model" : reason
        }
    }

    private static func short(_ name: String) -> String {
        let short = name.components(separatedBy: ":").first ?? name
        return short.count > 20 ? String(short.prefix(18)) + "…" : short
    }
}

// MARK: - Page header

/// A page's title and a one-line summary of what it is for.
struct PageHeader: View {
    let page: Page

    var body: some View {
        StudioPageTitle(page.rawValue) {
            if !page.summary.isEmpty {
                Text(page.summary)
            }
        }
    }
}

/// The large title at the top of a page, read as a heading, and a secondary line under it. The
/// Dashboard and every other page use it, so titles look the same and sit in the same place.
struct StudioPageTitle<Subtitle: View>: View {
    let title: String
    let subtitle: Subtitle

    init(_ title: String, @ViewBuilder subtitle: () -> Subtitle) {
        self.title = title
        self.subtitle = subtitle()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 26, weight: .bold))
                .tracking(-0.3)
                .accessibilityAddTraits(.isHeader)
            subtitle
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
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
