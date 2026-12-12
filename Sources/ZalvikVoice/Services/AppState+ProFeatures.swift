import AppKit
import Foundation

extension AppState {
    // MARK: - Projects

    func persistProjects() {
        if let data = try? JSONEncoder().encode(projects) {
            try? data.write(to: projectsURL)
        }
    }

    func createProject(name: String, description: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let proj = ZalvikProject(name: clean, description: description.trimmingCharacters(in: .whitespacesAndNewlines))
        projects.insert(proj, at: 0)
        settings.activeProjectId = proj.id
        persistProjects()
        persistSettings()
    }

    func deleteProject(_ project: ZalvikProject) {
        guard project.id != "default" else { return }
        projects.removeAll { $0.id == project.id }
        if settings.activeProjectId == project.id {
            settings.activeProjectId = "default"
            persistSettings()
        }
        persistProjects()
    }

    // MARK: - Curated Voice Gallery (Commercial Presets + Designed Archetypes)

    static let voiceGalleryCatalog: [GalleryVoice] = [
        GalleryVoice(
            id: "kitten-jasper",
            name: "Jasper · Executive Male",
            category: "Commercial",
            language: "English",
            engine: .kittenPreset,
            kittenVoice: "Jasper",
            instruct: nil,
            sampleLine: "Welcome to Zalvik Voice. Local speech synthesis engineered for total creative ownership.",
            commercialSafe: true,
            tags: ["Apache-2.0", "Clear", "Corporate"]
        ),
        GalleryVoice(
            id: "kitten-bella",
            name: "Bella · Confident Host",
            category: "Commercial",
            language: "English",
            engine: .kittenPreset,
            kittenVoice: "Bella",
            instruct: nil,
            sampleLine: "Hello and welcome back. Today we are exploring zero-latency workflows on Apple Silicon.",
            commercialSafe: true,
            tags: ["Apache-2.0", "Podcast", "Warm"]
        ),
        GalleryVoice(
            id: "kitten-luna",
            name: "Luna · Calm Narrator",
            category: "Commercial",
            language: "English",
            engine: .kittenPreset,
            kittenVoice: "Luna",
            instruct: nil,
            sampleLine: "Breathe steadily and notice how calm, unhurried pacing changes every listener's experience.",
            commercialSafe: true,
            tags: ["Apache-2.0", "Calm", "Audiobook"]
        ),
        GalleryVoice(
            id: "kitten-bruno",
            name: "Bruno · Deep Announcer",
            category: "Commercial",
            language: "English",
            engine: .kittenPreset,
            kittenVoice: "Bruno",
            instruct: nil,
            sampleLine: "In a world flooded with cloud subscriptions, everything you need stays right on your desk.",
            commercialSafe: true,
            tags: ["Apache-2.0", "Deep", "Trailer"]
        ),
        GalleryVoice(
            id: "kitten-rosie",
            name: "Rosie · Friendly Tutorial",
            category: "Commercial",
            language: "English",
            engine: .kittenPreset,
            kittenVoice: "Rosie",
            instruct: nil,
            sampleLine: "Step one: pick your voice tier, adjust mastering warmth, and hit generate in one click.",
            commercialSafe: true,
            tags: ["Apache-2.0", "Tutorial", "Bright"]
        ),
        GalleryVoice(
            id: "kitten-hugo",
            name: "Hugo · Documentary Lead",
            category: "Commercial",
            language: "English",
            engine: .kittenPreset,
            kittenVoice: "Hugo",
            instruct: nil,
            sampleLine: "Miles below the arctic ice shelf, automated sensors track tides across centuries.",
            commercialSafe: true,
            tags: ["Apache-2.0", "Documentary", "Balanced"]
        ),
        GalleryVoice(
            id: "kitten-kiki",
            name: "Kiki · Expressive Creator",
            category: "Commercial",
            language: "English",
            engine: .kittenPreset,
            kittenVoice: "Kiki",
            instruct: nil,
            sampleLine: "Alright! Let's break down three hidden shortcuts that speed up production every morning.",
            commercialSafe: true,
            tags: ["Apache-2.0", "Upbeat", "YouTube"]
        ),
        GalleryVoice(
            id: "kitten-leo",
            name: "Leo · News Anchor",
            category: "Commercial",
            language: "English",
            engine: .kittenPreset,
            kittenVoice: "Leo",
            instruct: nil,
            sampleLine: "Good evening. Open-source speech synthesis reaches near-realtime performance on consumer laptops.",
            commercialSafe: true,
            tags: ["Apache-2.0", "Crisp", "News"]
        ),
        // Curated Designed Persona Archetypes (OmniVoice MLX)
        GalleryVoice(
            id: "design-storyteller",
            name: "The Storyteller · Warm Fiction",
            category: "Audiobook",
            language: "English",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "male, middle-aged, low pitch, american accent",
            sampleLine: "The lantern flickered once against the cobblestone wall before footsteps echoed down the alley.",
            commercialSafe: false,
            tags: ["OmniVoice", "Fiction", "Baritone"]
        ),
        GalleryVoice(
            id: "design-british-curious",
            name: "Julian · British Documentary",
            category: "Documentary",
            language: "English",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "male, middle-aged, moderate pitch, british accent",
            sampleLine: "Observe the geometry of these acoustics: every chamber shapes timber into resonance.",
            commercialSafe: false,
            tags: ["OmniVoice", "British", "BBC Style"]
        ),
        GalleryVoice(
            id: "design-hindi-host",
            name: "Aarav · Conversational Hindi",
            category: "Multilingual",
            language: "Hindi",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "male, young adult, moderate pitch, indian accent",
            sampleLine: "नमस्ते दोस्तों, आज हम देखेंगे कि बिना किसी इंटरनेट के लोकल एआई वॉइस कैसे काम करती है।",
            commercialSafe: false,
            tags: ["OmniVoice", "Hindi", "Natural"]
        ),
        GalleryVoice(
            id: "design-hinglish-creator",
            name: "Ria · Hinglish Code-Switch",
            category: "Multilingual",
            language: "Hinglish",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "female, young adult, moderate pitch, indian accent",
            sampleLine: "Hello dosto! Aaj hum local AI voice studio testing कर रहे हैं — zero cloud, full privacy on Apple Silicon.",
            commercialSafe: false,
            tags: ["OmniVoice", "Hinglish", "Code-Switched"]
        ),
        GalleryVoice(
            id: "design-hindi-narrator",
            name: "Ananya · Poetic Hindi Host",
            category: "Multilingual",
            language: "Hindi",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "female, young adult, moderate pitch, indian accent",
            sampleLine: "कहानियाँ सिर्फ शब्दों से नहीं, बल्कि सही ठहराव और भावनात्मक आवाज़ से जीवंत होती हैं।",
            commercialSafe: false,
            tags: ["OmniVoice", "Hindi", "Story"]
        ),
        GalleryVoice(
            id: "design-asmr-whisper",
            name: "Nocturne · Intimate Whisper",
            category: "Mood",
            language: "English",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "female, young adult, soft low pitch, whisper",
            sampleLine: "Close your eyes for a moment and listen quietly as the rain taps softly outside.",
            commercialSafe: false,
            tags: ["OmniVoice", "Whisper", "ASMR"]
        ),
        GalleryVoice(
            id: "design-trailer-titan",
            name: "Titan · Cinema Trailer",
            category: "Mood",
            language: "English",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "male, elderly, very low pitch, american accent",
            sampleLine: "One machine. Zero cloud dependencies. Everything changes tonight.",
            commercialSafe: false,
            tags: ["OmniVoice", "Cinema", "Gravel"]
        ),
        GalleryVoice(
            id: "design-irish-folk",
            name: "Maeve · Irish Essayist",
            category: "Audiobook",
            language: "English",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "female, middle-aged, moderate pitch, irish accent",
            sampleLine: "Along the western cliffs, morning mist rises long before the harbors awaken.",
            commercialSafe: false,
            tags: ["OmniVoice", "Irish", "Warm"]
        ),
        GalleryVoice(
            id: "design-aussie-tech",
            name: "Lachlan · Startup Explainer",
            category: "Podcast",
            language: "English",
            engine: .omnivoiceDesign,
            kittenVoice: nil,
            instruct: "male, young adult, moderate pitch, australian accent",
            sampleLine: "Hey everyone, let's ship locally on Metal GPU without paying per-character API tolls.",
            commercialSafe: false,
            tags: ["OmniVoice", "Australian", "Upbeat"]
        ),
    ]

