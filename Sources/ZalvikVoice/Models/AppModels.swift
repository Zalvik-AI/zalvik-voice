import Foundation

enum NavigationTab: String, CaseIterable, Identifiable {
    case home = "Overview"
    case studio = "Speech & Dialogue"
    case voices = "Voice Cloning"
    case gallery = "Voice Design & Gallery"
    case audiobook = "Audiobook & Batch"
    case transcribeDub = "Video Dubbing & Subtitles"
    case tools = "Audio Editor, Stems & FX"
    case dictation = "Voice Convert & Dictate"
    case history = "Voices & Audio Files"
    case projects = "Projects, Templates & Glossary"
    case networkApi = "Infrastructure, Workers & API"
    case settings = "Settings"

    var id: String { rawValue }

    var section: String {
        switch self {
        case .home: return "Home"
        case .studio, .voices, .gallery, .audiobook: return "Create"
        case .transcribeDub, .tools, .dictation: return "Audio and video"
        case .history, .projects: return "Library"
        case .networkApi: return "Infrastructure"
        case .settings: return "Settings"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .studio: return "waveform"
        case .voices: return "person.wave.2"
        case .gallery: return "sparkles.rectangle.stack"
        case .audiobook: return "book.closed"
        case .transcribeDub: return "captions.bubble"
        case .tools: return "slider.horizontal.3"
        case .dictation: return "mic.badge.plus"
        case .history: return "clock.arrow.circlepath"
        case .projects: return "folder"
        case .networkApi: return "server.rack"
        case .settings: return "gearshape"
        }
    }
}

enum StudioEngineChoice: String, CaseIterable, Identifiable, Codable {
    case omnivoiceClone = "Cloned Voice"
    case omnivoiceDesign = "Voice Design"
    case kittenPreset = "KittenTTS (Apache-2.0)"

    var id: String { rawValue }
}

enum QualityTier: String, CaseIterable, Identifiable, Codable {
    case fast = "Fast"
    case balanced = "Balanced"
    case quality = "Quality"
    case max = "Max"

    var id: String { rawValue }

    var rank: Int {
        switch self {
        case .fast: return 1
        case .balanced: return 2
        case .quality: return 3
        case .max: return 4
        }
    }

    var subtitle: String {
        switch self {
        case .fast: return "~0.32 GB · KittenTTS (Apache-2.0) + Whisper Tiny · Unlocks Fast mode"
        case .balanced: return "~3.44 GB · + OmniVoice 0.6B Cloning (16-step) · Unlocks Fast & Balanced"
        case .quality: return "~4.08 GB · + Parakeet TDT v3 ASR (32-step Studio) · Unlocks Fast, Balanced & Quality"
        case .max: return "~9.33 GB · + Whisper Large-v3 + NLLB 200-Lang Dubbing · Unlocks all 4 modes"
        }
    }

    var defaultSteps: Int {
        switch self {
        case .fast: return 12
        case .balanced: return 16
        case .quality: return 32
        case .max: return 40
        }
    }

    var targetRepoIds: [String] {
        switch self {
        case .fast:
            return ["KittenML/kitten-tts-mini-0.8", "csukuangfj/sherpa-onnx-whisper-tiny"]
        case .balanced:
            return ["KittenML/kitten-tts-mini-0.8", "csukuangfj/sherpa-onnx-whisper-tiny", "k2-fsa/OmniVoice"]
        case .quality:
            return [
                "KittenML/kitten-tts-mini-0.8",
                "csukuangfj/sherpa-onnx-whisper-tiny",
                "k2-fsa/OmniVoice",
                "csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8",
            ]
        case .max:
            return [
                "KittenML/kitten-tts-mini-0.8",
                "csukuangfj/sherpa-onnx-whisper-tiny",
                "k2-fsa/OmniVoice",
                "csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8",
                "Systran/faster-whisper-large-v3",
                "facebook/nllb-200-distilled-600M",
            ]
        }
    }
}

