import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum DubWorkspaceMode: String, CaseIterable, Identifiable {
    case single = "Single & Subtitle Timeline"
    case batch = "Batch Dubbing Queue"

    var id: String { rawValue }
}

struct TranscribeDubView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var mode: DubWorkspaceMode = .single
    @State private var mediaPath: String = ""
    @State private var transcriptText: String = ""
    @State private var segments: [SubtitleSegment] = []
    @State private var srtText: String = ""
    @State private var vttText: String = ""
    @State private var translatedText: String = ""
    @State private var srcLang: String = "English"
    @State private var tgtLang: String = "Hindi"
    @State private var dubProfileId: String = ""
    @State private var muxVideo: Bool = true
    @State private var keepBgMix: Bool = false
    @State private var bgVolume: Double = 0.18
    @State private var statusMsg: String?
    @State private var errorMsg: String?
    @State private var isTranslating: Bool = false
    @State private var isDropTargeted: Bool = false
    @State private var showRawSubs: Bool = false

    private var isVideoFile: Bool {
        ["mp4", "mov", "mkv"].contains(URL(fileURLWithPath: mediaPath).pathExtension.lowercased())
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Subtitles, Offline Translation & Batch Dubbing")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("Transcribe MP4/MOV/MKV/audio to interactive SRT/VTT segments, translate via NLLB-200, duck background audio, or queue batch dubs.")
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer()
                    Picker("Mode", selection: $mode) {
                        ForEach(DubWorkspaceMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 350)
                }

                if mode == .single {
                    singleWorkflowPane
                } else {
                    batchQueuePane
                }

                if let statusMsg { Text(statusMsg).font(.caption).foregroundStyle(.green) }
                if let errorMsg { Text(errorMsg).font(.caption).foregroundStyle(.red).textSelection(.enabled) }
            }
            .padding(20)
            .background(theme.canvas)

            Divider().overlay(theme.border)

            VStack(alignment: .leading, spacing: 14) {
                Text("Dubbing & Translation")
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Source Language").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Picker("Source", selection: $srcLang) {
                        ForEach(AppState.supportedLanguages.filter { $0 != "Auto-Detect" }, id: \.self) { Text($0).tag($0) }
                    }.labelsHidden()
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Target Language").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Picker("Target", selection: $tgtLang) {
                        ForEach(AppState.supportedLanguages.filter { $0 != "Auto-Detect" }, id: \.self) { Text($0).tag($0) }
                    }.labelsHidden()
                }

                if mode == .single {
                    Button { runTranslateOnly() } label: {
                        if isTranslating {
                            HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Translating…") }.frame(maxWidth: .infinity)
                        } else {
                            Label("Translate Offline (NLLB-200)", systemImage: "character.bubble").frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(!app.workerReady || isTranslating || transcriptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Divider().overlay(theme.border)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Dubbing Voice").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Picker("Dub Voice", selection: $dubProfileId) {
                        Text("Voice Design").tag("")
                        ForEach(app.profiles) { p in Text(p.name).tag(p.id) }
                    }.labelsHidden()
                }

                if isVideoFile || mode == .batch {
                    Toggle("Export Dubbed MP4 Video", isOn: $muxVideo).font(.caption)
                    Toggle("Keep Soft Original Audio Mix (Ducking)", isOn: $keepBgMix).font(.caption)
                    if keepBgMix {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text("Original Audio Volume").font(.caption2)
                                Spacer()
                                Text("\(Int(bgVolume * 100))%").font(.caption2.monospacedDigit())
                            }
                            Slider(value: $bgVolume, in: 0.05...0.5, step: 0.05)
                        }
                    }
                }

                Spacer()

                if mode == .single {
                    Button { runFullDub() } label: {
                        if app.isGenerating {
                            HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Dubbing…") }.frame(maxWidth: .infinity)
                        } else {
                            Label("Auto-Transcribe, Translate & Dub", systemImage: "captions.bubble.fill").frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .foregroundStyle(theme.accentForeground)
                    .controlSize(.large)
                    .disabled(!app.workerReady || app.isGenerating || mediaPath.isEmpty)
                } else {
                    Button { runBatchQueue() } label: {
                        Label(app.isGenerating ? "Running Batch Queue…" : "Run Batch Dub Queue", systemImage: "play.square.stack.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .foregroundStyle(theme.accentForeground)
                    .controlSize(.large)
                    .disabled(!app.workerReady || app.isGenerating || app.batchDubItems.isEmpty)
                }
            }
            .padding(18)
            .frame(width: 295)
            .background(theme.sidebarBg)
        }
    }

    @ViewBuilder
    private var singleWorkflowPane: some View {
        // Drag-drop or pick media
        VStack(spacing: 8) {
            if mediaPath.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "film.stack").font(.title2).foregroundStyle(theme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Drop MP4, MOV, MKV, WAV, MP3, or M4A here").font(.subheadline.weight(.medium))
                        Text("Full file transcription builds editable SRT/VTT timeline segments automatically.")
                            .font(.caption).foregroundStyle(theme.textSecondary)
                    }
                    Spacer()
                    Button("Choose Media…") { pickMedia() }
                        .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small)
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: isVideoFile ? "film" : "waveform").foregroundStyle(theme.accent)
                    Text(URL(fileURLWithPath: mediaPath).lastPathComponent).font(.subheadline.weight(.medium))
                    Spacer()
                    Button("Change") { pickMedia() }.buttonStyle(.bordered).controlSize(.small)
                    Button("Transcribe & Build Timeline") { runTranscribe() }
                        .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small)
                        .disabled(!app.workerReady || app.isTranscribing)
                }
            }
        }
        .padding(12)
        .background(isDropTargeted ? theme.accent.opacity(0.14) : theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isDropTargeted ? theme.accent : theme.border, lineWidth: 1))
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            guard let p = providers.first else { return false }
            p.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let d = item as? Data, let u = URL(dataRepresentation: d, relativeTo: nil) {
                    Task { @MainActor in mediaPath = u.path }
                }
            }
            return true
        }

        if !segments.isEmpty {
            HStack {
                Text("Subtitle Segments (\(segments.count))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                Button(showRawSubs ? "Show Timeline" : "Edit Raw Text") { showRawSubs.toggle() }
                    .buttonStyle(.bordered).controlSize(.mini)
                if !srtText.isEmpty {
                    Button("Export SRT") { saveSubtitle(content: rebuildSrt(), ext: "srt") }.buttonStyle(.bordered).controlSize(.mini)
                    Button("Export VTT") { saveSubtitle(content: vttText, ext: "vtt") }.buttonStyle(.bordered).controlSize(.mini)
                }
            }
        }

        if !segments.isEmpty && !showRawSubs {
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach($segments) { $seg in
                        ThemedSurfaceCard {
                            HStack(alignment: .top, spacing: 10) {
                                Text(String(format: "%.1fs–%.1fs", seg.start, seg.end))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(theme.accent)
                                    .frame(width: 82, alignment: .leading)
                                TextField("Original", text: $seg.text)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.caption)
                            }
                            .padding(8)
                        }
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Transcript").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Spacer()
                    if !srtText.isEmpty {
                        Button("Export SRT") { saveSubtitle(content: srtText, ext: "srt") }.buttonStyle(.bordered).controlSize(.mini)
                        Button("Export VTT") { saveSubtitle(content: vttText, ext: "vtt") }.buttonStyle(.bordered).controlSize(.mini)
                    }
                }
                TextEditor(text: $transcriptText)
                    .font(.system(size: 13.5))
                    .padding(8)
                    .scrollContentBackground(.hidden)
                    .background(theme.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Translated Output (\(tgtLang))").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Spacer()
                    Button("Send to Studio") {
                        app.scriptText = translatedText.isEmpty ? transcriptText : translatedText
                        app.selectedLanguage = translatedText.isEmpty ? srcLang : tgtLang
                        app.isDialogueMode = false
                        app.selectedTab = .studio
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(transcriptText.isEmpty && translatedText.isEmpty)
                }
                TextEditor(text: $translatedText)
                    .font(.system(size: 13.5))
                    .padding(8)
                    .scrollContentBackground(.hidden)
                    .background(theme.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
            }
        }
    }

    private var batchQueuePane: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Batch Dubbing Queue (\(app.batchDubItems.count) files)")
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer()
                Button("Add Files…") { pickBatchFiles() }.buttonStyle(.borderedProminent).controlSize(.small)
                Button("Clear") { app.batchDubItems.removeAll() }.buttonStyle(.bordered).controlSize(.small)
            }

            if app.batchDubItems.isEmpty {
                ThemedSurfaceCard {
                    Text("Add multiple MP4, MOV, WAV, or MP3 files to batch translate and dub sequentially in one queue (included free — no subscription required).")
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(32)
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(app.batchDubItems) { item in
                            ThemedSurfaceCard {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.fileName).font(.subheadline.weight(.medium))
                                        if let err = item.errorMessage {
                                            Text(err).font(.caption2).foregroundStyle(.red)
                                        } else if let out = item.outputVideoPath ?? item.outputWavPath {
                                            Text(URL(fileURLWithPath: out).lastPathComponent).font(.caption2).foregroundStyle(.green)
                                        }
                                    }
                                    Spacer()
                                    Text(item.status)
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 7).padding(.vertical, 3)
                                        .background(theme.inputBg)
                                        .clipShape(Capsule())
                                }
                                .padding(10)
                            }
                        }
                    }
                }
            }
        }
    }

    private func rebuildSrt() -> String {
        guard !segments.isEmpty else { return srtText }
        func ts(_ sec: Double) -> String {
            let ms = Int((sec * 1000.0).rounded())
            let h = ms / 3_600_000
            let m = (ms % 3_600_000) / 60_000
            let s = (ms % 60_000) / 1000
            let r = ms % 1000
            return String(format: "%02d:%02d:%02d,%03d", h, m, s, r)
        }
        return segments.enumerated().map { idx, seg in
            "\(idx + 1)\n\(ts(seg.start)) --> \(ts(seg.end))\n\(seg.text)\n"
        }.joined(separator: "\n")
    }

    private func pickMedia() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.audio, .movie, .mpeg4Movie, .quickTimeMovie, .wav, .mp3, .mpeg4Audio]
        if panel.runModal() == .OK, let url = panel.url {
            mediaPath = url.path; statusMsg = nil; errorMsg = nil
        }
    }

    private func pickBatchFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.audio, .movie, .mpeg4Movie, .quickTimeMovie, .wav, .mp3, .mpeg4Audio]
        if panel.runModal() == .OK {
            for u in panel.urls { app.batchDubItems.append(BatchDubItem(sourcePath: u.path)) }
        }
    }

    private func runTranscribe() {
        errorMsg = nil; statusMsg = nil
        Task {
            do {
                let res = try await app.transcribeReferenceAudio(audioPath: mediaPath, startS: nil, endS: nil, autoTrimLong: false, language: srcLang)
                transcriptText = res.text
                segments = res.segments ?? []
                srtText = res.srt ?? ""
                vttText = res.vtt ?? ""
                statusMsg = "Transcribed in \(String(format: "%.2fs", res.elapsedS)) using \(res.modelName)."
            } catch { errorMsg = error.localizedDescription }
        }
    }

    private func runTranslateOnly() {
        let src = segments.isEmpty ? transcriptText : segments.map(\.text).joined(separator: "\n")
        guard !src.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        isTranslating = true; errorMsg = nil
        Task {
            do {
                translatedText = try await app.translateOffline(text: src, srcLang: srcLang, tgtLang: tgtLang)
                statusMsg = "Translated offline via NLLB-200."
                isTranslating = false
            } catch {
                errorMsg = error.localizedDescription
                isTranslating = false
            }
        }
    }

    private func runFullDub() {
        errorMsg = nil; statusMsg = nil
        let prof = app.profiles.first { $0.id == dubProfileId }
        Task {
            do {
                let res = try await app.dubMedia(
                    sourcePath: mediaPath,
                    srcLang: srcLang,
                    tgtLang: tgtLang,
                    profile: prof,
                    instruct: prof == nil ? app.resolvedDesignInstruct : nil,
                    muxVideo: muxVideo,
                    keepBgMix: keepBgMix,
                    bgVolume: bgVolume
                )
                transcriptText = res.sourceText
                translatedText = res.translatedText
                statusMsg = res.videoPath.map { "Dubbed MP4 saved: \($0)" } ?? "Dubbed audio ready (\(String(format: "%.1fs", res.durationS)))."
            } catch { errorMsg = error.localizedDescription }
        }
    }

    private func runBatchQueue() {
        let prof = app.profiles.first { $0.id == dubProfileId }
        Task {
            for idx in app.batchDubItems.indices {
                app.batchDubItems[idx].status = "Processing…"
                do {
                    let res = try await app.dubMedia(
                        sourcePath: app.batchDubItems[idx].sourcePath,
                        srcLang: srcLang,
                        tgtLang: tgtLang,
                        profile: prof,
                        instruct: prof == nil ? app.resolvedDesignInstruct : nil,
                        muxVideo: muxVideo,
                        keepBgMix: keepBgMix,
                        bgVolume: bgVolume
                    )
                    app.batchDubItems[idx].outputWavPath = res.wavPath
                    app.batchDubItems[idx].outputVideoPath = res.videoPath
                    app.batchDubItems[idx].status = "Done"
                } catch {
                    app.batchDubItems[idx].errorMessage = error.localizedDescription
                    app.batchDubItems[idx].status = "Error"
                }
            }
            statusMsg = "Batch queue finished."
        }
    }

    private func saveSubtitle(content: String, ext: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "subtitles.\(ext)"
        if panel.runModal() == .OK, let url = panel.url {
            try? content.write(to: url, atomically: true, encoding: .utf8)
            statusMsg = "Exported \(url.lastPathComponent)"
        }
    }
}
