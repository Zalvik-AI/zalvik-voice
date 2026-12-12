import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {
    @Published var selectedTab: NavigationTab = .home
    @Published var settings: AppSettings
    @Published var profiles: [VoiceProfile] = []
    @Published var history: [GenerationHistoryItem] = []
    @Published var projects: [ZalvikProject] = []
    @Published var pronunciationRules: [PronunciationRule] = [
        PronunciationRule(term: "Zalvik", replacement: "Zall-vik", caseSensitive: false),
    ]

    @Published var discovery: DiscoveryReport?
    @Published var workerStatus: WorkerStatus = WorkerStatus()
    @Published var workerReady: Bool = false
    @Published var isBootstrapping: Bool = false
    @Published var backendInitError: String?
    @Published var showSetupWizard: Bool = false
    @Published var showCommandPalette: Bool = false
    @Published var showThemePopover: Bool = false
    @Published var showQualityControlPopover: Bool = false
    @Published var showTelemetryPopover: Bool = false
    @Published var lastQcReport: AudioQcReport?
    @Published var isSidebarCollapsed: Bool = false
    @Published var downloadingRepoId: String?

    // Studio state
    @Published var scriptText: String = "Introducing Zalvik Voice. A private, local-first voice cloning, dubbing, and storytelling engine running natively on Apple Silicon."
    @Published var isDialogueMode: Bool = false
    @Published var dialogueScript: String = "[Narrator]: Welcome to Zalvik Voice, running locally on Apple Silicon.\n[Guest]: Everything from voice cloning and audiobooks to offline dubbing stays on your Mac with zero paywalls."
    @Published var dialogueSpeakerProfiles: [String: String] = [:] // speaker -> profileId or "kitten:Jasper"

    // Audiobook & Batch state
    @Published var audiobookChapters: [AudiobookChapter] = []
    @Published var batchDubItems: [BatchDubItem] = []
    @Published var watchFolderProcessedCount: Int = 0
    @Published var watchFolderLastEvent: String?
    @Published var engineChoice: StudioEngineChoice = .omnivoiceClone
    @Published var kittenVoice: String = "Jasper"
    @Published var selectedProfileId: String?
    @Published var selectedLanguage: String = "English"
    @Published var designGender: String = "male"
    @Published var designAge: String = "middle-aged"
    @Published var designPitch: String = "low pitch"
    @Published var designStyle: String = "Normal"
    @Published var designAccent: String = "Auto"
    @Published var activeStudioTier: QualityTier = .quality
    @Published var steps: Int = 32
    @Published var speed: Double = 1.0
    @Published var guidanceScale: Double = 2.0
    @Published var useFixedSeed: Bool = false
    @Published var seedValue: Int = 42

    // Live generation & task state
    @Published var isGenerating: Bool = false
    @Published var progress: SynthesisProgress = SynthesisProgress()
    @Published var elapsedSeconds: Double = 0
    @Published var studioError: String?
    @Published var statusBanner: String?
    @Published var isTranscribing: Bool = false
    @Published var isSavingProfile: Bool = false
    @Published var isExporting: Bool = false
    @Published var backendLogs: String = ""

    // Phase 4: Infrastructure, Audio Lab DSP, Timeline, Batch & System Theme
    @Published var systemIsDark: Bool = true
    @Published var remoteWorkers: [RemoteWorkerInfo] = []
    @Published var backendTasks: [BackendTaskItem] = []
    @Published var diagnosticsReport: DiagnosticsReport?
    @Published var audioLabSourcePath: String = ""
    @Published var audioLabResultPath: String?
    @Published var audioLabVocalPath: String?
    @Published var audioLabMusicPath: String?
    @Published var audioLabUndoStack: [String] = []
    @Published var audioLabRedoStack: [String] = []
    @Published var timelineClips: [TimelineClipItem] = []
    @Published var batchLines: [BatchQueueLineItem] = []
    @Published var lastAutosaveText: String = ""

    let worker = WorkerClient()
    let player = AudioPlayerService()
    let recorder = AudioRecorderService()
    let updater = UpdateService()

    let appSupportDir: URL
    let profilesDir: URL
    let defaultOutputsDir: URL
    private let settingsURL: URL
    private let profilesURL: URL
    private let historyURL: URL
    private let glossaryURL: URL
    let projectsURL: URL
    private let logURL: URL

    var watchTimer: Timer?
    var elapsedTimer: Timer?
    var generationStartDate: Date?

    init() {
        let fm = FileManager.default
        let support = fm.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/ZalvikVoice", isDirectory: true)
        appSupportDir = support
        profilesDir = support.appendingPathComponent("profiles", isDirectory: true)
        defaultOutputsDir = support.appendingPathComponent("outputs", isDirectory: true)
        settingsURL = support.appendingPathComponent("settings.json")
        profilesURL = support.appendingPathComponent("profiles.json")
        historyURL = support.appendingPathComponent("history.json")
        glossaryURL = support.appendingPathComponent("glossary.json")
        projectsURL = support.appendingPathComponent("projects.json")
        logURL = support.appendingPathComponent("logs/backend.log")

        try? fm.createDirectory(at: profilesDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: defaultOutputsDir, withIntermediateDirectories: true)

        // One-time non-destructive migration of earlier ZalvikStudio or LocalVoiceStudio profiles
        let legacyDirs = ["ZalvikStudio", "LocalVoiceStudio"]
        for legacyName in legacyDirs where !fm.fileExists(atPath: profilesURL.path) {
            let legacySupport = fm.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/\(legacyName)", isDirectory: true)
            if fm.fileExists(atPath: legacySupport.appendingPathComponent("profiles.json").path) {
                try? fm.copyItem(at: legacySupport.appendingPathComponent("profiles.json"), to: profilesURL)
                let legacyProfiles = legacySupport.appendingPathComponent("profiles", isDirectory: true)
                if let items = try? fm.contentsOfDirectory(at: legacyProfiles, includingPropertiesForKeys: nil) {
                    for item in items {
                        let dest = profilesDir.appendingPathComponent(item.lastPathComponent)
                        if !fm.fileExists(atPath: dest.path) {
                            try? fm.copyItem(at: item, to: dest)
                        }
                    }
                }
            }
        }

        if let data = try? Data(contentsOf: settingsURL),
           let loaded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = loaded
        } else {
            var defaults = AppSettings()
            defaults.outputDirectoryPath = defaultOutputsDir.path
            settings = defaults
        }

        if settings.outputDirectoryPath.isEmpty {
            settings.outputDirectoryPath = defaultOutputsDir.path
        }
        activeStudioTier = settings.qualityTier
        steps = settings.defaultSteps
        speed = settings.defaultSpeed
        guidanceScale = settings.defaultGuidance

        if let pData = try? Data(contentsOf: profilesURL),
           var loadedProfiles = try? JSONDecoder().decode([VoiceProfile].self, from: pData) {
            var cleanedLegacy = false
            for idx in loadedProfiles.indices {
                if loadedProfiles[idx].refText.contains("VoiceStudio demo voice") {
                    loadedProfiles[idx].refText = loadedProfiles[idx].refText.replacingOccurrences(of: "VoiceStudio demo voice", with: "Zalvik Voice demo voice")
                    cleanedLegacy = true
                }
                if loadedProfiles[idx].notes.contains("VoiceStudio") {
                    loadedProfiles[idx].notes = loadedProfiles[idx].notes.replacingOccurrences(of: "VoiceStudio", with: "Zalvik Voice")
                    cleanedLegacy = true
                }
            }
            profiles = loadedProfiles
            if cleanedLegacy { persistProfiles() }
        }
        if let hData = try? Data(contentsOf: historyURL),
           let loadedHistory = try? JSONDecoder().decode([GenerationHistoryItem].self, from: hData) {
            history = loadedHistory
        }
        if let gData = try? Data(contentsOf: glossaryURL),
           let loadedGlossary = try? JSONDecoder().decode([PronunciationRule].self, from: gData) {
            pronunciationRules = loadedGlossary
        }
        if let prData = try? Data(contentsOf: projectsURL),
           let loadedProjects = try? JSONDecoder().decode([ZalvikProject].self, from: prData),
           !loadedProjects.isEmpty {
            projects = loadedProjects
        } else {
            projects = [ZalvikProject(id: "default", name: "Default Workspace", description: "General voice cloning, scripts, and takes")]
        }

        if let first = profiles.first {
            selectedProfileId = first.id
        } else {
            engineChoice = .omnivoiceDesign
        }

        worker.onStatusEvent = { [weak self] status in
            self?.workerStatus = status
        }
        configureWatchFolderTimer()
    }

    var themePalette: ThemePalette {
        ThemePalette(
            mode: settings.themeMode,
            systemIsDark: systemIsDark,
            highContrast: settings.highContrastMode,
            reduceMotion: settings.reduceMotionMode,
            textScale: settings.uiTextScale
        )
    }

    var activeProject: ZalvikProject {
        projects.first(where: { $0.id == settings.activeProjectId }) ?? projects.first ?? ZalvikProject(id: "default", name: "Default Workspace", description: "")
    }

    var effectiveOutputDirectory: URL {
        let p = settings.outputDirectoryPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = p.isEmpty ? defaultOutputsDir : URL(fileURLWithPath: p, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    var highestInstalledTier: QualityTier {
        guard let disc = discovery else { return .fast }
        let readyRepos = Set(disc.allModels.filter(\.ready).map(\.repoId))
        for tier in [QualityTier.max, .quality, .balanced, .fast] {
            if tier.targetRepoIds.allSatisfy({ readyRepos.contains($0) }) {
                return tier
            }
        }
        if readyRepos.contains("k2-fsa/OmniVoice") {
            return readyRepos.contains("csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8") ? .quality : .balanced
        }
        return .fast
    }

    var unlockedStudioTiers: [QualityTier] {
        let ceiling = highestInstalledTier.rank
        return QualityTier.allCases.filter { $0.rank <= ceiling }
    }

    var resolvedDesignInstruct: String {
        var tags: [String] = []
        if designGender != "Auto" { tags.append(designGender) }
        if designAge != "Auto" { tags.append(designAge) }
        if designPitch != "Auto" { tags.append(designPitch) }
        if designStyle != "Normal" { tags.append(designStyle) }
        if designAccent != "Auto" { tags.append(designAccent) }
        return tags.isEmpty ? "None" : tags.joined(separator: ", ")
    }

    var selectedProfile: VoiceProfile? {
        profiles.first { $0.id == selectedProfileId }
    }

    var hasReadyAsr: Bool {
        discovery?.asrModels.contains(where: \.ready) ?? false
    }

    var demoVoiceAvailable: Bool {
        let demoPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/OmniVoice/voices/demo0001.wav").path
        return FileManager.default.fileExists(atPath: demoPath)
    }

    func bootstrap() async {
        guard !isBootstrapping, !workerReady else { return }
        isBootstrapping = true
        defer { isBootstrapping = false }
        backendInitError = nil
        do {
            let report = try await worker.start(customPythonPath: settings.customPythonPath)
            discovery = report
            if let st = report.status {
                workerStatus = st
            }
            let readyAsr = report.asrModels.filter(\.ready)
            if !readyAsr.contains(where: { $0.id == settings.selectedAsrModelId }),
               let firstReady = readyAsr.first {
                settings.selectedAsrModelId = firstReady.id
                persistSettings()
            }
            let ceiling = highestInstalledTier
            let anyTtsReady = report.ttsModels.contains(where: \.ready)
            if !settings.hasCompletedSetup {
                settings.qualityTier = ceiling
                if anyTtsReady {
                    settings.hasCompletedSetup = true
                    persistSettings()
                } else {
                    showSetupWizard = true
                }
            }
            if activeStudioTier.rank > ceiling.rank {
                applyStudioTier(ceiling)
            }
            workerReady = true
            try? await pushWorkerConfig()
            refreshLogs()
            if settings.autoCheckUpdates {
                await updater.checkForUpdates(feedUrlString: settings.updateFeedUrl)
            }
        } catch {
            workerReady = false
            backendInitError = error.localizedDescription
        }
    }

    func applyStudioTier(_ tier: QualityTier) {
        activeStudioTier = tier
        if tier == .fast, discovery?.ttsModels.first(where: { $0.id == "kitten-tts-mini" })?.ready == true {
            engineChoice = .kittenPreset
        } else if tier.rank >= QualityTier.balanced.rank {
            if engineChoice == .kittenPreset {
                engineChoice = profiles.isEmpty ? .omnivoiceDesign : .omnivoiceClone
            }
            steps = tier.defaultSteps
        }
    }

    func downloadModel(repoId: String) async throws {
        downloadingRepoId = repoId
        defer {
            downloadingRepoId = nil
            refreshLogs()
        }
        let res = try await worker.call(op: "download_model", params: ["repo_id": repoId]) { [weak self] prog in
            self?.progress = prog
        }
        if let discDict = res["discovery"] as? [String: Any],
           let rep = WorkerClient.decode(DiscoveryReport.self, from: discDict) {
            discovery = rep
        }
        if let stDict = res["status"] as? [String: Any],
           let st = WorkerClient.decode(WorkerStatus.self, from: stDict) {
            workerStatus = st
        }
    }

    func installTierModels(_ tier: QualityTier) async throws {
        guard let disc = discovery else { return }
        let readySet = Set(disc.allModels.filter(\.ready).map(\.repoId))
        let missing = tier.targetRepoIds.filter { !readySet.contains($0) }
        for repo in missing {
            try await downloadModel(repoId: repo)
        }
        settings.qualityTier = tier
        applyStudioTier(tier)
        persistSettings()
    }

    func pushWorkerConfig() async throws {
        let data = try await worker.call(
            op: "set_config",
            params: [
                "precision": settings.mlxPrecision,
                "low_memory_mode": settings.lowMemoryMode,
                "idle_unload_s": settings.idleUnloadSeconds,
            ]
        )
        if let st = WorkerClient.decode(WorkerStatus.self, from: data) {
            workerStatus = st
        }
    }

    func persistSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }

    func persistGlossary() {
        if let data = try? JSONEncoder().encode(pronunciationRules) {
            try? data.write(to: glossaryURL, options: .atomic)
        }
    }

    func persistProfiles() {
        if let data = try? JSONEncoder().encode(profiles) {
            try? data.write(to: profilesURL, options: .atomic)
        }
    }

    func persistHistory() {
        if let data = try? JSONEncoder().encode(history) {
            try? data.write(to: historyURL, options: .atomic)
        }
    }

    func reloadWorkspaceFromDisk() {
        if let sData = try? Data(contentsOf: settingsURL),
           let loaded = try? JSONDecoder().decode(AppSettings.self, from: sData) {
            settings = loaded
        }
        if let pData = try? Data(contentsOf: profilesURL),
           let loadedProfiles = try? JSONDecoder().decode([VoiceProfile].self, from: pData) {
            profiles = loadedProfiles
            selectedProfileId = profiles.first?.id
        }
        if let hData = try? Data(contentsOf: historyURL),
           let loadedHistory = try? JSONDecoder().decode([GenerationHistoryItem].self, from: hData) {
            history = loadedHistory
        }
        if let gData = try? Data(contentsOf: glossaryURL),
           let loadedGlossary = try? JSONDecoder().decode([PronunciationRule].self, from: gData) {
            pronunciationRules = loadedGlossary
        }
        if let prData = try? Data(contentsOf: projectsURL),
           let loadedProjects = try? JSONDecoder().decode([ZalvikProject].self, from: prData),
           !loadedProjects.isEmpty {
            projects = loadedProjects
        }
    }

    func refreshStatus() async {
        guard workerReady else { return }
        if let dict = try? await worker.call(op: "status"),
           let st = WorkerClient.decode(WorkerStatus.self, from: dict) {
            workerStatus = st
        }
        refreshLogs()
    }

    func loadModelNow() async {
        guard workerReady else { return }
        do {
            let dict = try await worker.call(op: "load_tts")
            if let st = WorkerClient.decode(WorkerStatus.self, from: dict) {
                workerStatus = st
            }
            refreshLogs()
        } catch {
            studioError = error.localizedDescription
        }
    }

    func unloadModelNow() async {
        guard workerReady else { return }
        if let dict = try? await worker.call(op: "unload_tts"),
           let st = WorkerClient.decode(WorkerStatus.self, from: dict) {
            workerStatus = st
        }
        refreshLogs()
    }

    func toggleLocalServer(enable: Bool) async {
        guard workerReady else { return }
        do {
            let dict: [String: Any]
            if enable {
                dict = try await worker.call(
                    op: "start_server",
                    params: [
                        "host": settings.serverAllowLan ? "0.0.0.0" : "127.0.0.1",
                        "port": settings.serverPort,
                        "auth_token": settings.serverAuthToken,
                    ]
                )
            } else {
                dict = try await worker.call(op: "stop_server")
            }
            if let stDict = dict["status"] as? [String: Any],
               let st = WorkerClient.decode(WorkerStatus.self, from: stDict) {
                workerStatus = st
            }
        } catch {
            studioError = error.localizedDescription
        }
    }

    func transcribeReferenceAudio(
        audioPath: String,
        startS: Double?,
        endS: Double?,
        autoTrimLong: Bool,
        language: String? = nil,
        modelOverride: String? = nil
    ) async throws -> TranscriptionResult {
        isTranscribing = true
        defer {
            isTranscribing = false
            refreshLogs()
        }
        var params: [String: Any] = [
            "audio_path": audioPath,
            "model_id": modelOverride ?? settings.selectedAsrModelId,
            "auto_trim_long": autoTrimLong,
        ]
        if let lang = language?.trimmingCharacters(in: .whitespacesAndNewlines), !lang.isEmpty {
            params["language"] = lang
        }
        if let startS { params["start_s"] = startS }
        if let endS { params["end_s"] = endS }

        let dict = try await worker.call(op: "transcribe", params: params)
        guard let res = WorkerClient.decode(TranscriptionResult.self, from: dict) else {
            throw WorkerClientError.remoteError("Invalid transcription response.")
        }
        await refreshStatus()
        return res
    }

    func translateOffline(text: String, srcLang: String, tgtLang: String) async throws -> String {
        let dict = try await worker.call(
            op: "translate",
            params: ["text": text, "src_lang": srcLang, "tgt_lang": tgtLang]
        )
        return dict["translated_text"] as? String ?? ""
    }

    func dubMedia(
        sourcePath: String,
        srcLang: String,
        tgtLang: String,
        profile: VoiceProfile?,
        instruct: String?,
        muxVideo: Bool,
        keepBgMix: Bool = false,
        bgVolume: Double = 0.18
    ) async throws -> (wavPath: String, videoPath: String?, sourceText: String, translatedText: String, durationS: Double) {
        isGenerating = true
        elapsedSeconds = 0
        generationStartDate = Date()
        startElapsedTimer()
        defer {
            stopElapsedTimer()
            isGenerating = false
            refreshLogs()
        }

        let genId = String(UUID().uuidString.prefix(8)).lowercased()
        let outWav = effectiveOutputDirectory.appendingPathComponent("dub-\(genId).wav")
        let ext = URL(fileURLWithPath: sourcePath).pathExtension.lowercased()
        let isVideo = ["mp4", "mov", "mkv"].contains(ext)
        let outVid = (muxVideo && isVideo)
            ? effectiveOutputDirectory.appendingPathComponent("dub-\(genId).mp4")
            : nil

        var params: [String: Any] = [
            "source_path": sourcePath,
            "src_lang": srcLang,
            "tgt_lang": tgtLang,
            "tgt_lang_code": Self.mapLanguageCode(tgtLang),
            "asr_model_id": settings.selectedAsrModelId,
            "output_wav_path": outWav.path,
            "num_steps": max(16, min(steps, 32)),
            "speed": speed,
            "keep_bg_mix": keepBgMix,
            "bg_volume": bgVolume,
        ]
        if let outVid { params["output_video_path"] = outVid.path }
        if let profile {
            params["prompt_path"] = profile.promptNpzPath
            params["ref_text"] = profile.refText
        } else if let instruct {
            params["instruct"] = instruct
        }

        let res = try await worker.call(op: "dub_media", params: params) { [weak self] prog in
            self?.progress = prog
        }
        if let stDict = res["status"] as? [String: Any],
           let st = WorkerClient.decode(WorkerStatus.self, from: stDict) {
            workerStatus = st
        }
        let dur = res["duration_s"] as? Double ?? 0
        let srcTxt = res["source_text"] as? String ?? ""
        let trTxt = res["translated_text"] as? String ?? ""
        let vPath = res["video_path"] as? String

        player.loadAndPlay(
            track: AudioTrack(title: "Dubbed (\(tgtLang))", subtitle: String(format: "%.1fs dubbed audio", dur), url: outWav, wavPath: outWav.path),
            autoPlay: true
        )
        return (outWav.path, vPath, srcTxt, trTxt, dur)
    }

    func previewSourceMedia(path: String, title: String, durationSeconds: Double) async {
        let url = URL(fileURLWithPath: path)
        let ext = url.pathExtension.lowercased()
        let directAudioExts: Set<String> = ["wav", "mp3", "m4a", "aac", "aif", "aiff", "caf", "flac"]
        if directAudioExts.contains(ext) {
            player.loadAndPlay(
                track: AudioTrack(
                    title: title,
                    subtitle: String(format: "%.1fs reference", durationSeconds),
                    url: url,
                    wavPath: path
                ),
                autoPlay: true
            )
            return
        }
        let tmpWav = FileManager.default.temporaryDirectory
            .appendingPathComponent("zalvik-preview-\(UUID().uuidString.prefix(8)).wav")
        do {
            let res = try await worker.call(
                op: "extract_preview_wav",
                params: ["source_path": path, "out_wav_path": tmpWav.path]
            )
            let dur = res["duration_s"] as? Double ?? durationSeconds
            player.loadAndPlay(
                track: AudioTrack(
                    title: title,
                    subtitle: String(format: "%.1fs extracted audio", dur),
                    url: tmpWav,
                    wavPath: tmpWav.path
                ),
                autoPlay: true
            )
        } catch {
            studioError = "Could not preview media: \(error.localizedDescription)"
        }
    }

    func createVoiceProfile(
        name: String,
        language: String,
        sourceAudioPath: String,
        refText: String,
        clipStartS: Double?,
        clipEndS: Double?,
        sourceDurationSeconds: Double = 0,
        authorizedConsent: Bool,
        notes: String
    ) async throws -> VoiceProfile {
        guard authorizedConsent else {
            throw WorkerClientError.remoteError("Please confirm you have permission to clone and use this voice.")
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw WorkerClientError.remoteError("Voice profile name cannot be empty.")
        }

        var effectiveText = refText.trimmingCharacters(in: .whitespacesAndNewlines)
        var effectiveStart = clipStartS
        var effectiveEnd = clipEndS

        if let s = effectiveStart, let e = effectiveEnd {
            guard e > s + 0.4 else {
                throw WorkerClientError.remoteError("Trim End must be at least 0.5s after Start.")
            }
            guard (e - s) <= 20.0 else {
                throw WorkerClientError.remoteError("Trimmed clip exceeds 20s cloning limit (\(String(format: "%.1fs", e - s))). Narrow Start/End to 3–15s.")
            }
        }

        let needsAutoTrim = (effectiveStart == nil && effectiveEnd == nil && sourceDurationSeconds > 18.0)
        if effectiveText.isEmpty || needsAutoTrim {
            guard hasReadyAsr else {
                if effectiveText.isEmpty {
                    throw WorkerClientError.remoteError("Enter a reference transcript manually (no local ASR model installed).")
                } else {
                    throw WorkerClientError.remoteError("Clip exceeds 20s and no ASR model is installed. Enable manual trim range.")
                }
            }
            let asrRes = try await transcribeReferenceAudio(
                audioPath: sourceAudioPath,
                startS: effectiveStart,
                endS: effectiveEnd,
                autoTrimLong: needsAutoTrim,
                language: language
            )
            let asrClean = asrRes.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !asrClean.isEmpty && (effectiveText.isEmpty || asrRes.autoTrimmed) {
                effectiveText = asrClean
            }
            if asrRes.autoTrimmed && !asrClean.isEmpty {
                effectiveStart = asrRes.clipStartS
                effectiveEnd = asrRes.clipEndS
            }
        }

        guard !effectiveText.isEmpty else {
            throw WorkerClientError.remoteError("Auto-transcription returned empty speech. Enter the transcript manually.")
        }

        isSavingProfile = true
        defer {
            isSavingProfile = false
            refreshLogs()
        }

        let pid = String(UUID().uuidString.prefix(8)).lowercased()
        let folder = profilesDir.appendingPathComponent(pid, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let ext = URL(fileURLWithPath: sourceAudioPath).pathExtension
        let copiedSource = folder.appendingPathComponent("source.\(ext.isEmpty ? "wav" : ext)")
        if sourceAudioPath != copiedSource.path {
            try? FileManager.default.removeItem(at: copiedSource)
            try FileManager.default.copyItem(atPath: sourceAudioPath, toPath: copiedSource.path)
        }

        let promptNpz = folder.appendingPathComponent("prompt.npz")
        let previewWav = folder.appendingPathComponent("preview.wav")

        var params: [String: Any] = [
            "ref_audio_path": copiedSource.path,
            "ref_text": effectiveText,
            "prompt_out_path": promptNpz.path,
            "preview_wav_out_path": previewWav.path,
        ]
        if let effectiveStart { params["clip_start_s"] = effectiveStart }
        if let effectiveEnd { params["clip_end_s"] = effectiveEnd }

        let result = try await worker.call(op: "encode_profile", params: params)
        if let stDict = result["status"] as? [String: Any],
           let st = WorkerClient.decode(WorkerStatus.self, from: stDict) {
            workerStatus = st
        }
        let dur = result["ref_duration_s"] as? Double ?? 0.0

        let profile = VoiceProfile(
            id: pid,
            name: trimmedName,
            language: language,
            refText: effectiveText,
            sourceAudioPath: copiedSource.path,
            previewWavPath: previewWav.path,
            promptNpzPath: promptNpz.path,
            durationSeconds: dur,
            authorizedConsent: true,
            createdAt: Date(),
            notes: notes
        )
        profiles.insert(profile, at: 0)
        persistProfiles()
        selectedProfileId = profile.id
        if highestInstalledTier.rank >= QualityTier.balanced.rank {
            engineChoice = .omnivoiceClone
        }
        return profile
    }

    func importBuiltInDemoVoice() async throws {
        let demoPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/OmniVoice/voices/demo0001.wav").path
        let demoTranscript = "Hey. I'm the Zalvik Voice demo voice. I was made right here on your machine: private, local, and ready whenever you are."
        _ = try await createVoiceProfile(
            name: "Demo Voice",
            language: "English",
            sourceAudioPath: demoPath,
            refText: demoTranscript,
            clipStartS: nil,
            clipEndS: nil,
            sourceDurationSeconds: 7.3,
            authorizedConsent: true,
            notes: "Built-in local demonstration sample"
        )
    }

    func deleteVoiceProfile(_ profile: VoiceProfile) {
        profiles.removeAll { $0.id == profile.id }
        persistProfiles()
        try? FileManager.default.removeItem(at: profilesDir.appendingPathComponent(profile.id, isDirectory: true))
        if selectedProfileId == profile.id {
            selectedProfileId = profiles.first?.id
        }
    }

    func generateSpeech() async {
        studioError = nil
        statusBanner = nil

        if isDialogueMode {
            await generateDialogue()
            return
        }

        let text = scriptText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            studioError = "Enter a script to synthesize."
            return
        }

        if engineChoice == .omnivoiceClone {
            guard let prof = selectedProfile else {
                studioError = "Select or create a voice profile first, or choose Voice Design / KittenTTS."
                return
            }
            guard prof.authorizedConsent else {
                studioError = "Voice profile lacks cloning permission confirmation."
                return
            }
        }

        isGenerating = true
        progress = SynthesisProgress(stage: "starting", message: "Starting synthesis...", percent: 1)
        elapsedSeconds = 0
        generationStartDate = Date()
        startElapsedTimer()

        let genId = String(UUID().uuidString.prefix(8)).lowercased()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let outFile = effectiveOutputDirectory
            .appendingPathComponent("zalvik-\(formatter.string(from: Date()))-\(genId).wav")

        let langCode = Self.mapLanguageCode(selectedLanguage)
        var params: [String: Any] = [
            "text": text,
            "output_wav_path": outFile.path,
            "language": langCode,
            "num_steps": steps,
            "guidance_scale": guidanceScale,
            "speed": speed,
            "master_audio": settings.masterAudio,
            "trim_silence": settings.autoTrimSilence,
            "fx_preset": settings.fxPreset,
            "pitch_semitones": settings.pitchSemitones,
            "pronunciation_rules": pronunciationRules.map { $0.toDict() },
        ]
        if useFixedSeed { params["seed"] = seedValue }

        let voiceDisplayName: String
        let instructUsed: String?
        if engineChoice == .kittenPreset {
            params["engine_id"] = "kitten-tts-mini"
            params["kitten_voice"] = kittenVoice
            voiceDisplayName = "KittenTTS · \(kittenVoice)"
            instructUsed = nil
        } else if engineChoice == .omnivoiceClone, let prof = selectedProfile {
            params["engine_id"] = "omnivoice-mlx"
            params["prompt_path"] = prof.promptNpzPath
            params["ref_text"] = prof.refText
            voiceDisplayName = prof.name
            instructUsed = nil
        } else {
            let inst = resolvedDesignInstruct
            params["engine_id"] = "omnivoice-mlx"
            params["instruct"] = inst
            voiceDisplayName = "Voice Design (\(inst))"
            instructUsed = inst
        }

        do {
            let res = try await worker.call(op: "synthesize", params: params) { [weak self] prog in
                self?.progress = prog
            }
            stopElapsedTimer()
            isGenerating = false

            if let stDict = res["status"] as? [String: Any],
               let st = WorkerClient.decode(WorkerStatus.self, from: stDict) {
                workerStatus = st
            }
            if let qcDict = res["qc"] as? [String: Any],
               let qc = WorkerClient.decode(AudioQcReport.self, from: qcDict) {
                lastQcReport = qc
            }

            let dur = res["duration_s"] as? Double ?? 0
            let genTime = res["generation_time_s"] as? Double ?? elapsedSeconds
            let rtf = res["rtf"] as? Double ?? 0
            let chunks = res["chunks"] as? Int ?? 1

            let item = GenerationHistoryItem(
                id: genId,
                text: text,
                modeLabel: engineChoice.rawValue,
                voiceName: voiceDisplayName,
                instruct: instructUsed,
                language: selectedLanguage,
                wavPath: outFile.path,
                durationSeconds: dur,
                generationTimeSeconds: genTime,
                rtf: rtf,
                chunks: chunks,
                steps: steps,
                speed: speed,
                guidanceScale: guidanceScale,
                seed: useFixedSeed ? seedValue : nil,
                projectId: settings.activeProjectId,
                createdAt: Date()
            )
            history.insert(item, at: 0)
            persistHistory()
            notifyWebhookIfEnabled(event: "speech.generated", payload: ["id": genId, "duration_s": dur, "wav_path": outFile.path, "voice": voiceDisplayName])

            let sub = String(format: "%.1fs audio · rendered in %.2fs (%.1f× RT)", dur, genTime, rtf)
            player.loadAndPlay(
                track: AudioTrack(title: voiceDisplayName, subtitle: sub, url: outFile, wavPath: outFile.path),
                autoPlay: true
            )
            statusBanner = "Generated \(String(format: "%.1fs", dur)) in \(String(format: "%.2fs", genTime))"
            refreshLogs()
        } catch WorkerClientError.cancelled {
            stopElapsedTimer()
            isGenerating = false
            try? FileManager.default.removeItem(at: outFile)
            statusBanner = "Generation cancelled."
            refreshLogs()
        } catch {
            stopElapsedTimer()
            isGenerating = false
            try? FileManager.default.removeItem(at: outFile)
            studioError = error.localizedDescription
            refreshLogs()
        }
    }

    private func generateDialogue() async {
        let script = dialogueScript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !script.isEmpty else {
            studioError = "Enter multi-speaker dialogue lines using [Speaker]: text."
            return
        }

        isGenerating = true
        progress = SynthesisProgress(stage: "starting", message: "Rendering multi-speaker dialogue...", percent: 2)
        elapsedSeconds = 0
        generationStartDate = Date()
        startElapsedTimer()

        let genId = String(UUID().uuidString.prefix(8)).lowercased()
        let outFile = effectiveOutputDirectory.appendingPathComponent("dialogue-\(genId).wav")

        var speakerMap: [String: [String: Any]] = [:]
        for (spk, pid) in dialogueSpeakerProfiles {
            if pid.hasPrefix("design:") {
                speakerMap[spk] = [
                    "instruct": String(pid.dropFirst(7)),
                    "language": Self.mapLanguageCode(selectedLanguage),
                ]
            } else if let prof = profiles.first(where: { $0.id == pid }) {
                speakerMap[spk] = [
                    "prompt_path": prof.promptNpzPath,
                    "ref_text": prof.refText,
                    "language": Self.mapLanguageCode(prof.language),
                ]
            }
        }
        if speakerMap["Default"] == nil, let first = selectedProfile ?? profiles.first {
            speakerMap["Default"] = [
                "prompt_path": first.promptNpzPath,
                "ref_text": first.refText,
                "language": Self.mapLanguageCode(first.language),
            ]
        }

        let params: [String: Any] = [
            "script": script,
            "speaker_map": speakerMap,
            "output_wav_path": outFile.path,
            "language": Self.mapLanguageCode(selectedLanguage),
            "num_steps": min(steps, 28),
            "speed": speed,
            "master_audio": settings.masterAudio,
            "pronunciation_rules": pronunciationRules.map { $0.toDict() },
        ]

        do {
            let res = try await worker.call(op: "synthesize_dialogue", params: params) { [weak self] prog in
                self?.progress = prog
            }
            stopElapsedTimer()
            isGenerating = false
            if let stDict = res["status"] as? [String: Any],
               let st = WorkerClient.decode(WorkerStatus.self, from: stDict) {
                workerStatus = st
            }
            if let qcDict = res["qc"] as? [String: Any],
               let qc = WorkerClient.decode(AudioQcReport.self, from: qcDict) {
                lastQcReport = qc
            }
            let dur = res["duration_s"] as? Double ?? 0
            let genTime = res["generation_time_s"] as? Double ?? elapsedSeconds
            let rtf = res["rtf"] as? Double ?? 0
            let turns = res["turns"] as? Int ?? 1

            let item = GenerationHistoryItem(
                id: genId,
                text: script,
                modeLabel: "Dialogue (\(turns) turns)",
                voiceName: "Multi-Speaker Cast",
                instruct: nil,
                language: selectedLanguage,
                wavPath: outFile.path,
                durationSeconds: dur,
                generationTimeSeconds: genTime,
                rtf: rtf,
                chunks: turns,
                steps: steps,
                speed: speed,
                guidanceScale: guidanceScale,
                seed: nil,
                projectId: settings.activeProjectId,
                createdAt: Date()
            )
            history.insert(item, at: 0)
            persistHistory()
            notifyWebhookIfEnabled(event: "dialogue.generated", payload: ["id": genId, "duration_s": dur, "wav_path": outFile.path, "turns": turns])

            let sub = String(format: "%.1fs dialogue · %.2fs gen (%.1f× RT)", dur, genTime, rtf)
            player.loadAndPlay(
                track: AudioTrack(title: "Multi-Speaker Dialogue", subtitle: sub, url: outFile, wavPath: outFile.path),
                autoPlay: true
            )
            statusBanner = "Rendered \(turns) turns (\(String(format: "%.1fs", dur)))"
        } catch WorkerClientError.cancelled {
            stopElapsedTimer()
            isGenerating = false
            try? FileManager.default.removeItem(at: outFile)
            statusBanner = "Dialogue cancelled."
        } catch {
            stopElapsedTimer()
            isGenerating = false
            try? FileManager.default.removeItem(at: outFile)
            studioError = error.localizedDescription
        }
    }

    func cancelGeneration() {
        guard isGenerating else { return }
        progress.message = "Cancelling..."
        worker.sendCancel()
    }

    func playHistoryItem(_ item: GenerationHistoryItem) {
        let url = URL(fileURLWithPath: item.wavPath)
        guard FileManager.default.fileExists(atPath: item.wavPath) else {
            studioError = "Audio file missing at \(item.wavPath)"
            return
        }
        let sub = String(format: "%.1fs · %.2fs gen (%.1f× RT)", item.durationSeconds, item.generationTimeSeconds, item.rtf)
        player.loadAndPlay(
            track: AudioTrack(title: item.voiceName, subtitle: sub, url: url, wavPath: item.wavPath),
            autoPlay: true
        )
    }

    func deleteHistoryItem(_ item: GenerationHistoryItem, deleteFile: Bool = true) {
        history.removeAll { $0.id == item.id }
        persistHistory()
        if deleteFile {
            try? FileManager.default.removeItem(atPath: item.wavPath)
        }
    }

    func exportWavWithPanel(sourceWavPath: String, suggestedName: String = "zalvik-voiceover.wav") {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.wav]
        panel.nameFieldStringValue = suggestedName.hasSuffix(".wav") ? suggestedName : "\(suggestedName).wav"
        panel.directoryURL = effectiveOutputDirectory
        if panel.runModal() == .OK, let dest = panel.url {
            do {
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.copyItem(atPath: sourceWavPath, toPath: dest.path)
                statusBanner = "Exported WAV to \(dest.lastPathComponent)"
            } catch {
                studioError = "WAV export failed: \(error.localizedDescription)"
            }
        }
    }

    func exportCompressedWithPanel(sourceWavPath: String, format: String, suggestedName: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format == "m4a" ? .mpeg4Audio : .mp3]
        panel.nameFieldStringValue = suggestedName.hasSuffix(".\(format)") ? suggestedName : "\(suggestedName).\(format)"
        panel.directoryURL = effectiveOutputDirectory
        if panel.runModal() == .OK, let dest = panel.url {
            isExporting = true
            Task {
                defer { isExporting = false }
                do {
                    _ = try await worker.call(
                        op: "export_audio",
                        params: [
                            "wav_path": sourceWavPath,
                            "out_path": dest.path,
                            "format": format,
                            "bitrate": settings.mp3Bitrate,
                        ]
                    )
                    statusBanner = "Exported \(format.uppercased()) to \(dest.lastPathComponent)"
                } catch {
                    studioError = "Export failed: \(error.localizedDescription)"
                }
            }
        }
    }

    func chooseOutputDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = effectiveOutputDirectory
        if panel.runModal() == .OK, let url = panel.url {
            settings.outputDirectoryPath = url.path
            persistSettings()
        }
    }

    func refreshLogs() {
        guard let txt = try? String(contentsOf: logURL, encoding: .utf8) else {
            backendLogs = "No backend logs yet."
            return
        }
        backendLogs = txt.split(separator: "\n", omittingEmptySubsequences: false).suffix(120).joined(separator: "\n")
    }

    func startElapsedTimer() {
        stopElapsedTimer()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let start = self.generationStartDate else { return }
                self.elapsedSeconds = Date().timeIntervalSince(start)
            }
        }
    }

    func stopElapsedTimer() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
    }

    static let supportedLanguages: [String] = [
        "Auto-Detect", "English", "Hindi", "Hinglish", "Spanish", "French", "German",
        "Japanese", "Chinese", "Korean", "Portuguese", "Italian", "Arabic", "Russian",
    ]

    static let kittenVoices: [String] = ["Bella", "Jasper", "Luna", "Bruno", "Rosie", "Hugo", "Kiki", "Leo"]

    static func mapLanguageCode(_ name: String) -> String {
        switch name {
        case "Auto-Detect": return "None"
        case "English": return "en"
        case "Hindi": return "hi"
        case "Hinglish": return "hinglish"
        case "Spanish": return "es"
        case "French": return "fr"
        case "German": return "de"
        case "Japanese": return "ja"
        case "Chinese": return "zh"
        case "Korean": return "ko"
        case "Portuguese": return "pt"
        case "Italian": return "it"
        case "Arabic": return "ar"
        case "Russian": return "ru"
        default: return "None"
        }
    }
}
