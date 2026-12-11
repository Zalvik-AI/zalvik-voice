import SwiftUI

enum PrimaryNavGroup: String, CaseIterable, Identifiable {
    case home = "Home"
    case create = "Create"
    case audioVideo = "Audio and video"
    case library = "Library"
    case infrastructure = "Infrastructure"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .home: return "house"
        case .create: return "waveform.badge.plus"
        case .audioVideo: return "film.stack"
        case .library: return "books.vertical"
        case .infrastructure: return "server.rack"
        case .settings: return "gearshape"
        }
    }

    var shortcutKey: KeyEquivalent {
        switch self {
        case .home: return "1"
        case .create: return "2"
        case .audioVideo: return "3"
        case .library: return "4"
        case .infrastructure: return "5"
        case .settings: return "6"
        }
    }

    var subTabs: [NavigationTab] {
        switch self {
        case .home: return [.home]
        case .create: return [.studio, .voices, .gallery, .audiobook]
        case .audioVideo: return [.transcribeDub, .tools, .dictation]
        case .library: return [.history, .projects]
        case .infrastructure: return [.networkApi]
        case .settings: return [.settings]
        }
    }

    static func group(for tab: NavigationTab) -> PrimaryNavGroup {
        switch tab {
        case .home: return .home
        case .studio, .voices, .gallery, .audiobook: return .create
        case .transcribeDub, .tools, .dictation: return .audioVideo
        case .history, .projects: return .library
        case .networkApi: return .infrastructure
        case .settings: return .settings
        }
    }
}