enum StudioFxPreset: String, CaseIterable, Identifiable, Codable {
    case studioClean = "studio_clean"
    case broadcastWarm = "broadcast_warm"
    case podcastCrisp = "podcast_crisp"
    case airyBright = "airy_bright"
    case vintageRadio = "vintage_radio"
    case raw = "raw"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .studioClean: return "Studio Clean"
        case .broadcastWarm: return "Broadcast Warm"
        case .podcastCrisp: return "Podcast Crisp"
        case .airyBright: return "Airy Presence"
        case .vintageRadio: return "Vintage Radio"
        case .raw: return "Raw Unprocessed"
        }
    }
}

struct GalleryVoice: Identifiable, Hashable {
    let id: String
    let name: String
    let category: String
    let language: String
    let engine: StudioEngineChoice
    let kittenVoice: String?
    let instruct: String?
    let sampleLine: String
    let commercialSafe: Bool
    let tags: [String]
}

struct DiscoveredModelInfo: Codable, Identifiable, Equatable {
    let id: String
    let repoId: String
    let name: String
    let role: String
    let engine: String
    let snapshotPath: String?
    let extraPath: String?
    let sizeMb: Double
    let expectedSizeMb: Double
    let ready: Bool
    let commercialOk: Bool
    let license: String
    let notes: String

    enum CodingKeys: String, CodingKey {
        case id, name, role, engine, ready, license, notes
        case repoId = "repo_id"
        case snapshotPath = "snapshot_path"
        case extraPath = "extra_path"
        case sizeMb = "size_mb"
        case expectedSizeMb = "expected_size_mb"
        case commercialOk = "commercial_ok"
    }
}

struct ServerStatus: Codable, Equatable {
    var running: Bool = false
    var host: String = "127.0.0.1"
    var port: Int = 8765
    var authRequired: Bool = false
    var localUrl: String = "http://127.0.0.1:8765"
    var lanUrl: String?

    enum CodingKeys: String, CodingKey {
        case running, host, port
        case authRequired = "auth_required"
        case localUrl = "local_url"
        case lanUrl = "lan_url"
    }
}

struct WorkerStatus: Codable, Equatable {
    var ttsLoaded: Bool = false
    var kittenLoaded: Bool = false
    var precision: String = "bfloat16"
    var modelDir: String?
    var loadTimeS: Double?
    var lowMemoryMode: Bool = true
    var idleUnloadS: Int = 300
    var rssMb: Double = 0
    var peakRssMb: Double = 0
    var mlxActiveMb: Double = 0
    var mlxPeakMb: Double = 0
    var freeDiskGb: Double = 0
    var busy: Bool = false
    var activeTasks: Int = 0
    var server: ServerStatus = ServerStatus()

    enum CodingKeys: String, CodingKey {
        case precision, busy, server
        case ttsLoaded = "tts_loaded"
        case kittenLoaded = "kitten_loaded"
        case modelDir = "model_dir"
        case loadTimeS = "load_time_s"
        case lowMemoryMode = "low_memory_mode"
        case idleUnloadS = "idle_unload_s"
        case rssMb = "rss_mb"
        case peakRssMb = "peak_rss_mb"
        case mlxActiveMb = "mlx_active_mb"
        case mlxPeakMb = "mlx_peak_mb"
        case freeDiskGb = "free_disk_gb"
        case activeTasks = "active_tasks"
    }
}

struct RemoteWorkerInfo: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var url: String
    var authToken: String
    var deviceSummary: String
    var gpuMemMb: Double
    var ramGb: Double
    var models: [String]
    var priority: Int
    var concurrencyLimit: Int
    var status: String
    var lastLatencyMs: Double?
    var activeJobs: Int
    var lastError: String

    enum CodingKeys: String, CodingKey {
        case id, name, url, models, priority, status
        case authToken = "auth_token"
        case deviceSummary = "device_summary"
        case gpuMemMb = "gpu_mem_mb"
        case ramGb = "ram_gb"
        case concurrencyLimit = "concurrency_limit"
        case lastLatencyMs = "last_latency_ms"
        case activeJobs = "active_jobs"
        case lastError = "last_error"
    }
}

