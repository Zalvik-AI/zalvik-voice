import SwiftUI

enum ZalvikMobileTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case create = "Create"
    case record = "Audio & Mic"
    case settings = "Connect & Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .create: return "waveform.badge.plus"
        case .record: return "mic.fill"
        case .settings: return "server.rack"
        }
    }
}

struct ZalvikMobileBrandMark: View {
    var dark: Bool
    var size: CGFloat = 34

    var body: some View {
        let bg = dark ? Color(red: 11/255, green: 17/255, blue: 32/255) : Color(red: 248/255, green: 250/255, blue: 252/255)
        let surf = dark ? Color(red: 22/255, green: 32/255, blue: 51/255) : Color.white
        let accent = dark ? Color(red: 45/255, green: 212/255, blue: 191/255) : Color(red: 15/255, green: 118/255, blue: 110/255)
        let accent2 = dark ? Color(red: 96/255, green: 165/255, blue: 250/255) : Color(red: 37/255, green: 99/255, blue: 235/255)

        return Canvas { ctx, sz in
            let s = min(sz.width, sz.height) / 512.0
            let outer = Path(roundedRect: CGRect(x: 32*s, y: 32*s, width: 448*s, height: 448*s), cornerRadius: 102*s)
            ctx.fill(outer, with: .color(bg))
            let inner = Path(roundedRect: CGRect(x: 50*s, y: 50*s, width: 412*s, height: 412*s), cornerRadius: 84*s)
            ctx.fill(inner, with: .color(surf))

            var zp = Path()
            zp.move(to: CGPoint(x: 136*s, y: 146*s))
            zp.addLine(to: CGPoint(x: 376*s, y: 146*s))
            zp.addLine(to: CGPoint(x: 144*s, y: 366*s))
            zp.addLine(to: CGPoint(x: 376*s, y: 366*s))
            ctx.stroke(zp, with: .color(accent), style: StrokeStyle(lineWidth: max(2, 40*s), lineCap: .round, lineJoin: .round))

            var wp = Path()
            wp.move(to: CGPoint(x: 92*s, y: 256*s))
            wp.addLine(to: CGPoint(x: 158*s, y: 256*s))
            wp.addLine(to: CGPoint(x: 194*s, y: 194*s))
            wp.addLine(to: CGPoint(x: 236*s, y: 322*s))
            wp.addLine(to: CGPoint(x: 280*s, y: 176*s))
            wp.addLine(to: CGPoint(x: 322*s, y: 298*s))
            wp.addLine(to: CGPoint(x: 356*s, y: 236*s))
            wp.addLine(to: CGPoint(x: 382*s, y: 256*s))
            wp.addLine(to: CGPoint(x: 420*s, y: 256*s))
            ctx.stroke(wp, with: .color(surf), style: StrokeStyle(lineWidth: max(2.5, 38*s), lineCap: .round, lineJoin: .round))
            ctx.stroke(wp, with: .color(accent2), style: StrokeStyle(lineWidth: max(1.5, 20*s), lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
    }
}

@main
struct ZalvikVoiceiOSApp: App {
    @StateObject private var engine = MobileEngineService()

    var body: some Scene {
        WindowGroup {
            AdaptiveRootView()
                .environmentObject(engine)
        }
    }
}

struct AdaptiveRootView: View {
    @EnvironmentObject var engine: MobileEngineService
    @Environment(\.horizontalSizeClass) private var hSize
    @Environment(\.colorScheme) private var scheme
    @State private var selectedTab: ZalvikMobileTab = .create

    private var isDark: Bool { scheme == .dark }
    private var accentColor: Color { isDark ? Color(red: 45/255, green: 212/255, blue: 191/255) : Color(red: 15/255, green: 118/255, blue: 110/255) }
    private var canvasColor: Color { isDark ? Color(red: 11/255, green: 17/255, blue: 32/255) : Color(red: 248/255, green: 250/255, blue: 252/255) }
    private var surfaceColor: Color { isDark ? Color(red: 22/255, green: 32/255, blue: 51/255) : Color.white }

    var body: some View {
        Group {
            if hSize == .regular {
                // iPadOS NavigationSplitView
                NavigationSplitView {
                    List(ZalvikMobileTab.allCases, selection: Binding(
                        get: { Optional(selectedTab) },
                        set: { if let v = $0 { selectedTab = v } }
                    )) { tab in
                        Label(tab.rawValue, systemImage: tab.icon).tag(tab)
                    }
                    .navigationTitle("Zalvik Voice")
                } detail: {
                    tabContent(selectedTab)
                        .background(canvasColor)
                }
            } else {
                // iPhone TabView
                TabView(selection: $selectedTab) {
                    ForEach(ZalvikMobileTab.allCases) { tab in
                        NavigationStack {
                            tabContent(tab)
                                .background(canvasColor)
                        }
                        .tabItem {
                            Label(tab.rawValue, systemImage: tab.icon)
                        }
                        .tag(tab)
                    }
                }
            }
        }
        .tint(accentColor)
    }

    @ViewBuilder
    private func tabContent(_ tab: ZalvikMobileTab) -> some View {
        switch tab {
        case .home:
            List {
                Section {
                    HStack(spacing: 12) {
                        ZalvikMobileBrandMark(dark: isDark, size: 42)
                        VStack(alignment: .leading) {
                            Text("Zalvik Voice Mobile").font(.headline)
                            Text(engine.connected ? "Connected · \(engine.serverPlatform)" : "Standalone Offline / Workstation Remote")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Quick Actions") {
                    Button { selectedTab = .create } label: { Label("Generate Speech", systemImage: "waveform") }
                    Button { selectedTab = .record } label: { Label("Record Voice Reference", systemImage: "mic") }
                    Button { selectedTab = .settings } label: { Label("Pair Local Mac / Docker Server", systemImage: "server.rack") }
                }
            }
            .navigationTitle("Zalvik Voice")

        case .create:
            Form {
                Section("Execution Mode") {
                    Picker("Mode", selection: $engine.mode) {
                        ForEach(MobileMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                if engine.mode == .remote {
                    Section("Workstation Voice") {
                        Picker("Voice", selection: $engine.selectedVoiceId) {
                            ForEach(engine.voices) { Text($0.label).tag($0.id) }
                        }
                    }
                }
                Section("Script") {
                    TextEditor(text: $engine.scriptText)
                        .frame(minHeight: 140)
                    HStack {
                        Text("Speed: \(engine.speed, specifier: "%.2fx")")
                        Slider(value: $engine.speed, in: 0.7...1.4, step: 0.05)
                    }
                }
                Section {
                    Button {
                        Task { await engine.generateSpeech() }
                    } label: {
                        HStack {
                            if engine.isBusy { ProgressView().padding(.trailing, 4) }
                            Text(engine.mode == .offline ? "Speak Locally (Offline)" : "Synthesize on Workstation")
                        }
                    }
                    .disabled(engine.isBusy)

                    if let url = engine.lastAudioURL {
                        Button(engine.isPlaying ? "Stop Playback" : "Replay Audio") {
                            engine.playLastAudio()
                        }
                        ShareLink(item: url) {
                            Label("Share / Save Audio File", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                Section("Status") {
                    Text(engine.errorMessage ?? engine.statusMessage)
                        .font(.caption)
                        .foregroundStyle(engine.errorMessage == nil ? Color.secondary : Color.red)
                }
            }
            .navigationTitle("Create")

        case .record:
            Form {
                Section("Local Microphone Capture") {
                    Button {
                        engine.toggleRecording()
                    } label: {
                        Label(engine.isRecording ? "Stop Recording" : "Record Voice Sample", systemImage: engine.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                    }
                    if let url = engine.lastAudioURL {
                        Button(engine.isPlaying ? "Stop Playback" : "Play Last Clip") {
                            engine.playLastAudio()
                        }
                        ShareLink(item: url) {
                            Label("Export / AirDrop Recording", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle("Audio & Mic")

        case .settings:
            Form {
                Section("Workstation Pairing") {
                    TextField("http://192.168.1.10:8765", text: $engine.serverUrl)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Optional Bearer Token", text: $engine.authToken)
                    Button("Connect & Fetch Voices") {
                        Task { await engine.probeWorkstation() }
                    }
                }
                Section("License & Privacy") {
                    Text("Zalvik Voice Mobile (AGPL-3.0). Runs local recording/AVSpeech offline or pairs directly over your encrypted local network.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Connect")
            .scrollContentBackground(.hidden)
            .background(surfaceColor.opacity(0.01))
        }
    }
}