    func useGalleryVoiceInStudio(_ gv: GalleryVoice) {
        isDialogueMode = false
        engineChoice = gv.engine
        selectedLanguage = gv.language
        if let kv = gv.kittenVoice {
            kittenVoice = kv
        }
        if let inst = gv.instruct {
            applyDesignInstruct(inst)
        }
        selectedTab = .studio
    }

    func applyDesignInstruct(_ instruct: String) {
        let lower = instruct.lowercased()
        designGender = lower.contains("female") ? "female" : (lower.contains("male") ? "male" : "Auto")
        designAge = ["child", "teenager", "young adult", "middle-aged", "elderly"].first { lower.contains($0) } ?? "Auto"
        designPitch = ["very low pitch", "low pitch", "moderate pitch", "high pitch", "very high pitch"].first { lower.contains($0) } ?? "Auto"
        designStyle = lower.contains("whisper") ? "whisper" : "Normal"
        designAccent = ["american accent", "british accent", "australian accent", "indian accent", "canadian accent", "irish accent"].first { lower.contains($0) } ?? "Auto"
    }

    func auditionGalleryVoice(_ gv: GalleryVoice) async {
        guard workerReady, !isGenerating else { return }
        isGenerating = true
        progress = SynthesisProgress(stage: "audition", message: "Auditioning \(gv.name)...", percent: 25)
        let tmpOut = defaultOutputsDir.appendingPathComponent("audition-\(gv.id).wav")
        defer { isGenerating = false }

        var params: [String: Any] = [
            "text": gv.sampleLine,
            "output_wav_path": tmpOut.path,
            "language": Self.mapLanguageCode(gv.language),
            "num_steps": min(steps, 20),
            "speed": 1.0,
            "master_audio": true,
            "fx_preset": settings.fxPreset,
        ]
        if gv.engine == .kittenPreset {
            params["engine_id"] = "kitten-tts-mini"
            params["kitten_voice"] = gv.kittenVoice ?? "Jasper"
        } else {
            params["engine_id"] = "omnivoice-mlx"
            params["instruct"] = gv.instruct ?? "male, middle-aged, low pitch"
        }
        do {
            let res = try await worker.call(op: "synthesize", params: params) { [weak self] p in self?.progress = p }
            let dur = res["duration_s"] as? Double ?? 0
            player.loadAndPlay(
                track: AudioTrack(title: gv.name, subtitle: String(format: "Gallery audition · %.1fs", dur), url: tmpOut, wavPath: tmpOut.path),
                autoPlay: true
            )
            statusBanner = "Auditioned \(gv.name)"
        } catch {
            studioError = error.localizedDescription
        }
    }

