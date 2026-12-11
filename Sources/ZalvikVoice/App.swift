import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var appState: AppState?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "--snapshot-dir"),
           ProcessInfo.processInfo.arguments.count > idx + 1 {
            let outDir = URL(fileURLWithPath: ProcessInfo.processInfo.arguments[idx + 1], isDirectory: true)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                self.renderUISnapshots(to: outDir)
                NSApp.terminate(nil)
            }
            return
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    @MainActor
    private func renderUISnapshots(to dir: URL) {
        guard let state = appState else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let savedMode = state.settings.themeMode
        let savedTab = state.selectedTab
        let snapshots: [(String, ThemeMode, NavigationTab)] = [
            ("macos-home-dark.png", .dark, .home),
            ("macos-home-light.png", .light, .home),
            ("macos-create-dark.png", .dark, .studio),
            ("macos-dub-dark.png", .dark, .transcribeDub),
            ("macos-audio-dark.png", .dark, .tools),
            ("macos-audiobook-dark.png", .dark, .audiobook),
            ("macos-infra-dark.png", .dark, .networkApi),
            ("macos-settings-dark.png", .dark, .settings),
        ]
        for (name, mode, tab) in snapshots {
            state.settings.themeMode = mode
            state.selectedTab = tab
            let view = MainView()
                .environmentObject(state)
                .frame(width: 1280, height: 820)
            let hosting = NSHostingView(rootView: view)
            hosting.frame = NSRect(x: 0, y: 0, width: 1280, height: 820)
            let win = NSWindow(
                contentRect: NSRect(x: -4000, y: -4000, width: 1280, height: 820),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            win.contentView = hosting
            win.appearance = NSAppearance(named: mode == .dark ? .darkAqua : .aqua)
            hosting.layoutSubtreeIfNeeded()
            if let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
                hosting.cacheDisplay(in: hosting.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: dir.appendingPathComponent(name))
                }
            }
            win.orderOut(nil)
        }
        state.settings.themeMode = savedMode
        state.selectedTab = savedTab
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        for window in sender.windows {
            if let sheet = window.attachedSheet {
                window.endSheet(sheet)
            }
        }
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        appState?.watchTimer?.invalidate()
        appState?.worker.shutdownSync()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct ZalvikVoiceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup("Zalvik Voice") {
            MainView()
                .environmentObject(appState)
                .frame(minWidth: 1080, minHeight: 720)
                .onAppear { delegate.appState = appState }
        }
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
