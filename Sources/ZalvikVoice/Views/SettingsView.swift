import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme
    @State private var showLicenseSheet: Bool = false

    private var licenseText: String {
        if let bundleRes = Bundle.main.resourcePath {
            let p = URL(fileURLWithPath: bundleRes).appendingPathComponent("LICENSE")
            if let txt = try? String(contentsOf: p, encoding: .utf8) { return txt }
        }
        return "Zalvik Voice is licensed under the GNU Affero General Public License v3.0 (AGPL-3.0). See repository LICENSE and NOTICE files for full terms and third-party model attributions."
    }

    private var noticeText: String {
        if let bundleRes = Bundle.main.resourcePath {
            let p = URL(fileURLWithPath: bundleRes).appendingPathComponent("NOTICE")
            if let txt = try? String(contentsOf: p, encoding: .utf8) { return txt }
        }
        return "Runtime third-party models downloaded locally by the user: OmniVoice (Apache-2.0 code / CC-BY-NC weights), KittenTTS Mini 0.8 (Apache-2.0), faster-whisper (MIT), sherpa-onnx Parakeet & Whisper (Apache-2.0 / CC-BY-4.0), NLLB-200 (CC-BY-NC-4.0)."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZalvikTokens.spacingLG) {
                Text("Settings")
                    .font(ZalvikTokens.titleFont(scale: app.settings.uiTextScale))
                    .foregroundStyle(theme.textPrimary)

                // 1. Appearance & Accessibility
                settingsCard(title: "Appearance & Accessibility") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Theme Mode").font(.subheadline.weight(.medium))
                            Text("Detects macOS Dark or Light appearance automatically, or locks to Dark (#0B1120) / Light (#F8FAFC).")
                                .font(.caption).foregroundStyle(theme.textSecondary)
                        }
                        Spacer()
                        Picker("Theme Mode", selection: $app.settings.themeMode) {
                            ForEach(ThemeMode.allCases) { m in Text(m.rawValue).tag(m) }
                        }
                        .labelsHidden().frame(width: 240)
                        .onChange(of: app.settings.themeMode) { _, _ in app.persistSettings() }
                    }

                    Divider().overlay(theme.border)

                    Toggle("High-Contrast Borders & Secondary Labels", isOn: $app.settings.highContrastMode)
                        .onChange(of: app.settings.highContrastMode) { _, _ in app.persistSettings() }

                    Toggle("Reduce Motion & Animations", isOn: $app.settings.reduceMotionMode)
                        .onChange(of: app.settings.reduceMotionMode) { _, _ in app.persistSettings() }

                    HStack {
                        Text("Interface Text Scale")
                        Spacer()
                        Picker("UI Text Scale", selection: $app.settings.uiTextScale) {
                            Text("90% Compact").tag(0.9)
                            Text("100% Standard").tag(1.0)
                            Text("115% Large").tag(1.15)
                            Text("130% Accessibility").tag(1.3)
                        }
                        .labelsHidden().frame(width: 190)
                        .onChange(of: app.settings.uiTextScale) { _, _ in app.persistSettings() }
                    }
                }

                // 2. Audio Defaults
                settingsCard(title: "Audio Defaults") {
                    HStack {
                        Text("Default Mastering FX Chain")
                        Spacer()
                        Picker("FX", selection: $app.settings.fxPreset) {
                            ForEach(StudioFxPreset.allCases) { p in Text(p.label).tag(p.rawValue) }
                        }.labelsHidden().frame(width: 200)
                        .onChange(of: app.settings.fxPreset) { _, _ in app.persistSettings() }
                    }
                    HStack {
                        Text("Default Export Format & Bitrate")
                        Spacer()
                        Picker("Format", selection: $app.settings.exportFormat) {
                            Text("WAV").tag("wav")
                            Text("MP3").tag("mp3")
                            Text("M4A").tag("m4a")
                            Text("FLAC").tag("flac")
                        }.labelsHidden().frame(width: 110)
                        .onChange(of: app.settings.exportFormat) { _, _ in app.persistSettings() }
                    }
                    Toggle("Broadcast Loudness + 80 Hz Rumble High-Pass", isOn: $app.settings.masterAudio)
                        .onChange(of: app.settings.masterAudio) { _, _ in app.persistSettings() }
                    Toggle("Auto-Trim Leading & Trailing Silence", isOn: $app.settings.autoTrimSilence)
                        .onChange(of: app.settings.autoTrimSilence) { _, _ in app.persistSettings() }
                }

                // 3. Hardware Preferences
                settingsCard(title: "Hardware Preferences & Memory") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("MLX Compute Precision").font(.subheadline)
                            Text("bfloat16 halves RAM usage with full dynamic range.").font(.caption).foregroundStyle(theme.textSecondary)
                        }
                        Spacer()
                        Picker("Precision", selection: $app.settings.mlxPrecision) {
                            Text("bfloat16 (Recommended)").tag("bfloat16")
                            Text("float16").tag("float16")
                            Text("float32").tag("float32")
                        }.labelsHidden().frame(width: 210)
                        .onChange(of: app.settings.mlxPrecision) { _, _ in
                            app.persistSettings(); Task { try? await app.pushWorkerConfig() }
                        }
                    }

                    Toggle("16 GB Low-Memory Coordination Mode", isOn: $app.settings.lowMemoryMode)
                        .onChange(of: app.settings.lowMemoryMode) { _, _ in
                            app.persistSettings(); Task { try? await app.pushWorkerConfig() }
                        }

                    if let asrModels = app.discovery?.asrModels, !asrModels.isEmpty {
                        Picker("Default Reference ASR Model", selection: $app.settings.selectedAsrModelId) {
                            ForEach(asrModels) { m in Text("\(m.name) (\(m.ready ? "Ready" : "Missing"))").tag(m.id) }
                        }
                        .onChange(of: app.settings.selectedAsrModelId) { _, _ in app.persistSettings() }
                    }
                }

                // 4. Storage Locations & Backup / Restore
                settingsCard(title: "Storage Locations, Backup & Restore") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Audio Output Folder").font(.subheadline.weight(.medium))
                            Text(app.effectiveOutputDirectory.path).font(.caption2.monospaced()).foregroundStyle(theme.textSecondary).lineLimit(1)
                        }
                        Spacer()
                        Button("Change…") { app.chooseOutputDirectory() }.buttonStyle(.bordered).controlSize(.small)
                    }

                    Divider().overlay(theme.border)

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Full Workspace Backup & Restore").font(.subheadline.weight(.medium))
                            Text("Export settings, cloned voice profiles, projects, pronunciation glossary, and history into one portable archive.")
                                .font(.caption).foregroundStyle(theme.textSecondary)
                        }
                        Spacer()
                        Button("Export Backup…") { app.exportWorkspaceBackup() }
                            .buttonStyle(.bordered).controlSize(.small)
                            .disabled(!app.workerReady)
                        Button("Restore Backup…") { app.restoreWorkspaceBackup() }
                            .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small)
                            .disabled(!app.workerReady)
                    }
                }

                // 5. Privacy & Network Settings
                settingsCard(title: "Privacy & Network Settings") {
                    Text("Local-first guarantee: Zalvik Voice binds `HF_HUB_OFFLINE=1` during inference and sends zero analytics, telemetry, or audio uploads to external servers. Network calls only occur when you explicitly click Download Models, Check Updates, or pair LAN endpoints.")
                        .font(.caption).foregroundStyle(theme.textSecondary)
                    HStack {
                        Text("Outbound Webhook (Optional)").font(.caption.weight(.semibold))
                        TextField("Disabled unless configured", text: $app.settings.webhookUrl).textFieldStyle(.roundedBorder).font(.caption.monospaced())
                            .onChange(of: app.settings.webhookUrl) { _, _ in app.persistSettings() }
                        Toggle("Enable", isOn: $app.settings.webhookEnabled).labelsHidden()
                            .onChange(of: app.settings.webhookEnabled) { _, _ in app.persistSettings() }
                    }
                }

                // 6. Keyboard Shortcuts & Updates
                settingsCard(title: "Keyboard Shortcuts & Updates") {
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 6) {
                        GridRow { Text("⌘1 – ⌘6").font(.caption.monospaced().weight(.semibold)); Text("Switch primary workspaces (Home, Create, Audio & Video, Library, Infrastructure, Settings)").font(.caption).foregroundStyle(theme.textSecondary) }
                        GridRow { Text("⌘K").font(.caption.monospaced().weight(.semibold)); Text("Open Command Palette quick jump").font(.caption).foregroundStyle(theme.textSecondary) }
                        GridRow { Text("⌘Z / ⇧⌘Z").font(.caption.monospaced().weight(.semibold)); Text("Undo / Redo text and Audio Lab edits").font(.caption).foregroundStyle(theme.textSecondary) }
                    }

                    Divider().overlay(theme.border)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Installed Version: v\(app.updater.currentVersion)").font(.subheadline.weight(.medium))
                            if let msg = app.updater.statusMessage {
                                Text(msg).font(.caption).foregroundStyle(theme.accent)
                            }
                        }
                        Spacer()
                        Button(app.updater.isChecking ? "Checking…" : "Check for Updates") {
                            Task { await app.updater.checkForUpdates(feedUrlString: app.settings.updateFeedUrl) }
                        }.buttonStyle(.bordered).controlSize(.small).disabled(app.updater.isChecking)
                    }
                }

                // 7. Open-Source Licenses & About Zalvik
                settingsCard(title: "Open-Source Licenses & About Zalvik Voice") {
                    HStack(spacing: 14) {
                        ZalvikBrandMarkView(size: 52)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Zalvik Voice · AGPL-3.0 Open Source")
                                .font(.headline).foregroundStyle(theme.textPrimary)
                            Text("Original Zalvik audio workstation codebase licensed under GNU AGPL-3.0. Local weights & runtimes keep their respective upstream licenses.")
                                .font(.caption).foregroundStyle(theme.textSecondary)
                        }
                        Spacer()
                        Button("View AGPL-3.0 & Notices") { showLicenseSheet = true }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }
            .padding(22)
        }
        .background(theme.canvas)
        .sheet(isPresented: $showLicenseSheet) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("AGPL-3.0 License & Third-Party Notices").font(.headline)
                    Spacer()
                    Button("Close") { showLicenseSheet = false }.buttonStyle(.bordered)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("THIRD-PARTY ATTRIBUTIONS (NOTICE)").font(.caption.weight(.bold))
                        Text(noticeText).font(.system(size: 11.5, design: .monospaced)).textSelection(.enabled)
                        Divider()
                        Text("GNU AFFERO GENERAL PUBLIC LICENSE v3.0").font(.caption.weight(.bold))
                        Text(licenseText).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                    }
                }
            }
            .padding(20)
            .frame(width: 680, height: 520)
            .background(theme.canvas)
        }
    }

    private func settingsCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        let built = content()
        return VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundStyle(theme.textPrimary)
            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 10) { built }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
