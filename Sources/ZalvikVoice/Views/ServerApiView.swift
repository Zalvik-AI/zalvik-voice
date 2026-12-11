import AppKit
import CoreImage.CIFilterBuiltins
import SwiftUI

enum InfrastructureSection: String, CaseIterable, Identifiable {
    case computeAndModels = "Compute & Models"
    case remoteWorkers = "Remote GPU Workers"
    case queueAndDiagnostics = "Task Queue & Diagnostics"
    case apiAndMcp = "Developer API & MCP"

    var id: String { rawValue }
}

struct ServerApiView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var section: InfrastructureSection = .computeAndModels
    @State private var workerName: String = ""
    @State private var workerUrl: String = ""
    @State private var workerToken: String = ""
    @State private var workerPriority: Int = 1
    @State private var remoteTestText: String = "Testing Zalvik Voice remote GPU synthesis node."
    @State private var modelToDelete: DiscoveredModelInfo?

    private var activeUrl: String {
        app.workerStatus.server.lanUrl ?? app.workerStatus.server.localUrl
    }

    private var mcpJsonSnippet: String {
        let mcpPath = app.worker.resolvedWorkerPath.map {
            URL(fileURLWithPath: $0).deletingLastPathComponent().appendingPathComponent("mcp_server.py").path
        } ?? "/Applications/Zalvik Voice.app/Contents/Resources/backend/mcp_server.py"
        let pyPath = app.worker.resolvedPythonPath ?? "python3"
        return """
        {
          "mcpServers": {
            "zalvik-voice": {
              "command": "\(pyPath)",
              "args": ["\(mcpPath)"],
              "env": {
                "ZALVIK_VOICE_URL": "\(activeUrl)"
              }
            }
          }
        }
        """
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZalvikTokens.spacingLG) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Infrastructure, Compute, Remote Workers & Developer API")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("Monitor local hardware, manage offline model caches, orchestrate remote GPU worker nodes, inspect task queues & logs, or run the HTTP + MCP APIs.")
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer()
                    Button {
                        Task { await app.refreshInfrastructure() }
                    } label: {
                        Label("Refresh Telemetry", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered).controlSize(.small)
                    .disabled(!app.workerReady)
                }

                Picker("Infrastructure Section", selection: $section) {
                    ForEach(InfrastructureSection.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                switch section {
                case .computeAndModels:
                    computeAndModelsView
                case .remoteWorkers:
                    remoteWorkersView
                case .queueAndDiagnostics:
                    queueAndDiagnosticsView
                case .apiAndMcp:
                    apiAndMcpView
                }

                if let err = app.studioError {
                    Text(err).font(.caption).foregroundStyle(theme.error)
                } else if let banner = app.statusBanner {
                    Text(banner).font(.caption).foregroundStyle(theme.accent)
                }
            }
            .padding(20)
        }
        .background(theme.canvas)
        .onAppear {
            Task { await app.refreshInfrastructure() }
        }
        .alert("Delete Cached Model Weights?", isPresented: Binding(
            get: { modelToDelete != nil },
            set: { if !$0 { modelToDelete = nil } }
        )) {
            Button("Delete Cache", role: .destructive) {
                if let m = modelToDelete {
                    Task { await app.deleteCachedModel(repoId: m.repoId) }
                }
                modelToDelete = nil
            }
            Button("Cancel", role: .cancel) { modelToDelete = nil }
        } message: {
            Text("Removes \(modelToDelete?.repoId ?? "") from local HuggingFace cache to reclaim ~\(Int(modelToDelete?.sizeMb ?? 0)) MB. You can re-download anytime.")
        }
    }

    private var computeAndModelsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Hardware & Compute Devices
            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Compute Devices & Hardware Monitoring").font(.headline).foregroundStyle(theme.textPrimary)
                        Spacer()
                        HStack(spacing: 8) {
                            Button("Load MLX Model") { Task { await app.loadModelNow() } }
                                .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small)
                                .disabled(!app.workerReady || app.workerStatus.ttsLoaded || app.isGenerating)
                            Button("Unload RAM") { Task { await app.unloadModelNow() } }
                                .buttonStyle(.bordered).controlSize(.small)
                                .disabled(!app.workerReady || (!app.workerStatus.ttsLoaded && !app.workerStatus.kittenLoaded) || app.isGenerating)
                        }
                    }

                    HStack(spacing: 12) {
                        statCard("Active Backend", app.diagnosticsReport?.hardware.activeDevice ?? "Apple Silicon MLX")
                        statCard("System RAM", String(format: "%.0f GB Total · %.0f MB RSS", app.diagnosticsReport?.hardware.systemRamGb ?? 0, app.workerStatus.rssMb))
                        statCard("MLX GPU Memory", String(format: "%.0f MB Active · %.0f MB Peak", app.workerStatus.mlxActiveMb, app.workerStatus.mlxPeakMb))
                        statCard("Local Disk Free", String(format: "%.1f GB", app.workerStatus.freeDiskGb))
                    }
                }
                .padding(14)
            }

            // Local Model Manager
            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Model Manager").font(.headline).foregroundStyle(theme.textPrimary)
                        Spacer()
                        Button("Setup Tier Installer") { app.showSetupWizard = true }
                            .buttonStyle(.bordered).controlSize(.small)
                    }

                    if let models = app.discovery?.allModels {
                        ForEach(models) { m in
                            Divider().overlay(theme.border)
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 8) {
                                        Text(m.name).font(.subheadline.weight(.medium))
                                        Text(m.license).font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(theme.surfaceElevated).clipShape(Capsule()).foregroundStyle(theme.textSecondary)
                                        Text(m.ready ? "Installed" : "Not Downloaded")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(m.ready ? theme.success : theme.textMuted)
                                    }
                                    Text(m.repoId).font(.caption2.monospaced()).foregroundStyle(theme.textSecondary)
                                }
                                Spacer()
                                Text(String(format: "%.0f MB", m.ready ? m.sizeMb : m.expectedSizeMb))
                                    .font(.caption.monospacedDigit()).foregroundStyle(theme.textSecondary)
                                if m.ready {
                                    Button(role: .destructive) {
                                        modelToDelete = m
                                    } label: {
                                        Label("Delete Cache", systemImage: "trash")
                                    }
                                    .buttonStyle(.bordered).controlSize(.small)
                                } else {
                                    Button {
                                        Task { try? await app.downloadModel(repoId: m.repoId) }
                                    } label: {
                                        Text(app.downloadingRepoId == m.repoId ? "Downloading…" : "Download")
                                    }
                                    .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small)
                                    .disabled(!app.workerReady || app.downloadingRepoId != nil)
                                }
                            }
                        }
                    }
                }
                .padding(14)
            }
        }
    }

    private var remoteWorkersView: some View {
        VStack(alignment: .leading, spacing: 16) {
            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Register Remote GPU / LAN Compute Worker").font(.headline).foregroundStyle(theme.textPrimary)
                    Text("Run `python backend/worker_node.py --host 0.0.0.0 --port 8770 --token SECRET` on another Mac, Linux CUDA/ROCm server, Windows GPU machine, or Docker container.")
                        .font(.caption).foregroundStyle(theme.textSecondary).textSelection(.enabled)

                    HStack(spacing: 10) {
                        TextField("Name (e.g. RTX 4090 Linux)", text: $workerName).textFieldStyle(.roundedBorder)
                        TextField("http://192.168.1.50:8770", text: $workerUrl).textFieldStyle(.roundedBorder).font(.caption.monospaced())
                        SecureField("Bearer Token (optional)", text: $workerToken).textFieldStyle(.roundedBorder).frame(width: 170)
                        Button("Register & Probe") {
                            Task {
                                await app.registerRemoteWorker(name: workerName, url: workerUrl, authToken: workerToken, priority: workerPriority)
                                workerName = ""; workerUrl = ""; workerToken = ""
                            }
                        }
                        .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                        .disabled(!app.workerReady || workerUrl.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding(14)
            }

            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Registered Compute Workers (\(app.remoteWorkers.count))").font(.headline).foregroundStyle(theme.textPrimary)
                        Spacer()
                        Button("Probe All Workers") { Task { await app.probeRemoteWorkers() } }
                            .buttonStyle(.bordered).controlSize(.small)
                            .disabled(!app.workerReady || app.remoteWorkers.isEmpty)
                    }

                    if app.remoteWorkers.isEmpty {
                        Text("No remote GPU workers registered. All inference executes locally on this workstation.")
                            .font(.caption).foregroundStyle(theme.textSecondary).padding(.vertical, 8)
                    } else {
                        ForEach(app.remoteWorkers) { w in
                            Divider().overlay(theme.border)
                            HStack(spacing: 12) {
                                Circle().fill(w.status == "online" ? theme.success : theme.error).frame(width: 9, height: 9)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 8) {
                                        Text(w.name).font(.subheadline.weight(.semibold))
                                        Text(w.status.uppercased()).font(.caption2.weight(.bold))
                                            .foregroundStyle(w.status == "online" ? theme.success : theme.error)
                                        if let lat = w.lastLatencyMs {
                                            Text("\(Int(lat)) ms").font(.caption2.monospacedDigit()).foregroundStyle(theme.textSecondary)
                                        }
                                    }
                                    Text("\(w.url) · \(w.deviceSummary)")
                                        .font(.caption2.monospaced()).foregroundStyle(theme.textSecondary)
                                    if !w.lastError.isEmpty {
                                        Text(w.lastError).font(.caption2).foregroundStyle(theme.warning).lineLimit(1)
                                    }
                                }
                                Spacer()
                                Button("Test Synthesize") {
                                    Task { await app.dispatchRemoteSpeech(workerId: w.id, text: remoteTestText) }
                                }
                                .buttonStyle(.bordered).controlSize(.small)
                                .disabled(!app.workerReady || w.status != "online" || app.isGenerating)

                                Button(role: .destructive) {
                                    Task { await app.removeRemoteWorker(workerId: w.id) }
                                } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                            }
                        }
                    }
                }
                .padding(14)
            }
        }
    }

    private var queueAndDiagnosticsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Task Queue (\(app.backendTasks.count))").font(.headline).foregroundStyle(theme.textPrimary)
                    if app.backendTasks.isEmpty {
                        Text("No active or recent background jobs in this worker session.")
                            .font(.caption).foregroundStyle(theme.textSecondary)
                    } else {
                        ForEach(app.backendTasks.prefix(12)) { task in
                            HStack {
                                Text(task.op).font(.caption.monospaced().weight(.semibold))
                                Text(task.message).font(.caption).foregroundStyle(theme.textSecondary).lineLimit(1)
                                Spacer()
                                Text(task.status.uppercased()).font(.caption2.weight(.bold))
                                    .foregroundStyle(task.status == "completed" ? theme.success : (task.status == "failed" ? theme.error : theme.accent))
                            }
                            .padding(8).background(theme.inputBg).clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
                .padding(14)
            }

            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Environment Diagnostics & Packages").font(.headline).foregroundStyle(theme.textPrimary)
                    if let d = app.diagnosticsReport {
                        Text("Python: \(d.hardware.pythonVersion) (\(d.hardware.pythonExecutable))").font(.caption2.monospaced()).foregroundStyle(theme.textSecondary)
                        Text("FFmpeg: \(d.ffmpegPath ?? "Not Found")").font(.caption2.monospaced()).foregroundStyle(theme.textSecondary)
                        Text("HF Cache: \(d.hfHubDir)").font(.caption2.monospaced()).foregroundStyle(theme.textSecondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 8)], spacing: 8) {
                            ForEach(d.packages.sorted(by: { $0.key < $1.key }), id: \.key) { k, v in
                                HStack {
                                    Text(k).font(.caption2.weight(.semibold))
                                    Spacer()
                                    Text(v).font(.caption2.monospaced()).foregroundStyle(v == "missing" ? theme.error : theme.success)
                                }
                                .padding(6).background(theme.inputBg).clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    }
                }
                .padding(14)
            }

            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Backend Logs").font(.headline).foregroundStyle(theme.textPrimary)
                        Spacer()
                        Button("Refresh") { app.refreshLogs() }.buttonStyle(.bordered).controlSize(.mini)
                    }
                    ScrollView {
                        Text(app.backendLogs).font(.system(size: 11, design: .monospaced)).frame(maxWidth: .infinity, alignment: .leading).padding(8)
                    }
                    .frame(height: 150)
                    .background(theme.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .padding(14)
            }
        }
    }

    private var apiAndMcpView: some View {
        VStack(alignment: .leading, spacing: 16) {
            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Circle().fill(app.workerStatus.server.running ? theme.success : theme.textMuted).frame(width: 9, height: 9)
                                Text(app.workerStatus.server.running ? "Local Speech HTTP Server Running" : "Local HTTP Server Stopped")
                                    .font(.headline)
                            }
                            if app.workerStatus.server.running {
                                Text("Endpoint: \(activeUrl)")
                                    .font(.caption.monospaced()).foregroundStyle(theme.textSecondary).textSelection(.enabled)
                            }
                        }
                        Spacer()
                        Button(app.workerStatus.server.running ? "Stop Server" : "Start Server") {
                            Task { await app.toggleLocalServer(enable: !app.workerStatus.server.running) }
                        }
                        .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                        .disabled(!app.workerReady)
                    }

                    Divider().overlay(theme.border)

                    HStack(spacing: 14) {
                        HStack {
                            Text("Port:").font(.subheadline)
                            TextField("8765", value: $app.settings.serverPort, format: .number)
                                .textFieldStyle(.roundedBorder).frame(width: 80).font(.subheadline.monospacedDigit())
                        }
                        Toggle("Expose on Local Wi-Fi (0.0.0.0)", isOn: $app.settings.serverAllowLan)
                            .font(.subheadline)
                            .onChange(of: app.settings.serverAllowLan) { _, _ in app.persistSettings() }
                    }

                    HStack(spacing: 10) {
                        Text("Optional Bearer Token:").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                        SecureField("Leave empty for localhost trust or set secret for LAN", text: $app.settings.serverAuthToken)
                            .textFieldStyle(.roundedBorder).font(.caption.monospaced())
                            .onChange(of: app.settings.serverAuthToken) { _, _ in app.persistSettings() }
                    }

                    if app.workerStatus.server.running, let lan = app.workerStatus.server.lanUrl {
                        Divider().overlay(theme.border)
                        HStack(spacing: 16) {
                            if let qr = makeQRCode(from: lan) {
                                Image(nsImage: qr).interpolation(.none).resizable().frame(width: 112, height: 112).clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Pair iOS, Android, or LAN Browser Companion").font(.subheadline.weight(.semibold))
                                Text(lan).font(.caption.monospaced()).textSelection(.enabled)
                                HStack(spacing: 8) {
                                    Button("Copy LAN URL") {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(lan, forType: .string)
                                    }.buttonStyle(.bordered).controlSize(.small)
                                    Button("Open in Browser") {
                                        if let u = URL(string: lan) { NSWorkspace.shared.open(u) }
                                    }.buttonStyle(.bordered).controlSize(.small)
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("MCP Server & REST API Snippets").font(.headline)
                codeBlock(title: "MCP Config (Antigravity · Claude Desktop · Cursor)", code: mcpJsonSnippet)
                codeBlock(
                    title: "cURL — Text-to-Speech",
                    code: """
                    curl -X POST \(activeUrl)/v1/audio/speech \\
                      -H "Content-Type: application/json" \\
                      -d '{"model":"omnivoice-mlx","input":"Hello from Zalvik Voice","voice":"kitten:Jasper","fx_preset":"broadcast_warm","response_format":"wav"}' \\
                      --output speech.wav
                    """
                )
            }
        }
    }

    private func statCard(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2).foregroundStyle(theme.textSecondary)
            Text(value).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(theme.textPrimary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(theme.inputBg)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
    }

    private func codeBlock(title: String, code: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                }.buttonStyle(.bordered).controlSize(.mini)
            }
            Text(code)
                .font(.system(size: 11.5, design: .monospaced))
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.inputBg)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
        }
    }

    private func makeQRCode(from string: String) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 6, y: 6))
        let rep = NSCIImageRep(ciImage: scaled)
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        return img
    }
}