struct MainView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.colorScheme) private var systemColorScheme
    @State private var hoveredGroup: PrimaryNavGroup?

    private var theme: ThemePalette { app.themePalette }
    private var activeGroup: PrimaryNavGroup { PrimaryNavGroup.group(for: app.selectedTab) }

    var body: some View {
        HStack(spacing: 0) {
            if !app.isSidebarCollapsed {
                sidebarRail
                    .frame(width: 248)
                Divider().overlay(theme.border)
            }

            VStack(spacing: 0) {
                topGlobalBar
                Divider().overlay(theme.border)

                if activeGroup.subTabs.count > 1 {
                    subNavigationBar
                    Divider().overlay(theme.border)
                }

                if let initErr = app.backendInitError {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(theme.error)
                        Text(initErr).font(.caption).textSelection(.enabled)
                        Spacer()
                        Button("Retry") { Task { await app.bootstrap() } }.buttonStyle(.bordered).controlSize(.small)
                    }
                    .padding(12)
                    .background(theme.error.opacity(0.12))
                    Divider().overlay(theme.border)
                }

                Group {
                    switch app.selectedTab {
                    case .home: HomeView()
                    case .studio: StudioView()
                    case .voices: VoicesView()
                    case .gallery: GalleryView()
                    case .audiobook: AudiobookView()
                    case .transcribeDub: TranscribeDubView()
                    case .dictation: DictationView()
                    case .tools: ToolsView()
                    case .projects: ProjectsView()
                    case .history: HistoryView()
                    case .networkApi: ServerApiView()
                    case .settings: SettingsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.canvas)

                PlayerBarView(
                    player: app.player,
                    onExportWav: { track in app.exportWavWithPanel(sourceWavPath: track.wavPath, suggestedName: "\(track.title).wav") },
                    onExportMp3: { track in app.exportCompressedWithPanel(sourceWavPath: track.wavPath, format: "mp3", suggestedName: "\(track.title).mp3") },
                    onExportM4a: { track in app.exportCompressedWithPanel(sourceWavPath: track.wavPath, format: "m4a", suggestedName: "\(track.title).m4a") }
                )
            }
        }
        .background(theme.canvas)
        .foregroundStyle(theme.textPrimary)
        .tint(theme.accent)
        .environment(\.zalvikTheme, theme)
        .preferredColorScheme(
            app.settings.themeMode == .system ? nil : (app.settings.themeMode == .dark ? .dark : .light)
        )
        .onAppear {
            app.systemIsDark = (systemColorScheme == .dark)
            app.restoreSavedDraftIfPresent()
        }
        .onChange(of: systemColorScheme) { _, newVal in
            app.systemIsDark = (newVal == .dark)
        }
        .sheet(isPresented: $app.showSetupWizard) {
            OnboardingSheet()
                .environmentObject(app)
                .environment(\.zalvikTheme, theme)
        }
        .sheet(isPresented: $app.showCommandPalette) {
            CommandPaletteSheet()
                .environmentObject(app)
                .environment(\.zalvikTheme, theme)
        }
        .task {
            if !app.workerReady && !app.isBootstrapping && app.backendInitError == nil {
                await app.bootstrap()
            }
        }
    }

    private var topGlobalBar: some View {
        HStack(spacing: 10) {
            Button {
                withAnimation(ZalvikTokens.quickAnimation(reduceMotion: app.settings.reduceMotionMode)) {
                    app.isSidebarCollapsed.toggle()
                }
            } label: {
                Image(systemName: "sidebar.left")
                    .padding(5)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .foregroundStyle(theme.textSecondary)
            .help("Toggle Navigation Sidebar")
            .accessibilityLabel("Toggle Navigation Sidebar")

            Menu {
                ForEach(app.projects) { p in
                    Button {
                        app.settings.activeProjectId = p.id
                        app.persistSettings()
                    } label: {
                        HStack {
                            Text(p.name)
                            if p.id == app.activeProject.id { Image(systemName: "checkmark") }
                        }
                    }
                }
                Divider()
                Button("Manage Projects…") { app.selectedTab = .projects }
            } label: {
                Label(app.activeProject.name, systemImage: "folder")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.textPrimary)
            }
            .menuStyle(.borderedButton)
            .controlSize(.small)

            if !app.lastAutosaveText.isEmpty {
                Text(app.lastAutosaveText)
                    .font(.caption2)
                    .foregroundStyle(theme.textSecondary)
            }

            Spacer()

            Button {
                app.showTelemetryPopover.toggle()
            } label: {
                HStack(spacing: 6) {
                    Circle().fill(app.workerReady ? (app.workerStatus.ttsLoaded ? theme.success : theme.accent) : theme.warning).frame(width: 7, height: 7)
                    Text(app.workerReady ? String(format: "%.0f MB · GPU %.0f", app.workerStatus.rssMb, app.workerStatus.mlxActiveMb) : "Starting…")
                        .font(.caption.monospacedDigit())
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .popover(isPresented: $app.showTelemetryPopover) {
                TelemetryPopover()
                    .environmentObject(app)
                    .environment(\.zalvikTheme, theme)
            }

            Button {
                app.showQualityControlPopover.toggle()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "dial.max").foregroundStyle(theme.accent)
                    Text("QC · \(app.activeStudioTier.rawValue) · \(app.steps)st")
                        .font(.caption.weight(.semibold))
                    if let qc = app.lastQcReport {
                        Text(qc.clippingDetected ? "Clip" : "Pass")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(qc.clippingDetected ? theme.error : theme.success)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .popover(isPresented: $app.showQualityControlPopover) {
                QualityControlPopover()
                    .environmentObject(app)
                    .environment(\.zalvikTheme, theme)
            }

            Button {
                app.showThemePopover.toggle()
            } label: {
                HStack(spacing: 6) {
                    Circle().fill(theme.accent).frame(width: 8, height: 8)
                    Text(app.settings.themeMode == .system ? (theme.isDark ? "System Dark" : "System Light") : app.settings.themeMode.rawValue)
                        .font(.caption.weight(.medium))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .popover(isPresented: $app.showThemePopover) {
                ThemePickerPopover()
                    .environmentObject(app)
                    .environment(\.zalvikTheme, theme)
            }

            Button {
                app.showCommandPalette = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass")
                    Text("⌘K")
                }
                .font(.caption.monospaced())
                .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .keyboardShortcut("k", modifiers: .command)
            .accessibilityLabel("Open Command Palette")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(theme.sidebarBg)
    }

    private var subNavigationBar: some View {
        HStack(spacing: 8) {
            ForEach(activeGroup.subTabs) { tab in
                let selected = app.selectedTab == tab
                Button {
                    app.selectedTab = tab
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: tab.icon).font(.caption)
                        Text(tab.rawValue)
                            .font(.caption.weight(selected ? .semibold : .medium))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(selected ? theme.surfaceElevated : theme.inputBg)
                    .foregroundStyle(selected ? theme.accent : theme.textSecondary)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().strokeBorder(selected ? theme.accent : theme.border, lineWidth: 1)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(theme.canvas)
    }

    private var sidebarRail: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ZalvikBrandMarkView(size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Zalvik Voice")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(theme.textPrimary)
                    Text("AGPL-3.0 · Local Audio")
                        .font(.caption2)
                        .foregroundStyle(theme.textSecondary)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)

            Divider().overlay(theme.border)

            VStack(spacing: 6) {
                ForEach(Array(PrimaryNavGroup.allCases.enumerated()), id: \.element.id) { idx, group in
                    let isSelected = activeGroup == group
                    let isHovered = hoveredGroup == group
                    Button {
                        if !group.subTabs.contains(app.selectedTab), let first = group.subTabs.first {
                            app.selectedTab = first
                        }
                    } label: {
                        HStack(spacing: 11) {
                            Image(systemName: group.icon)
                                .font(.system(size: 14, weight: .medium))
                                .frame(width: 20)
                                .foregroundStyle(isSelected ? theme.accent : theme.textSecondary)
                            Text(group.rawValue)
                                .font(.system(size: 13.5 * app.settings.uiTextScale, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? theme.textPrimary : theme.textSecondary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                            Spacer()
                            Text("⌘\(idx + 1)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(theme.textMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: ZalvikTokens.radiusMD, style: .continuous)
                                .fill(isSelected ? theme.surfaceElevated : (isHovered ? theme.surface : Color.clear))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: ZalvikTokens.radiusMD, style: .continuous)
                                .strokeBorder(isSelected ? theme.accent : Color.clear, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { over in hoveredGroup = over ? group : nil }
                    .keyboardShortcut(group.shortcutKey, modifiers: .command)
                    .accessibilityLabel("\(group.rawValue) workspace")
                }
            }
            .padding(12)

            Spacer()

            Divider().overlay(theme.border)

            Button {
                app.selectedTab = .networkApi
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(app.workerReady ? (app.workerStatus.ttsLoaded ? theme.success : theme.accent) : theme.warning)
                            .frame(width: 7, height: 7)
                        Text(app.workerReady ? "Compute Ready" : "Starting Engine")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Spacer()
                        Image(systemName: "server.rack")
                            .font(.caption)
                            .foregroundStyle(theme.accent)
                    }
                    if app.workerReady {
                        ProgressView(value: min(1.0, app.workerStatus.rssMb / 12000.0))
                            .progressViewStyle(.linear)
                            .tint(theme.accent)
                        Text(String(format: "%.0f MB RSS · %.0f MB GPU · %.0f GB free", app.workerStatus.rssMb, app.workerStatus.mlxActiveMb, app.workerStatus.freeDiskGb))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(theme.textSecondary)
                    } else {
                        Text("Initializing local worker…")
                            .font(.caption2)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(theme.surface)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .background(theme.sidebarBg)
    }
}
