import AppKit
import SwiftUI

/// Zalvik Voice Nano Banana 3 interlocking ZV + acoustic speech-beam mark rendered from bundled PNGs with crisp SwiftUI vector fallback.
struct ZalvikBrandMarkView: View {
    @Environment(\.zalvikTheme) var theme
    var size: CGFloat = 32

    private var bundledImage: NSImage? {
        let name = theme.isDark ? "zalvik-mark-dark-512" : "zalvik-mark-light-512"
        if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "branding/png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }

    var body: some View {
        Group {
            if let nsImg = bundledImage {
                Image(nsImage: nsImg)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                Canvas { ctx, canvasSize in
                    let w = canvasSize.width
                    let h = canvasSize.height
                    let scale = min(w, h) / 512.0

                    let pad = 32.0 * scale
                    let outerRect = CGRect(x: pad, y: pad, width: w - pad * 2, height: h - pad * 2)
                    let outerPath = Path(roundedRect: outerRect, cornerRadius: 102.0 * scale)
                    ctx.fill(outerPath, with: .color(theme.isDark ? Color(hex: 0x0B111F) : theme.surface))
                    ctx.stroke(outerPath, with: .color(theme.border), lineWidth: max(1.0, 6.0 * scale))

                    func poly(_ pts: [(Double, Double)]) -> Path {
                        var p = Path()
                        guard let first = pts.first else { return p }
                        p.move(to: CGPoint(x: first.0 * scale, y: first.1 * scale))
                        for pt in pts.dropFirst() {
                            p.addLine(to: CGPoint(x: pt.0 * scale, y: pt.1 * scale))
                        }
                        p.closeSubpath()
                        return p
                    }

                    let zvPts: [(Double, Double)] = [
                        (117, 129), (281, 129), (322, 195), (316, 253), (310, 228),
                        (300, 209), (290, 195), (266, 174), (176, 287), (245, 288),
                        (279, 342), (379, 169), (440, 169), (317, 382), (271, 382),
                        (243, 338), (72, 338), (198, 180), (81, 180),
                    ]
                    let beamPts: [(Double, Double)] = [
                        (241, 234), (249, 241), (254, 250), (256, 258), (255, 271), (212, 271),
                    ]
                    let arcInnerPts: [(Double, Double)] = [
                        (253, 218), (260, 222), (266, 229), (272, 238), (276, 251), (276, 273),
                        (267, 292), (263, 286), (269, 270), (269, 254), (262, 236), (250, 223),
                    ]
                    let arcOuterPts: [(Double, Double)] = [
                        (266, 203), (270, 205), (278, 213), (287, 226), (293, 240), (296, 255),
                        (296, 268), (293, 283), (287, 298), (279, 310), (274, 303), (281, 294),
                        (287, 280), (289, 269), (289, 255), (285, 239), (281, 229), (272, 217), (262, 208),
                    ]

                    ctx.fill(poly(zvPts), with: .color(theme.textPrimary))
                    ctx.fill(poly(beamPts), with: .color(Color(hex: theme.isDark ? 0x84CC16 : 0x65A30D)))
                    ctx.fill(poly(arcInnerPts), with: .color(theme.accent))
                    ctx.fill(poly(arcOuterPts), with: .color(theme.accent))
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Zalvik Voice emblem")
    }
}

struct LiveMicMeter: View {
    @Environment(\.zalvikTheme) var theme
    let level: Double
    var barCount: Int = 24

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<barCount, id: \.self) { idx in
                let threshold = Double(idx + 1) / Double(barCount)
                let lit = level >= threshold * 0.85
                let heightRatio = 0.28 + 0.72 * sin(Double(idx) / Double(barCount) * .pi)
                RoundedRectangle(cornerRadius: 2)
                    .fill(
                        lit
                        ? (threshold > 0.82 ? theme.warning : theme.accent)
                        : theme.border
                    )
                    .frame(width: 4, height: max(6, 26 * heightRatio * (lit ? max(0.5, level) : 0.45)))
                    .animation(theme.reduceMotion ? nil : .easeOut(duration: 0.08), value: level)
            }
        }
        .frame(height: 28)
        .accessibilityLabel("Microphone input meter")
        .accessibilityValue("\(Int(level * 100)) percent")
    }
}

/// Clean matte workstation card respecting dark, light, and high-contrast accessibility tokens.
struct ThemedSurfaceCard<Content: View>: View {
    @Environment(\.zalvikTheme) var theme
    var highlighted: Bool = false
    var elevated: Bool = false
    var cornerRadius: CGFloat = ZalvikTokens.radiusLG
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background(elevated ? theme.surfaceElevated : theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        highlighted ? theme.accent : theme.border,
                        lineWidth: highlighted ? ZalvikTokens.borderWidthFocused : ZalvikTokens.borderWidth
                    )
            )
    }
}