struct BackendTaskItem: Codable, Identifiable, Equatable {
    let id: String
    let op: String
    let status: String
    let progress: Double
    let message: String
    let startedAt: Double
    let updatedAt: Double

    enum CodingKeys: String, CodingKey {
        case id, op, status, progress, message
        case startedAt = "started_at"
        case updatedAt = "updated_at"
    }
}

struct ComputeDevicesReport: Codable, Equatable {
    let os: String
    let arch: String
    let pythonVersion: String
    let pythonExecutable: String
    let cpuCores: Int
    let systemRamGb: Double
    let mlxAvailable: Bool
    let mpsAvailable: Bool
    let cudaAvailable: Bool
    let rocmAvailable: Bool
    let gpuMemMb: Double
    let activeDevice: String

    enum CodingKeys: String, CodingKey {
        case os, arch
        case pythonVersion = "python_version"
        case pythonExecutable = "python_executable"
        case cpuCores = "cpu_cores"
        case systemRamGb = "system_ram_gb"
        case mlxAvailable = "mlx_available"
        case mpsAvailable = "mps_available"
        case cudaAvailable = "cuda_available"
        case rocmAvailable = "rocm_available"
        case gpuMemMb = "gpu_mem_mb"
        case activeDevice = "active_device"
    }
}

struct DiagnosticsReport: Codable, Equatable {
    let hardware: ComputeDevicesReport
    let packages: [String: String]
    let ffmpegPath: String?
    let ffmpegVersion: String?
    let hfHubDir: String
    let hfHubExists: Bool
    let appSupportWritable: Bool
    let freeDiskGb: Double

    enum CodingKeys: String, CodingKey {
        case hardware, packages
        case ffmpegPath = "ffmpeg_path"
        case ffmpegVersion = "ffmpeg_version"
        case hfHubDir = "hf_hub_dir"
        case hfHubExists = "hf_hub_exists"
        case appSupportWritable = "app_support_writable"
        case freeDiskGb = "free_disk_gb"
    }
}

struct TimelineClipItem: Identifiable, Equatable {
    let id: String = UUID().uuidString
    var title: String
    var wavPath: String
    var startS: Double
    var gainDb: Double
}

struct BatchQueueLineItem: Identifiable, Equatable {
    let id: String = UUID().uuidString
    var text: String
    var status: String = "Queued"
    var wavPath: String?
}

struct DiscoveryReport: Codable {
    let hfHubDir: String
    let tts: DiscoveredModelInfo?
    let ttsModels: [DiscoveredModelInfo]
    let asrModels: [DiscoveredModelInfo]
    let translationModels: [DiscoveredModelInfo]
    let ffmpegPath: String?
    let status: WorkerStatus?

    enum CodingKeys: String, CodingKey {
        case tts, status
        case hfHubDir = "hf_hub_dir"
        case ttsModels = "tts_models"
        case asrModels = "asr_models"
        case translationModels = "translation_models"
        case ffmpegPath = "ffmpeg_path"
    }

    var allModels: [DiscoveredModelInfo] {
        ttsModels + asrModels + translationModels
    }
}

struct VoiceProfile: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var language: String
    var refText: String
    var sourceAudioPath: String
    var previewWavPath: String
    var promptNpzPath: String
    var durationSeconds: Double
    var authorizedConsent: Bool
    var createdAt: Date
    var notes: String
}

struct PronunciationRule: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var term: String
    var replacement: String
    var caseSensitive: Bool = false

    func toDict() -> [String: Any] {
        ["term": term, "replacement": replacement, "case_sensitive": caseSensitive]
    }
}

struct ZalvikProject: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var name: String
    var description: String
    var createdAt: Date = Date()
}

