// Copyright (c) 2026 Vineet Bhatt
import AppKit
import SwiftUI

@main
struct NexusApp: App {
    @NSApplicationDelegateAdaptor(AppLifecycle.self) var delegate
    @StateObject var studio = Workspace()
    var body: some Scene {
        Window("NEXUS AI", id: "studio") {
            StudioWindow().environmentObject(studio)
                .frame(minWidth: 960, minHeight: 650)
                .onDisappear { studio.end() }
        }
        .defaultSize(width: 1180, height: 790)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandMenu("Session") {
                Button("Open Live Session") { studio.page = .live }.keyboardShortcut("l", modifiers: [.command, .shift])
                Button("End Session…") { studio.requestEnd() }.keyboardShortcut(".", modifiers: [.command, .shift])
            }
        }
        Settings {
            ScrollView { SettingsPanel(page: .privacy).environmentObject(studio).padding(24) }.frame(width: 540, height: 420)
        }
    }
}
final class AppLifecycle: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct StudioWindow: View {
    @EnvironmentObject var studio: Workspace
    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 11) {
                    Insignia().frame(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("NEXUS AI").font(.system(size: 16, weight: .bold)).tracking(1.1)
                        Text("Interview studio").font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 18).padding(.vertical, 20)
                List(selection: Binding<Page?>(get: { studio.page }, set: { if let value = $0 { studio.page = value } })) {
                    Section("Workspace") { rows([.dashboard, .live, .coding, .mock]) }
                    Section("Library") { rows([.knowledge, .history, .analytics]) }
                    Section("System") { rows([.models, .privacy, .api, .performance, .about]) }
                }.listStyle(.sidebar)
            }.navigationSplitViewColumnWidth(min: 185, ideal: 204, max: 245)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 23) {
                    if studio.page != .dashboard {
                        Text(studio.page.rawValue).font(.system(size: 32, weight: .semibold)).accessibilityAddTraits(.isHeader)
                    }
                    switch studio.page {
                    case .dashboard: Dashboard()
                    case .live: LivePanel(capture: studio.capture)
                    case .coding: CodingPanel()
                    case .mock: MockPanel()
                    case .history, .analytics, .performance, .knowledge: LibraryPanel(page: studio.page)
                    case .privacy, .api, .models, .about: SettingsPanel(page: studio.page)
                    }
                    if !studio.message.isEmpty {
                        Text(studio.message).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }.frame(maxWidth: 1120, alignment: .leading).padding(30).frame(maxWidth: .infinity)
            }.navigationTitle(studio.page.rawValue)
            .toolbar {
                ToolbarItem { CaptureIndicator(capture: studio.capture) }
                ToolbarItem { Button("End session", systemImage: "stop.circle") { studio.requestEnd() } }
            }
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
    }
    func rows(_ pages: [Page]) -> some View {
        ForEach(pages) { page in Label(page.rawValue, systemImage: page.symbol).tag(page).padding(.vertical, 2) }
    }
}