struct QualityControlPopover: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Audio Quality Control", systemImage: "dial.max.fill")
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer()
                Text(app.highestInstalledTier.rawValue)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(theme.surfaceElevated)
                    .foregroundStyle(theme.accent)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(theme.border, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Fidelity Mode")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.textSecondary)
                Picker("Tier", selection: Binding(
                    get: { app.activeStudioTier },
                    set: { app.applyStudioTier($0) }
                )) {
                    ForEach(QualityTier.allCases) { tier in
                        Text(tier.rank <= app.highestInstalledTier.rank ? tier.rawValue : "\(tier.rawValue) (Not installed)")
                            .tag(tier)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Compute Precision").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Picker("Precision", selection: $app.settings.mlxPrecision) {
                        Text("bfloat16").tag("bfloat16")
                        Text("float16").tag("float16")
                        Text("float32").tag("float32")
                    }
                    .labelsHidden()
                    .onChange(of: app.settings.mlxPrecision) { _, _ in
                        app.persistSettings()
                        Task { try? await app.pushWorkerConfig() }
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Mastering Chain").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Picker("FX", selection: $app.settings.fxPreset) {
                        ForEach(StudioFxPreset.allCases) { p in Text(p.label).tag(p.rawValue) }
                    }
                    .labelsHidden()
                    .onChange(of: app.settings.fxPreset) { _, _ in app.persistSettings() }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Diffusion Steps")
                    Spacer()
                    Text("\(app.steps)").monospacedDigit().foregroundStyle(theme.textSecondary)
                }
                .font(.caption)
                Slider(value: Binding(get: { Double(app.steps) }, set: { app.steps = Int($0.rounded()) }), in: 8...48, step: 4)

                HStack {
                    Text("CFG Guidance")
                    Spacer()
                    Text(String(format: "%.1f", app.guidanceScale)).monospacedDigit().foregroundStyle(theme.textSecondary)
                }
                .font(.caption)
                Slider(value: $app.guidanceScale, in: 0.0...4.0, step: 0.5)

                HStack {
                    Text("Pitch Trim")
                    Spacer()
                    Text(String(format: "%+.1f st", app.settings.pitchSemitones)).monospacedDigit().foregroundStyle(theme.textSecondary)
                }
                .font(.caption)
                Slider(value: $app.settings.pitchSemitones, in: -6.0...6.0, step: 0.5)
                    .onChange(of: app.settings.pitchSemitones) { _, _ in app.persistSettings() }
            }

            VStack(alignment: .leading, spacing: 6) {
                Toggle("80 Hz Highpass + Broadcast Loudness", isOn: $app.settings.masterAudio)
                    .font(.caption)
                    .onChange(of: app.settings.masterAudio) { _, _ in app.persistSettings() }
                Toggle("Auto-Trim Leading & Trailing Silence", isOn: $app.settings.autoTrimSilence)
                    .font(.caption)
                    .onChange(of: app.settings.autoTrimSilence) { _, _ in app.persistSettings() }
            }

            if let qc = app.lastQcReport {
                Divider().overlay(theme.border)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Last Output QC Audit")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Spacer()
                        Text(qc.qcGrade)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background((qc.clippingDetected ? theme.error : theme.success).opacity(0.16))
                            .foregroundStyle(qc.clippingDetected ? theme.error : theme.success)
                            .clipShape(Capsule())
                    }
                    HStack(spacing: 12) {
                        Text("RMS \(qc.rmsDb, specifier: "%.1f") dB")
                        Text("Peak \(qc.peakDb, specifier: "%.1f") dB")
                        Text("Silence \(Int(qc.silenceRatio * 100))%")
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.textSecondary)
                }
            }
        }
        .padding(16)
        .frame(width: 390)
        .background(theme.sidebarBg)
    }
}

struct TelemetryPopover: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Workstation Telemetry", systemImage: "cpu.fill")
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer()
                Button("Refresh") { Task { await app.refreshStatus() } }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
            }

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Text("OmniVoice MLX").foregroundStyle(theme.textSecondary)
                    Text(app.workerStatus.ttsLoaded ? "Loaded (\(app.workerStatus.precision))" : "Standby (Auto-load)")
                        .foregroundStyle(app.workerStatus.ttsLoaded ? theme.success : theme.textPrimary)
                }
                GridRow {
                    Text("KittenTTS ONNX").foregroundStyle(theme.textSecondary)
                    Text(app.workerStatus.kittenLoaded ? "Loaded" : "Standby")
                        .foregroundStyle(app.workerStatus.kittenLoaded ? theme.success : theme.textPrimary)
                }
                GridRow {
                    Text("Process RAM").foregroundStyle(theme.textSecondary)
                    Text(String(format: "%.0f MB (Peak %.0f MB)", app.workerStatus.rssMb, app.workerStatus.peakRssMb))
                        .monospacedDigit()
                }
                GridRow {
                    Text("Metal MLX GPU").foregroundStyle(theme.textSecondary)
                    Text(String(format: "%.0f MB Active (Peak %.0f MB)", app.workerStatus.mlxActiveMb, app.workerStatus.mlxPeakMb))
                        .monospacedDigit()
                }
                GridRow {
                    Text("Free SSD").foregroundStyle(theme.textSecondary)
                    Text(String(format: "%.1f GB available", app.workerStatus.freeDiskGb))
                        .monospacedDigit()
                }
            }
            .font(.caption)

            HStack(spacing: 8) {
                Button("Preload MLX Model") { Task { await app.loadModelNow() } }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .foregroundStyle(theme.accentForeground)
                    .controlSize(.small)
                    .disabled(!app.workerReady || app.workerStatus.ttsLoaded || app.isGenerating)

                Button("Unload Memory") { Task { await app.unloadModelNow() } }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!app.workerReady || (!app.workerStatus.ttsLoaded && !app.workerStatus.kittenLoaded) || app.isGenerating)

                Button("Open Infrastructure") {
                    app.showTelemetryPopover = false
                    app.selectedTab = .networkApi
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(16)
        .frame(width: 390)
        .background(theme.sidebarBg)
        .onAppear { Task { await app.refreshStatus() } }
    }
}