struct GenerationHistoryItem: Codable, Identifiable, Equatable {
    let id: String
    let text: String
    let modeLabel: String
    let voiceName: String
    let instruct: String?
    let language: String
    let wavPath: String
    let durationSeconds: Double
    let generationTimeSeconds: Double
    let rtf: Double
    let chunks: Int
    let steps: Int
    let speed: Double
    let guidanceScale: Double
    let seed: Int?
    let projectId: String?
    let createdAt: Date

    init(
        id: String,
        text: String,
        modeLabel: String,
        voiceName: String,
        instruct: String?,
        language: String,
        wavPath: String,
        durationSeconds: Double,
        generationTimeSeconds: Double,
        rtf: Double,
        chunks: Int,
        steps: Int,
        speed: Double,
        guidanceScale: Double,
        seed: Int?,
        projectId: String? = nil,
        createdAt: Date
    ) {
        self.id = id
        self.text = text
        self.modeLabel = modeLabel
        self.voiceName = voiceName
        self.instruct = instruct
        self.language = language
        self.wavPath = wavPath
        self.durationSeconds = durationSeconds
        self.generationTimeSeconds = generationTimeSeconds
        self.rtf = rtf
        self.chunks = chunks
        self.steps = steps
        self.speed = speed
        self.guidanceScale = guidanceScale
        self.seed = seed
        self.projectId = projectId
        self.createdAt = createdAt
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        text = try c.decode(String.self, forKey: .text)
        modeLabel = try c.decode(String.self, forKey: .modeLabel)
        voiceName = try c.decode(String.self, forKey: .voiceName)
        instruct = try c.decodeIfPresent(String.self, forKey: .instruct)
        language = try c.decode(String.self, forKey: .language)
        wavPath = try c.decode(String.self, forKey: .wavPath)
        durationSeconds = try c.decode(Double.self, forKey: .durationSeconds)
        generationTimeSeconds = try c.decode(Double.self, forKey: .generationTimeSeconds)
        rtf = try c.decode(Double.self, forKey: .rtf)
        chunks = try c.decode(Int.self, forKey: .chunks)
        steps = try c.decode(Int.self, forKey: .steps)
        speed = try c.decode(Double.self, forKey: .speed)
        guidanceScale = try c.decode(Double.self, forKey: .guidanceScale)
        seed = try c.decodeIfPresent(Int.self, forKey: .seed)
        projectId = try c.decodeIfPresent(String.self, forKey: .projectId)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
    }
}

struct SubtitleSegment: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var start: Double
    var end: Double
    var text: String
    var translatedText: String = ""

    enum CodingKeys: String, CodingKey {
        case start, end, text
    }
}

struct AudiobookChapter: Identifiable, Equatable {
    let id: String = UUID().uuidString
    var title: String
    var text: String
    var voiceAssignment: String = "" // "" = active Studio voice, or profileId, or "kitten:Jasper"
    var wavPath: String?
    var durationSeconds: Double = 0
    var status: String = "Pending" // Pending | Rendering | Ready | Error
}

struct BatchDubItem: Identifiable, Equatable {
    let id: String = UUID().uuidString
    let sourcePath: String
    var fileName: String { URL(fileURLWithPath: sourcePath).lastPathComponent }
    var status: String = "Queued"
    var outputWavPath: String?
    var outputVideoPath: String?
    var errorMessage: String?
}

struct AudioQcReport: Codable, Equatable {
    let rmsDb: Double
    let peakDb: Double
    let clippingDetected: Bool
    let silenceRatio: Double
    let qcGrade: String

    enum CodingKeys: String, CodingKey {
        case rmsDb = "rms_db"
        case peakDb = "peak_db"
        case clippingDetected = "clipping_detected"
        case silenceRatio = "silence_ratio"
        case qcGrade = "qc_grade"
    }
}

struct VoiceAnalysisReport: Codable {
    let durationS: Double
    let sampleRate: Int
    let rmsDb: Double
    let peakDb: Double
    let speechActivity: Double
    let estimatedF0Hz: Double
    let pitchLabel: String
    let genderHint: String
    let toneDescriptor: String
    let suggestedInstruct: String
    let transcript: String?

