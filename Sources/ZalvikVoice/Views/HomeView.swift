import AppKit
import SwiftUI

struct HomeView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZalvikTokens.spacingLG) {
                // Header & Continue Active Project Banner
                ThemedSurfaceCard(highlighted: true) {
                    HStack(spacing: 16) {
                        ZalvikBrandMarkView(size: 52)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("Zalvik Voice")
                                    .font(ZalvikTokens.titleFont(scale: app.settings.uiTextScale))
                                    .foregroundStyle(theme.textPrimary)
                                Text("Active Project: \(app.activeProject.name)")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(theme.surfaceElevated)
                                    .foregroundStyle(theme.accent)
                                    .clipShape(Capsule())
                            }
                            Text(app.activeProject.description.isEmpty ? "100% local AI audio workstation · zero third-party telemetry or paywalls." : app.activeProject.description)
                                .font(.subheadline)
                                .foregroundStyle(theme.textSecondary)
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            Button {
                                app.selectedTab = .studio
                            } label: {
                                Label("Continue in Create", systemImage: "play.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.accent)
                            .foregroundStyle(theme.accentForeground)

                            Button {
                                app.selectedTab = .tools
                            } label: {
                                Label("Open Audio Lab", systemImage: "slider.horizontal.3")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(18)
                }

                // Quick Generate + Hardware Status / Local Storage Row
                HStack(alignment: .top, spacing: 16) {
                    ThemedSurfaceCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("Quick Text-to-Speech", systemImage: "waveform")
                                    .font(ZalvikTokens.sectionFont(scale: app.settings.uiTextScale))
                                    .foregroundStyle(theme.textPrimary)
                                Spacer()
                                Picker("Engine", selection: $app.engineChoice) {
                                    ForEach(StudioEngineChoice.allCases) { Text($0.rawValue).tag($0) }
                                }
                                .frame(width: 170)
                                .labelsHidden()
                            }

                            TextEditor(text: $app.scriptText)
                                .font(ZalvikTokens.bodyFont(scale: app.settings.uiTextScale))
                                .frame(height: 82)
                                .padding(8)
                                .scrollContentBackground(.hidden)
                                .background(theme.inputBg)
                                .clipShape(RoundedRectangle(cornerRadius: ZalvikTokens.radiusSM))
                                .overlay(RoundedRectangle(cornerRadius: ZalvikTokens.radiusSM).strokeBorder(theme.border, lineWidth: 1))
                                .onChange(of: app.scriptText) { _, _ in app.saveDraftDebounced() }

                            HStack(spacing: 10) {
                                Button {
                                    app.isDialogueMode = false
                                    Task { await app.generateSpeech() }
                                } label: {
                                    if app.isGenerating {
                                        HStack(spacing: 6) { ProgressView().controlSize(.small); Text(app.progress.message) }
                                    } else {
                                        Label("Generate Speech", systemImage: "play.circle.fill")
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(theme.accent)
                                .foregroundStyle(theme.accentForeground)
                                .disabled(!app.workerReady || app.isGenerating)

                                Button("Clone Voice") { app.selectedTab = .voices }
                                    .buttonStyle(.bordered)

                                Spacer()
                                if let banner = app.statusBanner {
                                    Text(banner).font(.caption).foregroundStyle(theme.accent).lineLimit(1)
                                }
                            }
                        }
                        .padding(16)
                    }
                    .frame(maxWidth: .infinity)

                    ThemedSurfaceCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("Worker Health & Local Storage", systemImage: "cpu")
                                    .font(ZalvikTokens.sectionFont(scale: app.settings.uiTextScale))
                                    .foregroundStyle(theme.textPrimary)
                                Spacer()
                                Text(app.workerReady ? "Healthy" : "Booting")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 8).padding(.vertical, 2)
                                    .background((app.workerReady ? theme.success : theme.warning).opacity(0.16))
                                    .foregroundStyle(app.workerReady ? theme.success : theme.warning)
                                    .clipShape(Capsule())
                            }
                            HStack(spacing: 10) {
                                statusTile("Process RAM", String(format: "%.0f MB", app.workerStatus.rssMb))
                                statusTile("MLX GPU", String(format: "%.0f MB", app.workerStatus.mlxActiveMb))
                                statusTile("Free SSD", String(format: "%.1f GB", app.workerStatus.freeDiskGb))
                            }
                            Divider().overlay(theme.border)
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Outputs Folder").font(.caption2).foregroundStyle(theme.textSecondary)
                                    Text(app.effectiveOutputDirectory.path)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(theme.textPrimary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Spacer()
                                Button("Reveal") { NSWorkspace.shared.open(app.effectiveOutputDirectory) }
                                    .buttonStyle(.bordered).controlSize(.mini)
                            }
                        }
                        .padding(16)
                    }
                    .frame(width: 370)
                }

                // Quick Actions Strip
                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick Actions").font(.headline).foregroundStyle(theme.textPrimary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 10)], spacing: 10) {
                        quickActionCard("Text-to-Speech", "waveform", "Single & multi-speaker") { app.selectedTab = .studio }
                        quickActionCard("Clone Voice", "person.wave.2", "From 5–15s reference") { app.selectedTab = .voices }
                        quickActionCard("Video Dubbing", "captions.bubble", "ASR + 200-lang translate") { app.selectedTab = .transcribeDub }
                        quickActionCard("Noise & Stems", "wand.and.stars", "Edit, denoise, timeline") { app.selectedTab = .tools }
                        quickActionCard("Audiobook & Batch", "book.closed", "Chapters & multi-line") { app.selectedTab = .audiobook }
                        quickActionCard("Infrastructure", "server.rack", "Models, Workers & API") { app.selectedTab = .networkApi }
                    }
                }

                // Recent Projects + Installed Models + Recent Generations
                HStack(alignment: .top, spacing: 16) {
                    ThemedSurfaceCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Recent Projects").font(.headline).foregroundStyle(theme.textPrimary)
                                Spacer()
                                Button("All →") { app.selectedTab = .projects }.buttonStyle(.borderless).font(.caption)
                            }
                            ForEach(app.projects.prefix(4)) { proj in
                                let active = proj.id == app.activeProject.id
                                Button {
                                    app.settings.activeProjectId = proj.id
                                    app.persistSettings()
                                    app.selectedTab = .studio
                                } label: {
                                    HStack {
                                        Image(systemName: active ? "folder.fill" : "folder").foregroundStyle(theme.accent)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(proj.name).font(.subheadline.weight(.medium)).foregroundStyle(theme.textPrimary)
                                            Text(proj.description.isEmpty ? "Local project" : proj.description)
                                                .font(.caption2).foregroundStyle(theme.textSecondary).lineLimit(1)
                                        }
                                        Spacer()
                                        Text(active ? "Active" : "Continue")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(active ? theme.accent : theme.textSecondary)
                                    }
                                    .padding(8)
                                    .background(theme.inputBg)
                                    .clipShape(RoundedRectangle(cornerRadius: ZalvikTokens.radiusSM))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14)
                    }

                    ThemedSurfaceCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Installed Models").font(.headline).foregroundStyle(theme.textPrimary)
                                Spacer()
                                Button("Manage →") { app.selectedTab = .networkApi }.buttonStyle(.borderless).font(.caption)
                            }
                            if let models = app.discovery?.allModels {
                                ForEach(models) { m in
                                    HStack {
                                        Circle().fill(m.ready ? theme.success : theme.textMuted).frame(width: 7, height: 7)
                                        Text(m.name).font(.caption.weight(.medium)).foregroundStyle(theme.textPrimary).lineLimit(1)
                                        Spacer()
                                        Text(m.ready ? String(format: "%.0f MB", m.sizeMb) : "Not installed")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(m.ready ? theme.success : theme.textSecondary)
                                    }
                                }
                            } else {
                                Text("Scanning local HuggingFace model cache…").font(.caption).foregroundStyle(theme.textSecondary)
                            }
                        }
                        .padding(14)
                    }
                }

                // Recent Audio Generations
                ThemedSurfaceCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Recent Audio Generations (\(app.history.count))")
                                .font(.headline).foregroundStyle(theme.textPrimary)
                            Spacer()
                            Button("Open Library →") { app.selectedTab = .history }.buttonStyle(.borderless).font(.caption)
                        }
                        if app.history.isEmpty {
                            Text("No takes generated yet. Generate speech above or clone a voice in Create.")
                                .font(.caption).foregroundStyle(theme.textSecondary)
                        } else {
                            ForEach(app.history.prefix(5)) { item in
                                HStack(spacing: 12) {
                                    Button { app.playHistoryItem(item) } label: {
                                        Image(systemName: "play.circle.fill").font(.title3).foregroundStyle(theme.accent)
                                    }.buttonStyle(.borderless)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(item.voiceName) · \(item.modeLabel)")
                                            .font(.subheadline.weight(.medium)).foregroundStyle(theme.textPrimary)
                                        Text(item.text)
                                            .font(.caption).foregroundStyle(theme.textSecondary).lineLimit(1)
                                    }
                                    Spacer()
                                    Text(String(format: "%.1fs", item.durationSeconds))
                                        .font(.caption.monospacedDigit()).foregroundStyle(theme.textSecondary)
                                    Button("Add to Timeline") {
                                        app.addHistoryClipToTimeline(item)
                                        app.selectedTab = .tools
                                    }.buttonStyle(.bordered).controlSize(.mini)
                                }
                                .padding(8)
                                .background(theme.inputBg)
                                .clipShape(RoundedRectangle(cornerRadius: ZalvikTokens.radiusSM))
                            }
                        }
                    }
                    .padding(14)
                }
            }
            .padding(20)
        }
        .background(theme.canvas)
    }

    private func statusTile(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundStyle(theme.textSecondary)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(theme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(theme.inputBg)
        .clipShape(RoundedRectangle(cornerRadius: ZalvikTokens.radiusSM))
        .overlay(RoundedRectangle(cornerRadius: ZalvikTokens.radiusSM).strokeBorder(theme.border, lineWidth: 1))
    }

    private func quickActionCard(_ title: String, _ icon: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ThemedSurfaceCard {
                HStack(spacing: 10) {
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(theme.accent)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(theme.textPrimary)
                        Text(sub).font(.caption2).foregroundStyle(theme.textSecondary).lineLimit(1)
                    }
                    Spacer()
                }
                .padding(12)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }
}