struct ThemePickerPopover: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Appearance & Accessibility", systemImage: "circle.lefthalf.filled")
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer()
                Text(theme.isDark ? "Dark" : "Light")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(theme.surfaceElevated)
                    .foregroundStyle(theme.accent)
                    .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Theme Mode").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                Picker("Theme Mode", selection: $app.settings.themeMode) {
                    ForEach(ThemeMode.allCases) { m in Text(m.rawValue).tag(m) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .onChange(of: app.settings.themeMode) { _, _ in app.persistSettings() }
            }

            Divider().overlay(theme.border)

            VStack(alignment: .leading, spacing: 8) {
                Toggle("High-Contrast Borders & Text", isOn: $app.settings.highContrastMode)
                    .font(.caption)
                    .onChange(of: app.settings.highContrastMode) { _, _ in app.persistSettings() }

                Toggle("Reduce Motion & Transitions", isOn: $app.settings.reduceMotionMode)
                    .font(.caption)
                    .onChange(of: app.settings.reduceMotionMode) { _, _ in app.persistSettings() }

                HStack {
                    Text("UI Text Scale (\(Int(app.settings.uiTextScale * 100))%)")
                        .font(.caption)
                    Spacer()
                    Picker("Text Scale", selection: $app.settings.uiTextScale) {
                        Text("90%").tag(0.9)
                        Text("100%").tag(1.0)
                        Text("115%").tag(1.15)
                        Text("130%").tag(1.3)
                    }
                    .labelsHidden()
                    .frame(width: 110)
                    .onChange(of: app.settings.uiTextScale) { _, _ in app.persistSettings() }
                }
            }
        }
        .padding(16)
        .frame(width: 380)
        .background(theme.sidebarBg)
    }
}

struct CommandPaletteSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme
    @Environment(\.dismiss) private var dismiss
    @State private var query: String = ""

    private struct PaletteEntry: Identifiable {
        let id = UUID().uuidString
        let icon: String
        let title: String
        let subtitle: String
        let badge: String
        let action: () -> Void
    }

    private var entries: [PaletteEntry] {
        var list: [PaletteEntry] = []

        for tab in NavigationTab.allCases {
            list.append(PaletteEntry(icon: tab.icon, title: "\(tab.section): \(tab.rawValue)", subtitle: "Jump to workspace module", badge: tab.section) {
                app.selectedTab = tab
                dismiss()
            })
        }

        for mode in ThemeMode.allCases {
            list.append(PaletteEntry(icon: "circle.lefthalf.filled", title: "Theme: \(mode.rawValue)", subtitle: "Switch workspace appearance", badge: "Appearance") {
                app.settings.themeMode = mode
                app.persistSettings()
                dismiss()
            })
        }

        for prof in app.profiles {
            list.append(PaletteEntry(icon: "person.wave.2", title: prof.name, subtitle: "Speak with cloned voice (\(prof.language))", badge: "Clone") {
                app.engineChoice = .omnivoiceClone
                app.selectedProfileId = prof.id
                app.isDialogueMode = false
                app.selectedTab = .studio
                dismiss()
            })
        }

        for gv in AppState.voiceGalleryCatalog {
            list.append(PaletteEntry(icon: "sparkles", title: gv.name, subtitle: "\(gv.category) · \(gv.language)", badge: gv.commercialSafe ? "Commercial" : "Preset") {
                app.useGalleryVoiceInStudio(gv)
                dismiss()
            })
        }

        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return Array(list.prefix(18)) }
        return list.filter { $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q) || $0.badge.lowercased().contains(q) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(theme.accent)
                TextField("Jump to workspaces, cloned voices, presets, or themes…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.title3)
                Button("Esc") { dismiss() }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
            }
            .padding(16)
            .background(theme.sidebarBg)

            Divider().overlay(theme.border)

            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(entries) { item in
                        Button {
                            item.action()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: item.icon).frame(width: 24).foregroundStyle(theme.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.subheadline.weight(.medium)).foregroundStyle(theme.textPrimary)
                                    Text(item.subtitle).font(.caption).foregroundStyle(theme.textSecondary)
                                }
                                Spacer()
                                Text(item.badge)
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(theme.surfaceElevated).foregroundStyle(theme.accent)
                                    .clipShape(Capsule())
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
            }
        }
        .frame(width: 580, height: 420)
        .background(theme.canvas)
    }
}