    enum CodingKeys: String, CodingKey {
        case transcript
        case durationS = "duration_s"
        case sampleRate = "sample_rate"
        case rmsDb = "rms_db"
        case peakDb = "peak_db"
        case speechActivity = "speech_activity"
        case estimatedF0Hz = "estimated_f0_hz"
        case pitchLabel = "pitch_label"
        case genderHint = "gender_hint"
        case toneDescriptor = "tone_descriptor"
        case suggestedInstruct = "suggested_instruct"
    }
}

struct AppSettings: Codable, Equatable {
    var hasCompletedSetup: Bool = false
    var qualityTier: QualityTier = .balanced
    var themeMode: ThemeMode = .system
    var highContrastMode: Bool = false
    var reduceMotionMode: Bool = false
    var uiTextScale: Double = 1.0
    var selectedAsrModelId: String = "sherpa-parakeet-v3"
    var mlxPrecision: String = "bfloat16"
    var lowMemoryMode: Bool = true
    var idleUnloadSeconds: Int = 300
    var masterAudio: Bool = true
    var autoTrimSilence: Bool = true
    var fxPreset: String = StudioFxPreset.studioClean.rawValue
    var pitchSemitones: Double = 0.0
    var outputDirectoryPath: String = ""
    var exportFormat: String = "mp3"
    var mp3Bitrate: String = "192k"
    var defaultSteps: Int = 32
    var defaultSpeed: Double = 1.0
    var defaultGuidance: Double = 2.0
    var customPythonPath: String = ""
    var updateFeedUrl: String = "https://zalvik-voice.vercel.app/releases.json"
    var autoCheckUpdates: Bool = false
    var serverPort: Int = 8765
    var serverAllowLan: Bool = false
    var serverAuthToken: String = ""
    var externalApiEnabled: Bool = false
    var externalApiBaseUrl: String = ""
    var externalApiKey: String = ""
    var externalApiModel: String = ""
    var watchFolderEnabled: Bool = false
    var watchFolderPath: String = ""
    var webhookEnabled: Bool = false
    var webhookUrl: String = ""
    var remoteWorkerEnabled: Bool = false
    var remoteWorkerUrl: String = ""
    var activeProjectId: String = "default"

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hasCompletedSetup = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedSetup) ?? false
        qualityTier = (try? c.decodeIfPresent(QualityTier.self, forKey: .qualityTier)) ?? .balanced
        themeMode = (try? c.decodeIfPresent(ThemeMode.self, forKey: .themeMode)) ?? .system
        highContrastMode = try c.decodeIfPresent(Bool.self, forKey: .highContrastMode) ?? false
        reduceMotionMode = try c.decodeIfPresent(Bool.self, forKey: .reduceMotionMode) ?? false
        uiTextScale = try c.decodeIfPresent(Double.self, forKey: .uiTextScale) ?? 1.0
        selectedAsrModelId = try c.decodeIfPresent(String.self, forKey: .selectedAsrModelId) ?? "sherpa-parakeet-v3"
        mlxPrecision = try c.decodeIfPresent(String.self, forKey: .mlxPrecision) ?? "bfloat16"
        lowMemoryMode = try c.decodeIfPresent(Bool.self, forKey: .lowMemoryMode) ?? true
        idleUnloadSeconds = try c.decodeIfPresent(Int.self, forKey: .idleUnloadSeconds) ?? 300
        masterAudio = try c.decodeIfPresent(Bool.self, forKey: .masterAudio) ?? true
        autoTrimSilence = try c.decodeIfPresent(Bool.self, forKey: .autoTrimSilence) ?? true
        fxPreset = try c.decodeIfPresent(String.self, forKey: .fxPreset) ?? StudioFxPreset.studioClean.rawValue
        pitchSemitones = try c.decodeIfPresent(Double.self, forKey: .pitchSemitones) ?? 0.0
        outputDirectoryPath = try c.decodeIfPresent(String.self, forKey: .outputDirectoryPath) ?? ""
        exportFormat = try c.decodeIfPresent(String.self, forKey: .exportFormat) ?? "mp3"
        mp3Bitrate = try c.decodeIfPresent(String.self, forKey: .mp3Bitrate) ?? "192k"
        defaultSteps = try c.decodeIfPresent(Int.self, forKey: .defaultSteps) ?? 32
        defaultSpeed = try c.decodeIfPresent(Double.self, forKey: .defaultSpeed) ?? 1.0
        defaultGuidance = try c.decodeIfPresent(Double.self, forKey: .defaultGuidance) ?? 2.0
        customPythonPath = try c.decodeIfPresent(String.self, forKey: .customPythonPath) ?? ""
        updateFeedUrl = try c.decodeIfPresent(String.self, forKey: .updateFeedUrl) ?? "https://zalvik-voice.vercel.app/releases.json"
        autoCheckUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoCheckUpdates) ?? false
        serverPort = try c.decodeIfPresent(Int.self, forKey: .serverPort) ?? 8765
        serverAllowLan = try c.decodeIfPresent(Bool.self, forKey: .serverAllowLan) ?? false
        serverAuthToken = try c.decodeIfPresent(String.self, forKey: .serverAuthToken) ?? ""
        externalApiEnabled = try c.decodeIfPresent(Bool.self, forKey: .externalApiEnabled) ?? false
        externalApiBaseUrl = try c.decodeIfPresent(String.self, forKey: .externalApiBaseUrl) ?? ""
        externalApiKey = try c.decodeIfPresent(String.self, forKey: .externalApiKey) ?? ""
        externalApiModel = try c.decodeIfPresent(String.self, forKey: .externalApiModel) ?? ""
        watchFolderEnabled = try c.decodeIfPresent(Bool.self, forKey: .watchFolderEnabled) ?? false
        watchFolderPath = try c.decodeIfPresent(String.self, forKey: .watchFolderPath) ?? ""
        webhookEnabled = try c.decodeIfPresent(Bool.self, forKey: .webhookEnabled) ?? false
        webhookUrl = try c.decodeIfPresent(String.self, forKey: .webhookUrl) ?? ""
        remoteWorkerEnabled = try c.decodeIfPresent(Bool.self, forKey: .remoteWorkerEnabled) ?? false
        remoteWorkerUrl = try c.decodeIfPresent(String.self, forKey: .remoteWorkerUrl) ?? ""
        activeProjectId = try c.decodeIfPresent(String.self, forKey: .activeProjectId) ?? "default"
    }
}

