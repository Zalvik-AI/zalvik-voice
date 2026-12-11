import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum AudioLabTab: String, CaseIterable, Identifiable {
    case denoise = "Noise Removal"
    case stems = "Vocal Separation"
    case edit = "Audio Clip Editor"
    case master = "Mastering & Pitch"
    case timeline = "Timeline Editor"

    var id: String { rawValue }
}

struct ToolsView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var activeTab: AudioLabTab = .denoise
    @State private var selectedAudioPath: String = ""

    // Denoise params
    @State private var noiseFloorDb: Double = -26.0
    @State private var denoiseHpHz: Int = 85

    // Clip Editor params
    @State private var useTrim: Bool = false
    @State private var trimStartS: Double = 0.0
    @State private var trimEndS: Double = 10.0
    @State private var clipGainDb: Double = 0.0
    @State private var fadeInMs: Int = 15
    @State private var fadeOutMs: Int = 30
    @State private var editSpeed: Double = 1.0
    @State private var reverseClip: Bool = false

    // Mastering FX + Acoustic Profiler
    @State private var fxPreset: StudioFxPreset = .broadcastWarm
    @State private var highpassHz: Int = 80
    @State private var warmthDb: Double = 2.5
    @State private var clarityDb: Double = 2.0
    @State private var pitchSemitones: Double = 0.0
    @State private var tempo: Double = 1.0
    @State private var trimSilence: Bool = true
    @State private var isProcessingFx: Bool = false
    @State private var fxStatus: String?
    @State private var analysisReport: VoiceAnalysisReport?
    @State private var isAnalyzing: Bool = false

    // Timeline Master
    @State private var timelineMasterAudio: Bool = true

    private var effectiveSourcePath: String {
        if !selectedAudioPath.isEmpty { return selectedAudioPath }
        if !app.audioLabSourcePath.isEmpty { return app.audioLabSourcePath }
        return app.player.currentTrack?.wavPath ?? ""
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZalvikTokens.spacingLG) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Audio Editing, Stems, Mastering & Timeline")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("Clean background noise, split vocals & accompaniment, trim/fade clips with undo/redo, master FX, or mix tracks on a multi-clip timeline.")
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer()

                    HStack(spacing: 6) {
                        Button {
                            app.undoAudioLabEdit()
                            if let res = app.audioLabResultPath { selectedAudioPath = res }
                        } label: {
                            Label("Undo", systemImage: "arrow.uturn.backward")
                        }
                        .buttonStyle(.bordered).controlSize(.small)
                        .disabled(app.audioLabUndoStack.isEmpty)

                        Button {
                            app.redoAudioLabEdit()
                            if let res = app.audioLabResultPath { selectedAudioPath = res }
                        } label: {
                            Label("Redo", systemImage: "arrow.uturn.forward")
                        }
                        .buttonStyle(.bordered).controlSize(.small)
                        .disabled(app.audioLabRedoStack.isEmpty)
                    }
                }

                // Active Source Selector
                ThemedSurfaceCard {
                    HStack(spacing: 12) {
                        Image(systemName: "waveform").font(.title2).foregroundStyle(theme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(effectiveSourcePath.isEmpty ? "No audio selected" : URL(fileURLWithPath: effectiveSourcePath).lastPathComponent)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(theme.textPrimary)
                            Text(effectiveSourcePath.isEmpty ? "Pick a file, drag audio here, or pull the active Player track." : effectiveSourcePath)
                                .font(.caption2.monospaced())
                                .foregroundStyle(theme.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        if let current = app.player.currentTrack {
                            Button("Load Player Track") {
                                selectedAudioPath = current.wavPath
                                app.audioLabSourcePath = current.wavPath
                            }
                            .buttonStyle(.bordered).controlSize(.small)
                        }
                        Button("Choose Audio/Video…") { pickSource() }
                            .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small)
                    }
                    .padding(14)
                }

                // Tool Selector Bar
                Picker("Audio Tool", selection: $activeTab) {
                    ForEach(AudioLabTab.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                switch activeTab {
                case .denoise: denoisePanel
                case .stems: stemsPanel
                case .edit: clipEditorPanel
                case .master: masterAndProfilerPanel
                case .timeline: timelinePanel
                }

                if let err = app.studioError {
                    Text(err).font(.caption).foregroundStyle(theme.error)
                } else if let banner = app.statusBanner {
                    Text(banner).font(.caption).foregroundStyle(theme.accent)
                }

                // Watch Folder Automation
                watchFolderSection
            }
            .padding(20)
        }
        .background(theme.canvas)
    }

    private var denoisePanel: some View {
        ThemedSurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Spectral Background Noise Removal").font(.headline).foregroundStyle(theme.textPrimary)
                Text("Runs FFmpeg FFT spectral noise gate (afftdn) + subsonic high-pass filter + loudness normalization.")
                    .font(.caption).foregroundStyle(theme.textSecondary)

                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text("Noise Floor Attenuation"); Spacer(); Text(String(format: "%.0f dB", noiseFloorDb)).monospacedDigit() }.font(.caption)
                    Slider(value: $noiseFloorDb, in: -45 ... -12, step: 2)
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text("Sub-Bass Rumble High-Pass"); Spacer(); Text("\(denoiseHpHz) Hz").monospacedDigit() }.font(.caption)
                    Slider(value: Binding(get: { Double(denoiseHpHz) }, set: { denoiseHpHz = Int($0.rounded()) }), in: 20...180, step: 5)
                }

                Button {
                    let src = effectiveSourcePath
                    Task { await app.runNoiseRemoval(sourcePath: src, noiseFloorDb: noiseFloorDb, highpassHz: denoiseHpHz) }
                } label: {
                    Label(app.isGenerating ? "Cleaning Audio…" : "Remove Noise & Audition", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                .disabled(!app.workerReady || effectiveSourcePath.isEmpty || app.isGenerating)
            }
            .padding(16)
        }
    }

    private var stemsPanel: some View {
        ThemedSurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Vocal & Accompaniment Stem Separation").font(.headline).foregroundStyle(theme.textPrimary)
                Text("Isolates foreground speech/vocals from music/ambience stems locally using harmonic-percussive STFT masking.")
                    .font(.caption).foregroundStyle(theme.textSecondary)

                Button {
                    let src = effectiveSourcePath
                    Task { await app.runStemSeparation(sourcePath: src) }
                } label: {
                    Label(app.isGenerating ? "Separating Stems…" : "Separate Vocals & Music Stems", systemImage: "square.split.2x1")
                }
                .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                .disabled(!app.workerReady || effectiveSourcePath.isEmpty || app.isGenerating)

                if let vocal = app.audioLabVocalPath, let music = app.audioLabMusicPath {
                    Divider().overlay(theme.border)
                    HStack(spacing: 12) {
                        Button("Play Vocals Stem") {
                            app.player.loadAndPlay(track: AudioTrack(title: "Vocals Stem", subtitle: URL(fileURLWithPath: vocal).lastPathComponent, url: URL(fileURLWithPath: vocal), wavPath: vocal), autoPlay: true)
                        }.buttonStyle(.bordered).controlSize(.small)
                        Button("Export Vocals WAV") { app.exportWavWithPanel(sourceWavPath: vocal, suggestedName: "vocals.wav") }.buttonStyle(.bordered).controlSize(.small)

                        Button("Play Music/BG Stem") {
                            app.player.loadAndPlay(track: AudioTrack(title: "Accompaniment Stem", subtitle: URL(fileURLWithPath: music).lastPathComponent, url: URL(fileURLWithPath: music), wavPath: music), autoPlay: true)
                        }.buttonStyle(.bordered).controlSize(.small)
                        Button("Export Music WAV") { app.exportWavWithPanel(sourceWavPath: music, suggestedName: "accompaniment.wav") }.buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }
            .padding(16)
        }
    }

    private var clipEditorPanel: some View {
        ThemedSurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Non-Destructive Audio Clip Editor").font(.headline).foregroundStyle(theme.textPrimary)
                Toggle("Trim Clip Window (seconds)", isOn: $useTrim).font(.subheadline)
                if useTrim {
                    HStack(spacing: 14) {
                        HStack { Text("Start (s):"); TextField("0.0", value: $trimStartS, format: .number).textFieldStyle(.roundedBorder).frame(width: 75) }
                        HStack { Text("End (s):"); TextField("10.0", value: $trimEndS, format: .number).textFieldStyle(.roundedBorder).frame(width: 75) }
                    }.font(.caption)
                }
                HStack { Text("Gain Adjustment"); Spacer(); Text(String(format: "%+.1f dB", clipGainDb)).monospacedDigit() }.font(.caption)
                Slider(value: $clipGainDb, in: -12...12, step: 0.5)

                HStack { Text("Speed"); Spacer(); Text(String(format: "%.2fx", editSpeed)).monospacedDigit() }.font(.caption)
                Slider(value: $editSpeed, in: 0.6...1.8, step: 0.05)

                HStack(spacing: 16) {
                    HStack { Text("Fade In (ms):"); TextField("15", value: $fadeInMs, format: .number).textFieldStyle(.roundedBorder).frame(width: 70) }
                    HStack { Text("Fade Out (ms):"); TextField("30", value: $fadeOutMs, format: .number).textFieldStyle(.roundedBorder).frame(width: 70) }
                    Toggle("Reverse", isOn: $reverseClip)
                }.font(.caption)

                HStack(spacing: 10) {
                    Button {
                        let src = effectiveSourcePath
                        Task {
                            await app.runEditAudio(
                                sourcePath: src,
                                trimStartS: useTrim ? trimStartS : nil,
                                trimEndS: useTrim ? trimEndS : nil,
                                gainDb: clipGainDb,
                                fadeInMs: fadeInMs,
                                fadeOutMs: fadeOutMs,
                                speed: editSpeed,
                                reverse: reverseClip
                            )
                        }
                    } label: {
                        Label(app.isGenerating ? "Rendering Edit…" : "Render Clip Edit", systemImage: "scissors")
                    }
                    .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                    .disabled(!app.workerReady || effectiveSourcePath.isEmpty || app.isGenerating)

                    if let out = app.audioLabResultPath {
                        Button("Send Result to Timeline") {
                            app.timelineClips.append(TimelineClipItem(title: URL(fileURLWithPath: out).lastPathComponent, wavPath: out, startS: 0.0, gainDb: 0.0))
                            activeTab = .timeline
                        }.buttonStyle(.bordered)
                    }
                }
            }
            .padding(16)
        }
    }

    private var masterAndProfilerPanel: some View {
        HStack(alignment: .top, spacing: 16) {
            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Mastering FX, EQ & Pitch Shifter").font(.headline).foregroundStyle(theme.textPrimary)
                    Picker("Preset", selection: $fxPreset) {
                        ForEach(StudioFxPreset.allCases) { p in Text(p.label).tag(p) }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text("High-Pass Filter"); Spacer(); Text("\(highpassHz) Hz").monospacedDigit() }.font(.caption)
                        Slider(value: Binding(get: { Double(highpassHz) }, set: { highpassHz = Int($0.rounded()) }), in: 0...250, step: 10)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text("Warmth (180 Hz)"); Spacer(); Text(String(format: "%+.1f dB", warmthDb)).monospacedDigit() }.font(.caption)
                        Slider(value: $warmthDb, in: -4...6, step: 0.5)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text("Air Clarity (3.8 kHz)"); Spacer(); Text(String(format: "%+.1f dB", clarityDb)).monospacedDigit() }.font(.caption)
                        Slider(value: $clarityDb, in: -4...6, step: 0.5)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text("Pitch Shift"); Spacer(); Text(String(format: "%+.1f st", pitchSemitones)).monospacedDigit() }.font(.caption)
                        Slider(value: $pitchSemitones, in: -6...6, step: 0.5)
                    }
                    Toggle("Auto-Trim Silence + Smooth Fades", isOn: $trimSilence).font(.caption)
                    Button {
                        runFxProcess()
                    } label: {
                        Label(isProcessingFx ? "Processing…" : "Apply Mastering Chain", systemImage: "wand.and.stars").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                    .disabled(!app.workerReady || effectiveSourcePath.isEmpty || isProcessingFx)
                    if let fxStatus { Text(fxStatus).font(.caption).foregroundStyle(theme.accent) }
                }
                .padding(16)
            }

            ThemedSurfaceCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Acoustic Voice Profiler").font(.headline).foregroundStyle(theme.textPrimary)
                    Text("Measure fundamental pitch (F0 Hz), loudness RMS, peak dB, and generate Voice Design tags.")
                        .font(.caption).foregroundStyle(theme.textSecondary)
                    Button { runAnalyze() } label: {
                        Label(isAnalyzing ? "Analyzing…" : "Analyze Selected Audio", systemImage: "waveform.path.ecg").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                    .disabled(!app.workerReady || effectiveSourcePath.isEmpty || isAnalyzing)

                    if let rep = analysisReport {
                        VStack(alignment: .leading, spacing: 6) {
                            metricRow("Duration", String(format: "%.2fs @ %d Hz", rep.durationS, rep.sampleRate))
                            metricRow("Fundamental Pitch", String(format: "%.1f Hz (%@)", rep.estimatedF0Hz, rep.pitchLabel))
                            metricRow("Loudness / Peak", String(format: "%.1f dB RMS · %.1f dB", rep.rmsDb, rep.peakDb))
                            metricRow("Tone Character", rep.toneDescriptor.capitalized)
                            Button("Apply Acoustic Match to Voice Design") {
                                app.engineChoice = .omnivoiceDesign
                                app.applyDesignInstruct(rep.suggestedInstruct)
                                app.isDialogueMode = false
                                app.selectedTab = .studio
                            }
                            .buttonStyle(.bordered).controlSize(.small).padding(.top, 4)
                        }
                        .padding(10).background(theme.inputBg).clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
                .padding(16)
            }
        }
    }

    private var timelinePanel: some View {
        ThemedSurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Multi-Track Audio Timeline (\(app.timelineClips.count) clips)")
                        .font(.headline).foregroundStyle(theme.textPrimary)
                    Spacer()
                    Button("+ Add Audio File") { addFileToTimeline() }.buttonStyle(.bordered).controlSize(.small)
                    if !effectiveSourcePath.isEmpty {
                        Button("+ Add Selected Clip") {
                            let nextStart = app.timelineClips.last.map { $0.startS + 0.5 } ?? 0.0
                            app.timelineClips.append(
                                TimelineClipItem(title: URL(fileURLWithPath: effectiveSourcePath).lastPathComponent, wavPath: effectiveSourcePath, startS: nextStart, gainDb: 0.0)
                            )
                        }.buttonStyle(.bordered).controlSize(.small)
                    }
                }

                if app.timelineClips.isEmpty {
                    Text("No clips on timeline yet. Add takes from Library or pick local WAV/MP3 files above.")
                        .font(.caption).foregroundStyle(theme.textSecondary).padding(.vertical, 12)
                } else {
                    ForEach($app.timelineClips) { $clip in
                        HStack(spacing: 12) {
                            Text(clip.title).font(.caption.weight(.semibold)).frame(width: 150, alignment: .leading).lineLimit(1)
                            HStack(spacing: 4) {
                                Text("Offset (s):").font(.caption2).foregroundStyle(theme.textSecondary)
                                TextField("0.0", value: $clip.startS, format: .number).textFieldStyle(.roundedBorder).frame(width: 64)
                            }
                            HStack(spacing: 4) {
                                Text("Gain (dB):").font(.caption2).foregroundStyle(theme.textSecondary)
                                Slider(value: $clip.gainDb, in: -18...12, step: 0.5).frame(width: 110)
                                Text(String(format: "%+.1f", clip.gainDb)).font(.caption2.monospacedDigit()).frame(width: 40)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                app.timelineClips.removeAll { $0.id == clip.id }
                            } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                        }
                        .padding(8)
                        .background(theme.inputBg)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    HStack {
                        Toggle("Normalize Broadcast Master Mix", isOn: $timelineMasterAudio).font(.caption)
                        Spacer()
                        Button {
                            Task { await app.runMixTimeline(masterAudio: timelineMasterAudio) }
                        } label: {
                            Label(app.isGenerating ? "Mixing…" : "Mix & Render Master WAV", systemImage: "waveform.path")
                        }
                        .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                        .disabled(!app.workerReady || app.isGenerating)
                    }
                }
            }
            .padding(16)
        }
    }

    private var watchFolderSection: some View {
        ThemedSurfaceCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Automated Local Watch Folder").font(.headline).foregroundStyle(theme.textPrimary)
                        Text("Drop .txt scripts to auto-synthesize .wav or drop .wav/.mp4 to auto-transcribe .txt + .srt into /output.")
                            .font(.caption).foregroundStyle(theme.textSecondary)
                    }
                    Spacer()
                    Toggle("Active", isOn: $app.settings.watchFolderEnabled)
                        .toggleStyle(.switch)
                        .onChange(of: app.settings.watchFolderEnabled) { _, _ in
                            app.persistSettings(); app.configureWatchFolderTimer()
                        }
                }
                HStack {
                    Text(app.settings.watchFolderPath.isEmpty ? "No folder chosen" : app.settings.watchFolderPath)
                        .font(.caption.monospaced()).foregroundStyle(theme.textSecondary).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Choose Watch Folder…") { app.chooseWatchFolder() }.buttonStyle(.bordered).controlSize(.small)
                }
            }
            .padding(14)
        }
    }

    private func metricRow(_ label: String, _ val: String) -> some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(theme.textSecondary)
            Spacer()
            Text(val).font(.caption.monospacedDigit().weight(.medium)).foregroundStyle(theme.textPrimary)
        }
    }

    private func pickSource() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.audio, .wav, .mp3, .mpeg4Audio, .movie]
        if panel.runModal() == .OK, let u = panel.url {
            selectedAudioPath = u.path
            app.audioLabSourcePath = u.path
        }
    }

    private func addFileToTimeline() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.audio, .wav, .mp3, .mpeg4Audio]
        if panel.runModal() == .OK {
            for u in panel.urls {
                let nextStart = app.timelineClips.last.map { $0.startS + 0.5 } ?? 0.0
                app.timelineClips.append(TimelineClipItem(title: u.lastPathComponent, wavPath: u.path, startS: nextStart, gainDb: 0.0))
            }
        }
    }

    private func runFxProcess() {
        let src = effectiveSourcePath
        guard !src.isEmpty else { return }
        isProcessingFx = true; fxStatus = nil
        Task {
            do {
                let res = try await app.applyAudioFx(
                    sourcePath: src, preset: fxPreset, highpassHz: highpassHz, warmthDb: warmthDb,
                    clarityDb: clarityDb, pitchSemitones: pitchSemitones, tempo: tempo, trimSilence: trimSilence
                )
                fxStatus = String(format: "Processed %.1fs · RMS %.1f dB · Peak %.1f dB", res.durationS, res.rmsDb, res.peakDb)
            } catch {
                fxStatus = error.localizedDescription
            }
            isProcessingFx = false
        }
    }

    private func runAnalyze() {
        let src = effectiveSourcePath
        guard !src.isEmpty else { return }
        isAnalyzing = true
        Task {
            analysisReport = try? await app.analyzeVoiceFile(path: src, includeTranscript: true)
            isAnalyzing = false
        }
    }
}