    // MARK: - Voice Profiler (Acoustic Analysis)

    func analyzeVoiceFile(
        path: String,
        includeTranscript: Bool = true,
        language: String? = nil,
        startS: Double? = nil,
        endS: Double? = nil
    ) async throws -> VoiceAnalysisReport {
        var params: [String: Any] = [
            "source_path": path,
            "transcribe": includeTranscript && hasReadyAsr,
            "asr_model_id": settings.selectedAsrModelId,
        ]
        if let lang = language?.trimmingCharacters(in: .whitespacesAndNewlines), !lang.isEmpty {
            params["language"] = lang
        }
        if let startS { params["start_s"] = startS }
        if let endS { params["end_s"] = endS }
        let dict = try await worker.call(op: "analyze_voice", params: params)
        guard let rep = WorkerClient.decode(VoiceAnalysisReport.self, from: dict) else {
            throw WorkerClientError.remoteError("Invalid acoustic analysis payload.")
        }
        return rep
    }

    // MARK: - Audio Mastering & Pitch FX Workbench

    func applyAudioFx(
        sourcePath: String,
        preset: StudioFxPreset,
        highpassHz: Int,
        warmthDb: Double,
        clarityDb: Double,
        pitchSemitones: Double,
        tempo: Double,
        trimSilence: Bool
    ) async throws -> (wavPath: String, durationS: Double, rmsDb: Double, peakDb: Double) {
        let outFile = effectiveOutputDirectory.appendingPathComponent("fx-\(UUID().uuidString.prefix(8).lowercased()).wav")
        let res = try await worker.call(
            op: "apply_fx",
            params: [
                "source_path": sourcePath,
                "out_wav_path": outFile.path,
                "preset": preset.rawValue,
                "highpass_hz": highpassHz,
                "warmth_db": warmthDb,
                "clarity_db": clarityDb,
                "pitch_semitones": pitchSemitones,
                "tempo": tempo,
                "trim_silence": trimSilence,
            ]
        ) { [weak self] p in self?.progress = p }

        let dur = res["duration_s"] as? Double ?? 0
        let rms = res["rms_db"] as? Double ?? -16
        let peak = res["peak_db"] as? Double ?? -1
        player.loadAndPlay(
            track: AudioTrack(title: "Mastered (\(preset.label))", subtitle: String(format: "%.1fs · RMS %.1f dB", dur, rms), url: outFile, wavPath: outFile.path),
            autoPlay: true
        )
        return (outFile.path, dur, rms, peak)
    }

