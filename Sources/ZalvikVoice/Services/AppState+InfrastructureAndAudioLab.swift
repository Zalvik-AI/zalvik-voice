import AppKit
import Foundation
import UniformTypeIdentifiers

extension AppState {
    // MARK: - Autosave Script Drafts

    private var draftURL: URL { appSupportDir.appendingPathComponent("draft_state.json") }

    func saveDraftDebounced() {
        let payload: [String: String] = [
            "script": scriptText,
            "dialogue": dialogueScript,
        ]
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: draftURL, options: .atomic)
            let df = DateFormatter()
            df.timeStyle = .short
            lastAutosaveText = "Saved \(df.string(from: Date()))"
        }
    }

    func restoreSavedDraftIfPresent() {
        guard let data = try? Data(contentsOf: draftURL),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else { return }
        if let s = dict["script"], !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            scriptText = s
        }
        if let d = dict["dialogue"], !d.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            dialogueScript = d
        }
    }

    // MARK: - Infrastructure Telemetry, Diagnostics, Task Queue & Model Management

    func refreshInfrastructure() async {
        guard workerReady else { return }
        do {
            let diagDict = try await worker.call(op: "get_diagnostics")
            if let d = WorkerClient.decode(DiagnosticsReport.self, from: diagDict) {
                diagnosticsReport = d
            }
            if let stDict = diagDict["status"] as? [String: Any],
               let st = WorkerClient.decode(WorkerStatus.self, from: stDict) {
                workerStatus = st
            }
            let wDict = try await worker.call(op: "workers_list")
            if let arr = wDict["workers"] as? [[String: Any]],
               let decoded = WorkerClient.decode([RemoteWorkerInfo].self, from: arr) {
                remoteWorkers = decoded
            }
            let tDict = try await worker.call(op: "task_queue")
            if let arr = tDict["tasks"] as? [[String: Any]],
               let decoded = WorkerClient.decode([BackendTaskItem].self, from: arr) {
                backendTasks = decoded
            }
        } catch {
            studioError = error.localizedDescription
        }
        refreshLogs()
    }

    func deleteCachedModel(repoId: String) async {
        guard workerReady, !isGenerating else { return }
        do {
            let res = try await worker.call(op: "delete_model", params: ["repo_id": repoId])
            if let discDict = res["discover"] as? [String: Any],
               let rep = WorkerClient.decode(DiscoveryReport.self, from: discDict) {
                discovery = rep
            }
            if let stDict = res["status"] as? [String: Any],
               let st = WorkerClient.decode(WorkerStatus.self, from: stDict) {
                workerStatus = st
            }
            let mb = res["reclaimed_mb"] as? Double ?? 0
            statusBanner = String(format: "Removed model cache (%@ · %.0f MB reclaimed)", repoId, mb)
        } catch {
            studioError = error.localizedDescription
        }
    }

    // MARK: - Remote GPU Compute Workers

    func registerRemoteWorker(name: String, url: String, authToken: String, priority: Int = 1) async {
        guard workerReady else { return }
        do {
            let res = try await worker.call(
                op: "workers_register",
                params: ["name": name, "url": url, "auth_token": authToken, "priority": priority, "probe": true]
            )
            if let arr = res["workers"] as? [[String: Any]],
               let decoded = WorkerClient.decode([RemoteWorkerInfo].self, from: arr) {
                remoteWorkers = decoded
            }
            statusBanner = "Registered worker \(name)"
        } catch {
            studioError = error.localizedDescription
        }
    }

    func probeRemoteWorkers() async {
        guard workerReady else { return }
        do {
            let res = try await worker.call(op: "workers_probe")
            if let arr = res["workers"] as? [[String: Any]],
               let decoded = WorkerClient.decode([RemoteWorkerInfo].self, from: arr) {
                remoteWorkers = decoded
            }
        } catch {
            studioError = error.localizedDescription
        }
    }

    func removeRemoteWorker(workerId: String) async {
        guard workerReady else { return }
        do {
            let res = try await worker.call(op: "workers_remove", params: ["worker_id": workerId])
            if let arr = res["workers"] as? [[String: Any]],
               let decoded = WorkerClient.decode([RemoteWorkerInfo].self, from: arr) {
                remoteWorkers = decoded
            }
        } catch {
            studioError = error.localizedDescription
        }
    }

    func dispatchRemoteSpeech(workerId: String = "auto", text: String, voice: String = "kitten:Jasper") async {
        guard workerReady, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        isGenerating = true
        progress = SynthesisProgress(stage: "remote", message: "Synthesizing on remote GPU worker...", percent: 40)
        defer { isGenerating = false }

        let outWav = effectiveOutputDirectory.appendingPathComponent("remote-\(UUID().uuidString.prefix(8).lowercased()).wav")
        do {
            let res = try await worker.call(
                op: "workers_dispatch",
                params: [
                    "worker_id": workerId,
                    "out_wav_path": outWav.path,
                    "payload": [
                        "model": voice.hasPrefix("kitten:") ? "kitten-tts-mini" : "omnivoice-mlx",
                        "input": text,
                        "voice": voice,
                        "language": Self.mapLanguageCode(selectedLanguage),
                        "speed": speed,
                        "num_steps": steps,
                        "fx_preset": settings.fxPreset,
                    ],
                ]
            ) { [weak self] p in self?.progress = p }

            let workerName = res["worker_name"] as? String ?? "Remote Worker"
            let elapsed = res["elapsed_s"] as? Double ?? 0
            if let qcDict = res["qc"] as? [String: Any],
               let qc = WorkerClient.decode(AudioQcReport.self, from: qcDict) {
                lastQcReport = qc
            }
            player.loadAndPlay(
                track: AudioTrack(
                    title: "Remote · \(workerName)",
                    subtitle: String(format: "%.2fs round-trip", elapsed),
                    url: outWav,
                    wavPath: outWav.path
                ),
                autoPlay: true
            )
            statusBanner = "Rendered via \(workerName) in \(String(format: "%.2fs", elapsed))"
        } catch {
            studioError = error.localizedDescription
        }
    }

    // MARK: - Audio Editing, Noise Removal, Vocal Stems & Multi-Track Timeline

    private func pushAudioUndoSnapshot(_ currentSource: String, nextOut: String) {
        if FileManager.default.fileExists(atPath: currentSource) {
            audioLabUndoStack.append(currentSource)
            audioLabRedoStack.removeAll()
        }
        audioLabSourcePath = nextOut
        audioLabResultPath = nextOut
    }

    func undoAudioLabEdit() {
        guard let prev = audioLabUndoStack.popLast() else { return }
        if let cur = audioLabResultPath {
            audioLabRedoStack.append(cur)
        }
        audioLabSourcePath = prev
        audioLabResultPath = prev
        player.loadAndPlay(
            track: AudioTrack(title: "Undo Audio State", subtitle: URL(fileURLWithPath: prev).lastPathComponent, url: URL(fileURLWithPath: prev), wavPath: prev),
            autoPlay: true
        )
    }

    func redoAudioLabEdit() {
        guard let next = audioLabRedoStack.popLast() else { return }
        audioLabUndoStack.append(audioLabSourcePath)
        audioLabSourcePath = next
        audioLabResultPath = next
        player.loadAndPlay(
            track: AudioTrack(title: "Redo Audio State", subtitle: URL(fileURLWithPath: next).lastPathComponent, url: URL(fileURLWithPath: next), wavPath: next),
            autoPlay: true
        )
    }

    func runNoiseRemoval(sourcePath: String, noiseFloorDb: Double = -26.0, highpassHz: Int = 85) async {
        guard workerReady, !sourcePath.isEmpty else { return }
        isGenerating = true
        progress = SynthesisProgress(stage: "denoise", message: "Removing background noise...", percent: 45)
        defer { isGenerating = false }

        let outWav = effectiveOutputDirectory.appendingPathComponent("denoised-\(UUID().uuidString.prefix(8).lowercased()).wav")
        do {
            let res = try await worker.call(
                op: "remove_noise",
                params: [
                    "source_path": sourcePath,
                    "out_wav_path": outWav.path,
                    "noise_floor_db": noiseFloorDb,
                    "highpass_hz": highpassHz,
                ]
            ) { [weak self] p in self?.progress = p }
            let dur = res["duration_s"] as? Double ?? 0
            if let qcDict = res["qc"] as? [String: Any],
               let qc = WorkerClient.decode(AudioQcReport.self, from: qcDict) {
                lastQcReport = qc
            }
            pushAudioUndoSnapshot(sourcePath, nextOut: outWav.path)
            player.loadAndPlay(
                track: AudioTrack(title: "Noise Removed", subtitle: String(format: "%.1fs · Cleaned", dur), url: outWav, wavPath: outWav.path),
                autoPlay: true
            )
            statusBanner = "Noise removed -> \(outWav.lastPathComponent)"
        } catch {
            studioError = error.localizedDescription
        }
    }

    func runStemSeparation(sourcePath: String) async {
        guard workerReady, !sourcePath.isEmpty else { return }
        isGenerating = true
        progress = SynthesisProgress(stage: "stems", message: "Separating vocal & accompaniment stems...", percent: 45)
        defer { isGenerating = false }

        let stemId = UUID().uuidString.prefix(6).lowercased()
        let vocalOut = effectiveOutputDirectory.appendingPathComponent("stems-\(stemId)-vocals.wav")
        let musicOut = effectiveOutputDirectory.appendingPathComponent("stems-\(stemId)-accompaniment.wav")
        do {
            let res = try await worker.call(
                op: "separate_stems",
                params: [
                    "source_path": sourcePath,
                    "vocal_out_wav": vocalOut.path,
                    "music_out_wav": musicOut.path,
                ]
            ) { [weak self] p in self?.progress = p }
            audioLabVocalPath = vocalOut.path
            audioLabMusicPath = musicOut.path
            let dur = res["vocal_duration_s"] as? Double ?? 0
            player.loadAndPlay(
                track: AudioTrack(title: "Separated Vocals Stem", subtitle: String(format: "%.1fs stem", dur), url: vocalOut, wavPath: vocalOut.path),
                autoPlay: true
            )
            statusBanner = "Saved stems: vocals & accompaniment WAV"
        } catch {
            studioError = error.localizedDescription
        }
    }

    func runEditAudio(
        sourcePath: String,
        trimStartS: Double?,
        trimEndS: Double?,
        gainDb: Double,
        fadeInMs: Int,
        fadeOutMs: Int,
        speed: Double,
        reverse: Bool
    ) async {
        guard workerReady, !sourcePath.isEmpty else { return }
        isGenerating = true
        progress = SynthesisProgress(stage: "edit", message: "Rendering non-destructive clip edit...", percent: 45)
        defer { isGenerating = false }

        let outWav = effectiveOutputDirectory.appendingPathComponent("edited-\(UUID().uuidString.prefix(8).lowercased()).wav")
        var params: [String: Any] = [
            "source_path": sourcePath,
            "out_wav_path": outWav.path,
            "gain_db": gainDb,
            "fade_in_ms": fadeInMs,
            "fade_out_ms": fadeOutMs,
            "speed": speed,
            "reverse": reverse,
        ]
        if let trimStartS { params["trim_start_s"] = trimStartS }
        if let trimEndS { params["trim_end_s"] = trimEndS }

        do {
            let res = try await worker.call(op: "edit_audio", params: params) { [weak self] p in self?.progress = p }
            let dur = res["duration_s"] as? Double ?? 0
            if let qcDict = res["qc"] as? [String: Any],
               let qc = WorkerClient.decode(AudioQcReport.self, from: qcDict) {
                lastQcReport = qc
            }
            pushAudioUndoSnapshot(sourcePath, nextOut: outWav.path)
            player.loadAndPlay(
                track: AudioTrack(title: "Edited Clip", subtitle: String(format: "%.2fs", dur), url: outWav, wavPath: outWav.path),
                autoPlay: true
            )
            statusBanner = "Edited audio -> \(outWav.lastPathComponent)"
        } catch {
            studioError = error.localizedDescription
        }
    }

    func addHistoryClipToTimeline(_ item: GenerationHistoryItem) {
        let nextStart = timelineClips.last.map { $0.startS + 0.5 } ?? 0.0
        timelineClips.append(
            TimelineClipItem(title: item.voiceName, wavPath: item.wavPath, startS: nextStart, gainDb: 0.0)
        )
        statusBanner = "Added “\(item.voiceName)” to Timeline at \(String(format: "%.1fs", nextStart))"
    }

    func runMixTimeline(masterAudio: Bool = true) async {
        guard workerReady, !timelineClips.isEmpty else { return }
        isGenerating = true
        progress = SynthesisProgress(stage: "mix", message: "Mixing timeline tracks...", percent: 50)
        defer { isGenerating = false }

        let outWav = effectiveOutputDirectory.appendingPathComponent("timeline-mix-\(UUID().uuidString.prefix(8).lowercased()).wav")
        let clipDicts: [[String: Any]] = timelineClips.map {
            ["wav_path": $0.wavPath, "start_s": $0.startS, "gain_db": $0.gainDb]
        }
        do {
            let res = try await worker.call(
                op: "mix_timeline",
                params: ["clips": clipDicts, "out_wav_path": outWav.path, "master_audio": masterAudio]
            ) { [weak self] p in self?.progress = p }
            let dur = res["duration_s"] as? Double ?? 0
            if let qcDict = res["qc"] as? [String: Any],
               let qc = WorkerClient.decode(AudioQcReport.self, from: qcDict) {
                lastQcReport = qc
            }
            player.loadAndPlay(
                track: AudioTrack(title: "Timeline Master Mix", subtitle: String(format: "%.1fs · %d clips", dur, timelineClips.count), url: outWav, wavPath: outWav.path),
                autoPlay: true
            )
            statusBanner = "Mixed timeline -> \(outWav.lastPathComponent)"
        } catch {
            studioError = error.localizedDescription
        }
    }

    // MARK: - Portable Profile Bundles & Workspace Backup/Restore

    func exportVoiceProfileBundle(_ profile: VoiceProfile) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = "\(profile.name.replacingOccurrences(of: " ", with: "-")).zalvikvoice.zip"
        panel.directoryURL = effectiveOutputDirectory
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        Task {
            do {
                let pDict: [String: Any] = [
                    "id": profile.id,
                    "name": profile.name,
                    "language": profile.language,
                    "refText": profile.refText,
                    "refAudioPath": profile.sourceAudioPath,
                    "promptNpzPath": profile.promptNpzPath,
                    "previewWavPath": profile.previewWavPath,
                    "notes": profile.notes,
                ]
                _ = try await worker.call(op: "export_profile_bundle", params: ["profile": pDict, "out_zip_path": dest.path])
                statusBanner = "Exported voice bundle \(dest.lastPathComponent)"
            } catch {
                studioError = error.localizedDescription
            }
        }
    }

    func importVoiceProfileBundle() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.zip]
        panel.canChooseFiles = true
        guard panel.runModal() == .OK, let src = panel.url else { return }
        Task {
            do {
                let res = try await worker.call(op: "import_profile_bundle", params: ["zip_path": src.path])
                if let p = res["profile"] as? [String: Any] {
                    let imported = VoiceProfile(
                        id: p["id"] as? String ?? UUID().uuidString,
                        name: p["name"] as? String ?? "Imported Voice",
                        language: p["language"] as? String ?? "en",
                        refText: p["refText"] as? String ?? "",
                        sourceAudioPath: p["refAudioPath"] as? String ?? "",
                        previewWavPath: p["previewWavPath"] as? String ?? (p["refAudioPath"] as? String ?? ""),
                        promptNpzPath: p["promptNpzPath"] as? String ?? "",
                        durationSeconds: 0,
                        authorizedConsent: true,
                        createdAt: Date(),
                        notes: "Imported bundle"
                    )
                    profiles.insert(imported, at: 0)
                    selectedProfileId = imported.id
                    persistProfiles()
                    statusBanner = "Imported voice \(imported.name)"
                }
            } catch {
                studioError = error.localizedDescription
            }
        }
    }

    func exportWorkspaceBackup() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = "ZalvikVoice-Backup-\(Int(Date().timeIntervalSince1970)).zalvikbackup.zip"
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        Task {
            do {
                _ = try await worker.call(op: "export_backup", params: ["out_zip_path": dest.path])
                statusBanner = "Saved full workspace backup -> \(dest.lastPathComponent)"
            } catch {
                studioError = error.localizedDescription
            }
        }
    }

    func restoreWorkspaceBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.zip]
        panel.canChooseFiles = true
        guard panel.runModal() == .OK, let src = panel.url else { return }
        Task {
            do {
                _ = try await worker.call(op: "restore_backup", params: ["zip_path": src.path])
                reloadWorkspaceFromDisk()
                statusBanner = "Restored workspace backup from \(src.lastPathComponent)"
            } catch {
                studioError = error.localizedDescription
            }
        }
    }

    // MARK: - Batch Line Synthesis

    func loadBatchLinesFromText(_ raw: String) {
        let cleaned = raw
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        batchLines = cleaned.map { BatchQueueLineItem(text: $0) }
    }

    func runBatchLineGeneration() async {
        guard workerReady, !isGenerating, !batchLines.isEmpty else { return }
        isGenerating = true
        defer {
            isGenerating = false
            refreshLogs()
        }
        for i in batchLines.indices {
            batchLines[i].status = "Synthesizing…"
            let outWav = effectiveOutputDirectory.appendingPathComponent("batch-\(i + 1)-\(UUID().uuidString.prefix(5).lowercased()).wav")
            var params: [String: Any] = [
                "text": batchLines[i].text,
                "output_wav_path": outWav.path,
                "language": Self.mapLanguageCode(selectedLanguage),
                "num_steps": steps,
                "speed": speed,
                "guidance_scale": guidanceScale,
                "master_audio": settings.masterAudio,
                "fx_preset": settings.fxPreset,
                "pronunciation_rules": pronunciationRules.map { $0.toDict() },
            ]
            if engineChoice == .kittenPreset {
                params["engine_id"] = "kitten-tts-mini"
                params["kitten_voice"] = kittenVoice
            } else if engineChoice == .omnivoiceClone, let p = selectedProfile {
                params["engine_id"] = "omnivoice-mlx"
                params["prompt_path"] = p.promptNpzPath
                params["ref_text"] = p.refText
            } else {
                params["engine_id"] = "omnivoice-mlx"
                params["instruct"] = resolvedDesignInstruct
            }
            do {
                let res = try await worker.call(op: "synthesize", params: params) { [weak self] p in
                    guard let self else { return }
                    let pct = (Double(i) + p.percent / 100.0) / Double(self.batchLines.count) * 100.0
                    self.progress = SynthesisProgress(stage: "batch", message: "Line \(i + 1)/\(self.batchLines.count)", percent: pct)
                }
                let dur = res["duration_s"] as? Double ?? 0
                batchLines[i].wavPath = outWav.path
                batchLines[i].status = String(format: "Done (%.1fs)", dur)
                let rec = GenerationHistoryItem(
                    id: UUID().uuidString,
                    text: batchLines[i].text,
                    modeLabel: "Batch · \(engineChoice.rawValue)",
                    voiceName: engineChoice == .kittenPreset ? kittenVoice : (selectedProfile?.name ?? "Voice Design"),
                    instruct: engineChoice == .omnivoiceDesign ? resolvedDesignInstruct : nil,
                    language: selectedLanguage,
                    wavPath: outWav.path,
                    durationSeconds: dur,
                    generationTimeSeconds: res["generation_time_s"] as? Double ?? 0,
                    rtf: res["rtf"] as? Double ?? 0,
                    chunks: 1,
                    steps: steps,
                    speed: speed,
                    guidanceScale: guidanceScale,
                    seed: nil,
                    projectId: activeProject.id,
                    createdAt: Date()
                )
                history.insert(rec, at: 0)
            } catch {
                batchLines[i].status = "Failed: \(error.localizedDescription)"
            }
        }
        persistHistory()
        statusBanner = "Batch synthesis complete (\(batchLines.count) items)"
    }
}
