import AppKit
import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var searchQuery: String = ""
    @State private var filterCurrentProject: Bool = false

    private var filtered: [GenerationHistoryItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return app.history.filter { item in
            let projOk = !filterCurrentProject || (item.projectId ?? "default") == app.activeProject.id
            let textOk = q.isEmpty || item.text.lowercased().contains(q) || item.voiceName.lowercased().contains(q)
            return projOk && textOk
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Generation History (\(filtered.count))")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("Saved locally in \(app.effectiveOutputDirectory.path)")
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Toggle("\(app.activeProject.name) only", isOn: $filterCurrentProject)
                    .font(.caption)
                TextField("Search scripts or voices…", text: $searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 210)
                Button("Open Folder") { NSWorkspace.shared.open(app.effectiveOutputDirectory) }
                    .buttonStyle(.bordered).controlSize(.small)
            }

            if filtered.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "waveform.path.ecg").font(.system(size: 36)).foregroundStyle(theme.textMuted)
                    Text(app.history.isEmpty ? "No Generations Yet" : "No Matching Results").font(.headline)
                    Text("Generate voice-overs in Studio to replay or export WAV, MP3, and M4A files here.")
                        .font(.subheadline).foregroundStyle(theme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(filtered) { item in historyRow(item) }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(20)
        .background(theme.canvas)
    }

    private func historyRow(_ item: GenerationHistoryItem) -> some View {
        let exists = FileManager.default.fileExists(atPath: item.wavPath)
        return ThemedSurfaceCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(item.voiceName).font(.subheadline.weight(.semibold)).foregroundStyle(theme.textPrimary)
                    Text(item.modeLabel)
                        .font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(theme.accent.opacity(0.16)).foregroundStyle(theme.accent).clipShape(Capsule())
                    Text(item.language).font(.caption2).foregroundStyle(theme.textSecondary)
                    Spacer()
                    Text(item.createdAt, style: .relative).font(.caption).foregroundStyle(theme.textSecondary)
                    Text("· \(String(format: "%.1fs", item.durationSeconds))").font(.caption.monospacedDigit()).foregroundStyle(theme.textSecondary)
                    Text("(\(String(format: "%.2fs", item.generationTimeSeconds)) · \(String(format: "%.1f×", item.rtf)))")
                        .font(.caption.monospacedDigit()).foregroundStyle(theme.textMuted)
                }
                Text(item.text).font(.body).foregroundStyle(theme.textPrimary).lineLimit(3).textSelection(.enabled)
                HStack(spacing: 8) {
                    Button { app.playHistoryItem(item) } label: { Label("Play", systemImage: "play.fill") }
                        .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small).disabled(!exists)
                    Button("Load in Studio") {
                        app.scriptText = item.text
                        app.isDialogueMode = false
                        app.selectedTab = .studio
                    }.buttonStyle(.bordered).controlSize(.small)
                    Button("WAV") { app.exportWavWithPanel(sourceWavPath: item.wavPath, suggestedName: "zalvik-\(item.id).wav") }
                        .buttonStyle(.bordered).controlSize(.small).disabled(!exists)
                    Button("MP3") { app.exportCompressedWithPanel(sourceWavPath: item.wavPath, format: "mp3", suggestedName: "zalvik-\(item.id).mp3") }
                        .buttonStyle(.bordered).controlSize(.small).disabled(!exists || app.isExporting)
                    Button("M4A") { app.exportCompressedWithPanel(sourceWavPath: item.wavPath, format: "m4a", suggestedName: "zalvik-\(item.id).m4a") }
                        .buttonStyle(.bordered).controlSize(.small).disabled(!exists || app.isExporting)
                    Button { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.wavPath)]) } label: {
                        Image(systemName: "folder")
                    }.buttonStyle(.bordered).controlSize(.small).disabled(!exists)
                    Spacer()
                    Button(role: .destructive) { app.deleteHistoryItem(item) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless).foregroundStyle(theme.textMuted)
                }
            }
            .padding(12)
        }
    }
}