struct SynthesisProgress: Equatable {
    var stage: String = ""
    var message: String = "Preparing..."
    var percent: Double = 0
    var chunk: Int = 0
    var totalChunks: Int = 1
}

struct TranscriptionResult: Codable {
    let text: String
    let language: String
    let modelId: String
    let modelName: String
    let elapsedS: Double
    let autoTrimmed: Bool
    let clipStartS: Double
    let clipEndS: Double
    let originalDurationS: Double
    let segments: [SubtitleSegment]?
    let srt: String?
    let vtt: String?

    enum CodingKeys: String, CodingKey {
        case text, language, srt, vtt, segments
        case modelId = "model_id"
        case modelName = "model_name"
        case elapsedS = "elapsed_s"
        case autoTrimmed = "auto_trimmed"
        case clipStartS = "clip_start_s"
        case clipEndS = "clip_end_s"
        case originalDurationS = "original_duration_s"
    }
}

struct AudioTrack: Equatable {
    let title: String
    let subtitle: String
    let url: URL
    let wavPath: String
}

struct ReleaseManifest: Codable, Equatable {
    let version: String
    let build: Int
    let publishedAt: String
    let notes: [String]
    let dmgUrl: String
    let sha256: String?
    let minMacos: String?

    enum CodingKeys: String, CodingKey {
        case version, build, notes, sha256
        case publishedAt = "published_at"
        case dmgUrl = "dmg_url"
        case minMacos = "min_macos"
    }
}