    // MARK: - Speech-to-Speech (Voice Converter)

    func convertVoice(
        sourcePath: String,
        targetProfile: VoiceProfile?,
        kittenVoiceName: String?,
        translateToLang: String?
    ) async throws -> (sourceText: String, finalText: String, wavPath: String, durationS: Double) {
        isGenerating = true
        progress = SynthesisProgress(stage: "converting", message: "Converting speech locally...", percent: 15)
        elapsedSeconds = 0
        generationStartDate = Date()
        startElapsedTimer()
        defer {
            stopElapsedTimer()
            isGenerating = false
            refreshLogs()
        }

        let genId = String(UUID().uuidString.prefix(8)).lowercased()
        let outWav = effectiveOutputDirectory.appendingPathComponent("converted-\(genId).wav")
        var params: [String: Any] = [
            "source_path": sourcePath,
            "output_wav_path": outWav.path,
            "asr_model_id": settings.selectedAsrModelId,
            "num_steps": min(steps, 28),
            "speed": speed,
            "language": Self.mapLanguageCode(selectedLanguage),
        ]
        if let tr = translateToLang, !tr.isEmpty {
            params["translate_target_lang"] = tr
            params["src_lang"] = selectedLanguage == "Auto-Detect" ? "English" : selectedLanguage
            params["language"] = Self.mapLanguageCode(tr)
        }
        if let kv = kittenVoiceName {
            params["engine_id"] = "kitten-tts-mini"
            params["kitten_voice"] = kv
        } else if let p = targetProfile {
            params["engine_id"] = "omnivoice-mlx"
            params["prompt_path"] = p.promptNpzPath
            params["ref_text"] = p.refText
        } else {
            params["engine_id"] = "omnivoice-mlx"
            params["instruct"] = resolvedDesignInstruct
        }

        let res = try await worker.call(op: "voice_convert", params: params) { [weak self] p in self?.progress = p }
        let dur = res["duration_s"] as? Double ?? 0
        let srcTxt = res["source_text"] as? String ?? ""
        let finTxt = res["final_text"] as? String ?? srcTxt

        let title = kittenVoiceName.map { "Converted (\($0))" } ?? "Converted (\(targetProfile?.name ?? "Design"))"
        player.loadAndPlay(
            track: AudioTrack(title: title, subtitle: String(format: "%.1fs converted speech", dur), url: outWav, wavPath: outWav.path),
            autoPlay: true
        )
        return (srcTxt, finTxt, outWav.path, dur)
    }

    // MARK: - Audiobook / Chapter Batch Studio

