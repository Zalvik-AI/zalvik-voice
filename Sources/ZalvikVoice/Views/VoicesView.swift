import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

enum CloneInputMode: String, CaseIterable, Identifiable {
    case upload = "Upload File"
    case record = "Record Mic"

    var id: String { rawValue }
}

struct VoicesView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var searchQuery: String = ""
    @State private var inputMode: CloneInputMode = .upload
    @State private var useGuidedPrompt: Bool = true
    @State private var promptIndex: Int = 0

    @State private var name: String = ""
    @State private var language: String = "English"
    @State private var selectedAudioPath: String = ""
    @State private var selectedAudioDuration: Double = 0
    @State private var refText: String = ""
    @State private var useTrimRange: Bool = false
    @State private var clipStartText: String = "0.0"
    @State private var clipEndText: String = "12.0"
    @State private var authorizedConsent: Bool = false
    @State private var notes: String = ""

    @State private var analysisReport: VoiceAnalysisReport?
    @State private var refScoreSummary: (score: Int, grade: String, snr: Double, recommendation: String)?
    @State private var isAnalyzing: Bool = false
    @State private var localError: String?
    @State private var localSuccess: String?
    @State private var profileToDelete: VoiceProfile?
    @State private var isDropTargeted: Bool = false

    private static let guidedPrompts: [(label: String, lang: String, text: String)] = [
        ("Studio Intro (EN · ~9s)", "English", "Hello, this is my private voice inside Zalvik Voice. I am speaking clearly at a natural pace so every tone, breath, and cadence is captured locally."),
        ("Narration Sample (EN · ~9s)", "English", "Across shifting horizons, precision and clarity turn complex technical ideas into engaging stories that connect with listeners around the world."),
        ("Hindi Calibration (HI · ~8s)", "Hindi", "नमस्ते, यह मेरी अपनी लोकल वॉइस रिकॉर्डिंग है। इसे पूरी तरह से मेरे कंप्यूटर पर सुरक्षित रखा जा रहा है।"),
        ("Hinglish Calibration (EN+HI · ~8s)", "Hinglish", "Hello dosto, yeh mera local Zalvik Voice clone test hai — जहां English aur Hindi दोनों एक साथ natural sound करते हैं."),
    ]

    private var filteredProfiles: [VoiceProfile] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return app.profiles }
        return app.profiles.filter {
            $0.name.lowercased().contains(q) || $0.language.lowercased().contains(q) || $0.refText.lowercased().contains(q)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Voice Library (\(app.profiles.count))")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("Pre-encoded voice clone embeddings stay 100% local in Application Support.")
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer()

                    TextField("Filter saved voices…", text: $searchQuery)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 190)

                    if app.demoVoiceAvailable && !app.profiles.contains(where: { $0.name == "Demo Voice" }) {
                        Button("Import Demo Voice") {
                            Task {
                                localError = nil
                                do {
                                    try await app.importBuiltInDemoVoice()
                                    localSuccess = "Demo Voice added and ready."
                                } catch { localError = error.localizedDescription }
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(!app.workerReady || app.isSavingProfile)
                    }

                    Button {
                        app.importVoiceProfileBundle()
                    } label: {
                        Label("Import .zalvikvoice", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!app.workerReady)
                }

                if filteredProfiles.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "person.wave.2").font(.system(size: 38)).foregroundStyle(theme.textMuted)
                        Text(app.profiles.isEmpty ? "No Saved Voice Profiles" : "No Matching Voices").font(.headline)
                        Text("Upload audio/video (with automatic >18s smart trimming), record your mic, or pick a ready-made persona in Voice Gallery.")
                            .font(.subheadline)
                            .foregroundStyle(theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 360)
                        Button("Browse Voice Gallery") { app.selectedTab = .gallery }
                            .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(filteredProfiles) { profile in profileCard(profile) }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .padding(20)
            .background(theme.canvas)

            Divider().overlay(theme.border)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Clone New Voice").font(.headline).foregroundStyle(theme.textPrimary)

                    Picker("Input Source", selection: $inputMode) {
                        ForEach(CloneInputMode.allCases) { m in Text(m.rawValue).tag(m) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    if inputMode == .upload { uploadDropZone } else { micRecorderPanel }

                    if !selectedAudioPath.isEmpty {
                        HStack(spacing: 8) {
                            Button {
                                runAnalyzeVoice()
                            } label: {
                                if isAnalyzing {
                                    HStack(spacing: 6) { ProgressView().controlSize(.mini); Text("Analyzing Acoustics…") }
                                } else {
                                    Label("Analyze Pitch & Tone", systemImage: "waveform.path.ecg")
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(!app.workerReady || isAnalyzing)

                            Button {
                                runScoreReference()
                            } label: {
                                Label("Check Clone QC", systemImage: "checkmark.shield")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(!app.workerReady || isAnalyzing)
                            Spacer()
                        }

                        if let qs = refScoreSummary {
                            HStack(spacing: 8) {
                                Text("Reference QC: \(qs.score)/100 · \(qs.grade)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(qs.score >= 80 ? theme.success : (qs.score >= 55 ? theme.accent : theme.warning))
                                Text("SNR \(qs.snr, specifier: "%.1f") dB")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(theme.textSecondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background((qs.score >= 80 ? theme.success : theme.accent).opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }

                        if let rep = analysisReport {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Acoustic Profile: \(rep.estimatedF0Hz, specifier: "%.0f") Hz (\(rep.pitchLabel)) · \(rep.toneDescriptor)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(theme.accent)
                                Text("RMS \(rep.rmsDb, specifier: "%.1f") dB · Peak \(rep.peakDb, specifier: "%.1f") dB · Active speech \(Int(rep.speechActivity * 100))%")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(theme.textSecondary)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(theme.accent.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }

                    if selectedAudioDuration > 18.0 && !useTrimRange {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "scissors").foregroundStyle(theme.accent)
                            Text("Auto-trim enabled: clip is \(String(format: "%.1fs", selectedAudioDuration)). Saving or Auto-Transcribing isolates the cleanest 3–15s speech segment.")
                                .font(.caption)
                                .foregroundStyle(theme.textSecondary)
                        }
                        .padding(10)
                        .background(theme.accent.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Profile Name").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                        TextField("e.g. Studio Narrator", text: $name).textFieldStyle(.roundedBorder)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Primary Language").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                        Picker("Language", selection: $language) {
                            ForEach(AppState.supportedLanguages.filter { $0 != "Auto-Detect" }, id: \.self) { lang in Text(lang).tag(lang) }
                        }
                        .labelsHidden()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Toggle("Specify Clip Start / End (seconds)", isOn: $useTrimRange).font(.caption)
                        if useTrimRange {
                            HStack(spacing: 10) {
                                HStack(spacing: 4) {
                                    Text("Start:").font(.caption).foregroundStyle(theme.textSecondary)
                                    TextField("0.0", text: $clipStartText).textFieldStyle(.roundedBorder).frame(width: 64).font(.caption.monospacedDigit())
                                }
                                HStack(spacing: 4) {
                                    Text("End:").font(.caption).foregroundStyle(theme.textSecondary)
                                    TextField("12.0", text: $clipEndText).textFieldStyle(.roundedBorder).frame(width: 64).font(.caption.monospacedDigit())
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Reference Transcript").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                            Spacer()
                            Button { runAutoTranscribe() } label: {
                                if app.isTranscribing {
                                    HStack(spacing: 4) { ProgressView().controlSize(.mini); Text("Transcribing…") }
                                } else {
                                    Label("Auto-Transcribe", systemImage: "captions.bubble")
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(selectedAudioPath.isEmpty || app.isTranscribing || !app.workerReady)
                        }

                        TextEditor(text: $refText)
                            .font(.system(size: 13))
                            .frame(height: 78)
                            .padding(6)
                            .scrollContentBackground(.hidden)
                            .background(theme.inputBg)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
                        Text("Optional when an ASR model is installed — leave blank to auto-trim & transcribe on save.")
                            .font(.caption2)
                            .foregroundStyle(theme.textMuted)
                    }

                    Toggle(isOn: $authorizedConsent) {
                        Text("I confirm I own this recording or have explicit permission from the speaker to clone and use this voice.")
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .toggleStyle(.checkbox)

                    if let localError { Text(localError).font(.caption).foregroundStyle(.red).textSelection(.enabled) }
                    if let localSuccess { Text(localSuccess).font(.caption).foregroundStyle(.green) }

                    Button {
                        saveProfile()
                    } label: {
                        if app.isTranscribing {
                            HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Auto-Trimming & Transcribing…") }.frame(maxWidth: .infinity)
                        } else if app.isSavingProfile {
                            HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Encoding Voice Prompt…") }.frame(maxWidth: .infinity)
                        } else {
                            Label(
                                (selectedAudioDuration > 18.0 && !useTrimRange) ? "Auto-Trim & Save Voice Profile" : "Save Voice Profile",
                                systemImage: "checkmark.circle.fill"
                            )
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .foregroundStyle(theme.accentForeground)
                    .controlSize(.large)
                    .disabled(
                        !app.workerReady || app.isTranscribing || app.isSavingProfile
                            || selectedAudioPath.isEmpty
                            || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || (!app.hasReadyAsr && refText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            || !authorizedConsent
                    )
                }
                .padding(18)
            }
            .frame(width: 372)
            .background(theme.sidebarBg)
        }
        .alert("Delete Voice Profile?", isPresented: Binding(
            get: { profileToDelete != nil },
            set: { if !$0 { profileToDelete = nil } }
        )) {
            Button("Delete", role: .destructive) {
                if let prof = profileToDelete { app.deleteVoiceProfile(prof) }
                profileToDelete = nil
            }
            Button("Cancel", role: .cancel) { profileToDelete = nil }
        } message: {
            Text("This removes “\(profileToDelete?.name ?? "")” and its cached prompt from Zalvik Voice.")
        }
    }

    private var uploadDropZone: some View {
        VStack(spacing: 8) {
            if selectedAudioPath.isEmpty {
                Image(systemName: "arrow.up.doc").font(.title2).foregroundStyle(theme.accent)
                Text("Drop WAV, MP3, M4A, FLAC, MP4, or MOV here").font(.subheadline.weight(.medium))
                Button("Choose Reference Audio or Video…") { pickAudioFile() }
                    .buttonStyle(.bordered).controlSize(.small)
            } else {
                selectedClipSummaryRow(changeLabel: "Change", onChange: { pickAudioFile() })
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(isDropTargeted ? theme.accent.opacity(0.14) : theme.inputBg)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isDropTargeted ? theme.accent : theme.border, style: StrokeStyle(lineWidth: 1, dash: selectedAudioPath.isEmpty ? [5] : []))
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in handleDrop(providers: providers) }
    }

    private var micRecorderPanel: some View {
        let prompt = Self.guidedPrompts[promptIndex % Self.guidedPrompts.count]
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker("Recording Style", selection: $useGuidedPrompt) {
                    Text("Guided Script").tag(true)
                    Text("Speak Freely").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if useGuidedPrompt {
                    Button("Next Script") { promptIndex = (promptIndex + 1) % Self.guidedPrompts.count }
                        .buttonStyle(.bordered).controlSize(.small)
                }
            }

            if useGuidedPrompt {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Read aloud clearly (\(prompt.label)):").font(.caption2.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Text("“\(prompt.text)”")
                        .font(.system(size: 12.5))
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.inputBg)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
                }
            } else {
                Text("Speak naturally for 6–15 seconds. Leave transcript blank to auto-transcribe locally.")
                    .font(.caption).foregroundStyle(theme.textSecondary)
            }

            VStack(spacing: 6) {
                HStack {
                    HStack(spacing: 6) {
                        Circle().fill(app.recorder.isRecording ? Color.red : theme.textMuted).frame(width: 8, height: 8)
                        Text(app.recorder.isRecording ? "Recording Locally…" : "Ready (24 kHz WAV)").font(.caption.weight(.medium))
                    }
                    Spacer()
                    Text(String(format: "%.1fs / 12s ideal", app.recorder.elapsedSeconds))
                        .font(.caption.monospacedDigit()).foregroundStyle(theme.textSecondary)
                }
                LiveMicMeter(level: app.recorder.inputLevel, barCount: 28)
            }

            if app.recorder.isRecording {
                Button(role: .destructive) { app.recorder.stopRecording() } label: {
                    Label("Stop Recording", systemImage: "stop.circle.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(.red)
            } else {
                Button { startMicRecording() } label: {
                    Label(selectedAudioPath.isEmpty ? "Start Recording" : "Record Again", systemImage: "mic.circle.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }

            if let recErr = app.recorder.errorMessage {
                VStack(alignment: .leading, spacing: 6) {
                    Text(recErr).font(.caption).foregroundStyle(.red)
                    if app.recorder.permissionDenied {
                        Button("Open Microphone Settings") { app.recorder.openMicrophonePrivacySettings() }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }

            if !selectedAudioPath.isEmpty && !app.recorder.isRecording {
                Divider().overlay(theme.border)
                selectedClipSummaryRow(changeLabel: "Clear", onChange: { selectedAudioPath = ""; selectedAudioDuration = 0; analysisReport = nil; refScoreSummary = nil })
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(theme.border, lineWidth: 1))
    }

    private func selectedClipSummaryRow(changeLabel: String, onChange: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform").foregroundStyle(theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(URL(fileURLWithPath: selectedAudioPath).lastPathComponent).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(String(format: "Duration: %.1fs", selectedAudioDuration)).font(.caption.monospacedDigit()).foregroundStyle(theme.textSecondary)
            }
            Spacer()
            Button { previewSelectedAudio() } label: { Image(systemName: "play.fill") }.buttonStyle(.bordered).controlSize(.small)
            Button(changeLabel, action: onChange).buttonStyle(.bordered).controlSize(.small)
        }
    }

    private func profileCard(_ profile: VoiceProfile) -> some View {
        let isSelected = app.selectedProfileId == profile.id && app.engineChoice == .omnivoiceClone
        return ThemedSurfaceCard(highlighted: isSelected) {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .fill(LinearGradient(colors: [theme.accent, theme.accentSecondary], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 38, height: 38)
                    .overlay(Text(String(profile.name.prefix(1)).uppercased()).font(.headline).foregroundStyle(.white))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(profile.name).font(.headline).foregroundStyle(theme.textPrimary)
                        Text(profile.language)
                            .font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                            .background(theme.inputBg).clipShape(Capsule())
                        Text(String(format: "%.1fs", profile.durationSeconds))
                            .font(.caption2.monospacedDigit()).foregroundStyle(theme.textSecondary)
                        Spacer()
                    }
                    Text("“\(profile.refText)”").font(.caption).foregroundStyle(theme.textSecondary).lineLimit(2)

                    HStack(spacing: 8) {
                        Button {
                            let previewFile = FileManager.default.fileExists(atPath: profile.previewWavPath) ? profile.previewWavPath : profile.sourceAudioPath
                            app.player.loadAndPlay(
                                track: AudioTrack(title: "\(profile.name) (Reference)", subtitle: String(format: "%.1fs sample", profile.durationSeconds), url: URL(fileURLWithPath: previewFile), wavPath: previewFile),
                                autoPlay: true
                            )
                        } label: { Label("Preview", systemImage: "play.fill") }.buttonStyle(.bordered).controlSize(.small)

                        Button("Use in Studio") {
                            app.selectedProfileId = profile.id
                            app.engineChoice = .omnivoiceClone
                            app.selectedLanguage = profile.language
                            app.isDialogueMode = false
                            app.selectedTab = .studio
                        }
                        .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small)

                        Button {
                            app.exportVoiceProfileBundle(profile)
                        } label: {
                            Label("Export Bundle", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered).controlSize(.small)
                        .disabled(!app.workerReady)

                        Spacer()
                        Button(role: .destructive) { profileToDelete = profile } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless).foregroundStyle(theme.textMuted)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(14)
        }
    }

    private func parsedTrimRange() throws -> (Double?, Double?) {
        guard useTrimRange else { return (nil, nil) }
        guard let startVal = Double(clipStartText.trimmingCharacters(in: .whitespaces)),
              let endVal = Double(clipEndText.trimmingCharacters(in: .whitespaces)),
              startVal >= 0,
              endVal > startVal + 0.4 else {
            throw WorkerClientError.remoteError("Enter valid Start and End times (at least 0.5s apart).")
        }
        return (startVal, endVal)
    }

    private func runAnalyzeVoice() {
        guard !selectedAudioPath.isEmpty else { return }
        localError = nil
        let range = try? parsedTrimRange()
        if useTrimRange && range == nil {
            localError = "Enter valid Start and End times (at least 0.5s apart)."
            return
        }
        isAnalyzing = true
        Task {
            do {
                let rep = try await app.analyzeVoiceFile(
                    path: selectedAudioPath,
                    includeTranscript: refText.isEmpty,
                    language: language,
                    startS: range?.0,
                    endS: range?.1
                )
                analysisReport = rep
                if let t = rep.transcript?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty, refText.isEmpty {
                    refText = t
                }
                isAnalyzing = false
            } catch {
                localError = error.localizedDescription
                isAnalyzing = false
            }
        }
    }

    private func startMicRecording() {
        localError = nil; localSuccess = nil; analysisReport = nil
        let guided = useGuidedPrompt
        let chosen = Self.guidedPrompts[promptIndex % Self.guidedPrompts.count]
        app.recorder.startRecording { url, duration in
            selectedAudioPath = url.path
            selectedAudioDuration = duration
            useTrimRange = false
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { name = "My Voice" }
            if guided {
                refText = chosen.text
                language = chosen.lang
                localSuccess = String(format: "Recorded %.1fs locally. Review transcript or save.", duration)
            } else {
                localSuccess = String(format: "Recorded %.1fs locally. Click Auto-Transcribe or save.", duration)
            }
        }
    }

    private func pickAudioFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.audio, .wav, .mp3, .mpeg4Audio, .aiff, .movie, .mpeg4Movie, .quickTimeMovie]
        if panel.runModal() == .OK, let url = panel.url { loadSelectedFile(url) }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            Task { @MainActor in loadSelectedFile(url) }
        }
        return true
    }

    private func loadSelectedFile(_ url: URL) {
        localError = nil; localSuccess = nil; analysisReport = nil; refScoreSummary = nil
        selectedAudioPath = url.path
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { name = url.deletingPathExtension().lastPathComponent }
        let asset = AVURLAsset(url: url)
        Task {
            let dur = (try? await asset.load(.duration)) ?? .zero
            let sec = CMTimeGetSeconds(dur)
            selectedAudioDuration = sec.isFinite ? sec : 0
        }
    }

    private func runScoreReference() {
        guard !selectedAudioPath.isEmpty else { return }
        localError = nil
        let range = try? parsedTrimRange()
        if useTrimRange && range == nil {
            localError = "Enter valid Start and End times (at least 0.5s apart)."
            return
        }
        Task { @MainActor in
            do {
                var params: [String: Any] = ["audio_path": selectedAudioPath]
                if let s = range?.0 { params["start_s"] = s }
                if let e = range?.1 { params["end_s"] = e }
                let res = try await app.worker.call(op: "score_reference", params: params)
                let score = (res["quality_score"] as? Int) ?? Int((res["quality_score"] as? Double) ?? 0)
                let grade = (res["grade"] as? String) ?? "Usable"
                let snr = (res["estimated_snr_db"] as? Double) ?? 0
                let rec = (res["recommendation"] as? String) ?? ""
                refScoreSummary = (score: score, grade: grade, snr: snr, recommendation: rec)
                if !rec.isEmpty { localSuccess = "Clone Reference: \(grade) (\(score)/100) — \(rec)" }
            } catch {
                localError = error.localizedDescription
            }
        }
    }

    private func previewSelectedAudio() {
        guard !selectedAudioPath.isEmpty else { return }
        let url = URL(fileURLWithPath: selectedAudioPath)
        Task { await app.previewSourceMedia(path: selectedAudioPath, title: url.lastPathComponent, durationSeconds: selectedAudioDuration) }
    }

    private func runAutoTranscribe() {
        guard !selectedAudioPath.isEmpty else { return }
        localError = nil; localSuccess = nil
        let startVal: Double?
        let endVal: Double?
        do {
            (startVal, endVal) = try parsedTrimRange()
        } catch {
            localError = error.localizedDescription
            return
        }
        Task {
            do {
                let res = try await app.transcribeReferenceAudio(
                    audioPath: selectedAudioPath,
                    startS: startVal,
                    endS: endVal,
                    autoTrimLong: !useTrimRange,
                    language: language
                )
                let clean = res.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty else {
                    localError = "Auto-transcription returned empty speech. Try a different Start/End range or enter the transcript manually."
                    return
                }
                refText = clean
                if res.autoTrimmed {
                    useTrimRange = true
                    clipStartText = String(format: "%.2f", res.clipStartS)
                    clipEndText = String(format: "%.2f", res.clipEndS)
                    localSuccess = "Transcribed cleanest \(String(format: "%.1fs", res.clipEndS - res.clipStartS)) passage in \(String(format: "%.2fs", res.elapsedS)) using \(res.modelName)."
                } else {
                    localSuccess = "Transcribed in \(String(format: "%.2fs", res.elapsedS)) using \(res.modelName)."
                }
            } catch { localError = error.localizedDescription }
        }
    }

    private func saveProfile() {
        localError = nil; localSuccess = nil
        let startVal: Double?
        let endVal: Double?
        do {
            (startVal, endVal) = try parsedTrimRange()
        } catch {
            localError = error.localizedDescription
            return
        }
        Task {
            do {
                let prof = try await app.createVoiceProfile(
                    name: name, language: language, sourceAudioPath: selectedAudioPath, refText: refText,
                    clipStartS: startVal, clipEndS: endVal, sourceDurationSeconds: selectedAudioDuration,
                    authorizedConsent: authorizedConsent, notes: notes
                )
                localSuccess = "Saved voice “\(prof.name)” (\(String(format: "%.1fs", prof.durationSeconds)))."
                name = ""; selectedAudioPath = ""; selectedAudioDuration = 0; refText = ""; useTrimRange = false; authorizedConsent = false; analysisReport = nil
            } catch { localError = error.localizedDescription }
        }
    }
}