    func splitIntoAudiobookChapters(_ raw: String) {
        let blocks = raw
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        audiobookChapters = blocks.enumerated().map { idx, block in
            let firstLine = block.split(separator: "\n").first.map(String.init) ?? ""
            let title = firstLine.hasPrefix("#")
                ? firstLine.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).prefix(40).description
                : "Chapter \(idx + 1)"
            let body = firstLine.hasPrefix("#")
                ? block.split(separator: "\n", omittingEmptySubsequences: true).dropFirst().joined(separator: " ")
                : block
            return AudiobookChapter(title: title, text: body.isEmpty ? block : body)
        }
    }

    func renderAllAudiobookChapters() async {
        guard !audiobookChapters.isEmpty, workerReady, !isGenerating else { return }
        isGenerating = true
        generationStartDate = Date()
        startElapsedTimer()
        defer {
            stopElapsedTimer()
            isGenerating = false
            refreshLogs()
        }

        for idx in audiobookChapters.indices {
            if audiobookChapters[idx].status == "Ready",
               let existing = audiobookChapters[idx].wavPath,
               FileManager.default.fileExists(atPath: existing) {
                continue
            }
            audiobookChapters[idx].status = "Rendering"
            let chap = audiobookChapters[idx]
            let outFile = effectiveOutputDirectory.appendingPathComponent("chapter-\(idx + 1)-\(UUID().uuidString.prefix(5)).wav")
            var params: [String: Any] = [
                "text": chap.text,
                "output_wav_path": outFile.path,
                "language": Self.mapLanguageCode(selectedLanguage),
                "num_steps": min(steps, 28),
                "speed": speed,
                "master_audio": settings.masterAudio,
                "fx_preset": settings.fxPreset,
                "pronunciation_rules": pronunciationRules.map { $0.toDict() },
            ]
            if chap.voiceAssignment.hasPrefix("kitten:") {
                params["engine_id"] = "kitten-tts-mini"
                params["kitten_voice"] = String(chap.voiceAssignment.dropFirst(7))
            } else if let prof = profiles.first(where: { $0.id == chap.voiceAssignment }) ?? selectedProfile {
                params["engine_id"] = "omnivoice-mlx"
                params["prompt_path"] = prof.promptNpzPath
                params["ref_text"] = prof.refText
            } else {
                params["engine_id"] = "omnivoice-mlx"
                params["instruct"] = resolvedDesignInstruct
            }
            do {
                let res = try await worker.call(op: "synthesize", params: params) { [weak self] p in
                    guard let self else { return }
                    let overall = (Double(idx) + p.percent / 100.0) / Double(max(1, self.audiobookChapters.count)) * 100.0
                    self.progress = SynthesisProgress(stage: "audiobook", message: "Chapter \(idx + 1)/\(self.audiobookChapters.count): \(chap.title)", percent: overall)
                }
                audiobookChapters[idx].wavPath = outFile.path
                audiobookChapters[idx].durationSeconds = res["duration_s"] as? Double ?? 0
                audiobookChapters[idx].status = "Ready"
            } catch {
                audiobookChapters[idx].status = "Error: \(error.localizedDescription)"
            }
        }
    }

    func compileStitchedAudiobook(pauseMs: Int = 550) async throws -> (wavPath: String, durationS: Double) {
        let readyWavs = audiobookChapters.compactMap(\.wavPath).filter { FileManager.default.fileExists(atPath: $0) }
        guard !readyWavs.isEmpty else {
            throw WorkerClientError.remoteError("Render at least one chapter before stitching.")
        }
        let outFile = effectiveOutputDirectory.appendingPathComponent("audiobook-\(UUID().uuidString.prefix(8).lowercased()).wav")
        let res = try await worker.call(
            op: "stitch_audio",
            params: ["wav_paths": readyWavs, "out_wav_path": outFile.path, "pause_ms": pauseMs, "master_audio": true]
        )
        let dur = res["duration_s"] as? Double ?? 0
        player.loadAndPlay(
            track: AudioTrack(title: "Compiled Audiobook (\(readyWavs.count) chapters)", subtitle: String(format: "%.1fs mastered total", dur), url: outFile, wavPath: outFile.path),
            autoPlay: true
        )
        return (outFile.path, dur)
    }

    // MARK: - Free Watch Folder Automation

    func configureWatchFolderTimer() {
        watchTimer?.invalidate()
        watchTimer = nil
        guard settings.watchFolderEnabled, !settings.watchFolderPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        watchTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.pollWatchFolderOnce()
            }
        }
    }

    func chooseWatchFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            settings.watchFolderPath = url.path
            settings.watchFolderEnabled = true
            persistSettings()
            configureWatchFolderTimer()
        }
    }

    private func pollWatchFolderOnce() async {
        guard settings.watchFolderEnabled, workerReady, !isGenerating, !isTranscribing else { return }
        let root = URL(fileURLWithPath: settings.watchFolderPath, isDirectory: true)
        let fm = FileManager.default
        guard fm.fileExists(atPath: root.path),
              let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return }

        let supportedText = Set(["txt", "md"])
        let supportedAudio = Set(["wav", "mp3", "m4a", "flac", "mp4", "mov"])
        let doneDir = root.appendingPathComponent("done", isDirectory: true)
        let outDir = root.appendingPathComponent("output", isDirectory: true)
        try? fm.createDirectory(at: doneDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: outDir, withIntermediateDirectories: true)

        for file in items {
            let ext = file.pathExtension.lowercased()
            let base = file.deletingPathExtension().lastPathComponent
            if supportedText.contains(ext), let text = try? String(contentsOf: file, encoding: .utf8), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let outWav = outDir.appendingPathComponent("\(base).wav")
                var params: [String: Any] = [
                    "text": text,
                    "output_wav_path": outWav.path,
                    "language": Self.mapLanguageCode(selectedLanguage),
                    "num_steps": min(steps, 20),
                    "speed": speed,
                    "master_audio": settings.masterAudio,
                    "fx_preset": settings.fxPreset,
                    "engine_id": engineChoice == .kittenPreset ? "kitten-tts-mini" : "omnivoice-mlx",
                ]
                if engineChoice == .kittenPreset { params["kitten_voice"] = kittenVoice }
                else if let p = selectedProfile, engineChoice == .omnivoiceClone {
                    params["prompt_path"] = p.promptNpzPath
                    params["ref_text"] = p.refText
                } else {
                    params["instruct"] = resolvedDesignInstruct
                }
                _ = try? await worker.call(op: "synthesize", params: params)
                try? fm.moveItem(at: file, to: doneDir.appendingPathComponent(file.lastPathComponent))
                watchFolderProcessedCount += 1
                watchFolderLastEvent = "Synthesized \(file.lastPathComponent) → \(outWav.lastPathComponent)"
                break
            } else if supportedAudio.contains(ext) && hasReadyAsr {
                if let res = try? await transcribeReferenceAudio(audioPath: file.path, startS: nil, endS: nil, autoTrimLong: false) {
                    try? res.text.write(to: outDir.appendingPathComponent("\(base).txt"), atomically: true, encoding: .utf8)
                    if let srt = res.srt { try? srt.write(to: outDir.appendingPathComponent("\(base).srt"), atomically: true, encoding: .utf8) }
                    try? fm.moveItem(at: file, to: doneDir.appendingPathComponent(file.lastPathComponent))
                    watchFolderProcessedCount += 1
                    watchFolderLastEvent = "Transcribed \(file.lastPathComponent) → \(base).srt"
                }
                break
            }
        }
    }

    // MARK: - Opt-In Webhook Dispatcher

    func notifyWebhookIfEnabled(event: String, payload: [String: Any]) {
        guard settings.webhookEnabled,
              let url = URL(string: settings.webhookUrl.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "http" || url.scheme == "https" else { return }
        var body = payload
        body["event"] = event
        body["source"] = "zalvik-voice"
        body["timestamp"] = ISO8601DateFormatter().string(from: Date())
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return }
        var req = URLRequest(url: url, timeoutInterval: 6)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = data
        Task.detached { _ = try? await URLSession.shared.data(for: req) }
    }
}
