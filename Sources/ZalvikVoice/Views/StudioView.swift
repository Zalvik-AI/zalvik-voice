import SwiftUI

struct StudioView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme
    @Environment(\.undoManager) private var undoManager
    @State private var showGlossaryPopover = false
    @State private var showChunkPreview = false
    @State private var showAdvancedControls = false
    @State private var newTerm = ""
    @State private var newReplacement = ""

    private var activeText: String {
        app.isDialogueMode ? app.dialogueScript : app.scriptText
    }

    private var wordCount: Int {
        activeText.split { $0.isWhitespace || $0.isNewline }.count
    }

    private var charCount: Int {
        activeText.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    private var estimatedChunks: Int {
        max(1, Int(ceil(Double(max(1, charCount)) / 240.0)))
    }

    private var estimatedSeconds: Int {
        max(1, Int(round(Double(wordCount) / 2.6 / max(0.5, app.speed))))
    }

    private var previewChunks: [String] {
        let trimmed = activeText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        if app.isDialogueMode {
            return trimmed.split(separator: "\n").map(String.init)
        }
        var chunks: [String] = []
        var cur = ""
        for word in trimmed.split(separator: " ") {
            if cur.count + word.count + 1 > 220, !cur.isEmpty {
                chunks.append(cur)
                cur = String(word)
            } else {
                cur = cur.isEmpty ? String(word) : "\(cur) \(word)"
            }
        }
        if !cur.isEmpty { chunks.append(cur) }
        return chunks
    }

    private var detectedSpeakers: [String] {
        var found: [String] = []
        for line in app.dialogueScript.split(separator: "\n") {
            let s = line.trimmingCharacters(in: .whitespaces)
            if s.hasPrefix("["), let closeIdx = s.firstIndex(of: "]") {
                let spk = String(s[s.index(after: s.startIndex)..<closeIdx]).trimmingCharacters(in: .whitespaces)
                if !spk.isEmpty && !found.contains(spk) {
                    found.append(spk)
                }
            }
        }
        return found.isEmpty ? ["Default"] : found
    }

    private let personas: [(label: String, instruct: String, speed: Double)] = [
        ("Podcast Host", "male, young adult, moderate pitch, american accent", 1.05),
        ("Documentary", "male, middle-aged, low pitch, british accent", 0.96),
        ("Calm Story", "female, middle-aged, moderate pitch", 0.92),
        ("Trailer", "male, elderly, very low pitch, american accent", 0.90),
        ("Hindi Natural", "male, young adult, moderate pitch, indian accent", 1.0),
        ("Hinglish Creator", "female, young adult, moderate pitch, indian accent", 1.0),
        ("Soft Whisper", "female, young adult, low pitch, whisper", 0.94),
    ]

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.isDialogueMode ? "Multi-Speaker Dialogue & Stories" : "Voice-Over Studio")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        Text("100% local Metal MLX & ONNX inference. Supports inline cues, pitch control, mastering FX, and glossary.")
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer()

                    Picker("Mode", selection: $app.isDialogueMode) {
                        Text("Single").tag(false)
                        Text("Dialogue").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 165)
                }

                HStack(spacing: 8) {
                    Button {
                        toggleInlineDictation()
                    } label: {
                        Label(app.recorder.isRecording ? "Stop Mic" : "Dictate", systemImage: app.recorder.isRecording ? "stop.circle.fill" : "mic.fill")
                    }
                    .buttonStyle(.bordered)
                    .tint(app.recorder.isRecording ? theme.error : theme.accent)
                    .controlSize(.small)

                    Button {
                        showChunkPreview.toggle()
                    } label: {
                        Label("Chunks (\(previewChunks.count))", systemImage: "list.bullet.rectangle")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        showGlossaryPopover.toggle()
                    } label: {
                        Label("Glossary (\(app.pronunciationRules.count))", systemImage: "textformat.abc")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .popover(isPresented: $showGlossaryPopover) {
                        glossaryEditor
                    }

                    Menu("Templates") {
                        Button("Zalvik Voice Launch Intro") {
                            app.isDialogueMode = false
                            app.scriptText = "Introducing Zalvik Voice. Local voice cloning, audiobooks, and dubbing running natively on Apple Silicon."
                        }
                        Button("Podcast Dialogue Sample") {
                            app.isDialogueMode = true
                            app.dialogueScript = "[Narrator]: Welcome back to Zalvik Voice. [pause 300ms] Today we are testing multi-speaker local narration.\n[Guest]: Everything renders locally with studio mastering FX and export controls."
                        }
                        Divider()
                        Button("Clear", role: .destructive) {
                            if app.isDialogueMode { app.dialogueScript = "" } else { app.scriptText = "" }
                        }
                    }
                    .menuStyle(.borderedButton)
                    .controlSize(.small)
                    .fixedSize()

                    Spacer()

                    Button {
                        undoManager?.undo()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .buttonStyle(.bordered).controlSize(.small)
                    .disabled(!(undoManager?.canUndo ?? false))
                    .help("Undo (⌘Z)")

                    Button {
                        undoManager?.redo()
                    } label: {
                        Image(systemName: "arrow.uturn.forward")
                    }
                    .buttonStyle(.bordered).controlSize(.small)
                    .disabled(!(undoManager?.canRedo ?? false))
                    .help("Redo (⇧⌘Z)")
                }

                // Quick Delivery Persona Strip + Emotional Cues
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Text("Cues:")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(theme.textMuted)
                        ForEach(["[pause 400ms]", "[pause 1s]", "[laughter]", "[sigh]", "[surprise-ah]"], id: \.self) { cue in
                            Button(cue) {
                                if app.isDialogueMode { app.dialogueScript += " \(cue) " } else { app.scriptText += " \(cue) " }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                        Button("+ Auto Sentence Pauses") {
                            let target = app.isDialogueMode ? app.dialogueScript : app.scriptText
                            let spaced = target.replacingOccurrences(of: ". ", with: ". [pause 350ms] ")
                            if app.isDialogueMode { app.dialogueScript = spaced } else { app.scriptText = spaced }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)

                        Divider().frame(height: 16).overlay(theme.border)

                        Text("Personas:")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(theme.textMuted)
                        ForEach(personas, id: \.label) { p in
                            Button(p.label) {
                                app.isDialogueMode = false
                                app.engineChoice = .omnivoiceDesign
                                app.applyDesignInstruct(p.instruct)
                                app.speed = p.speed
                                if p.label.contains("Hinglish") {
                                    app.selectedLanguage = "Hinglish"
                                } else if p.label.contains("Hindi") {
                                    app.selectedLanguage = "Hindi"
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }
                }

                if app.recorder.isRecording {
                    HStack(spacing: 12) {
                        Circle().fill(Color.red).frame(width: 8, height: 8)
                        Text("Dictating directly into script…")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.textPrimary)
                        LiveMicMeter(level: app.recorder.inputLevel, barCount: 18)
                        Spacer()
                        Button("Stop & Insert") { toggleInlineDictation() }
                            .buttonStyle(.borderedProminent).tint(.red).controlSize(.small)
                    }
                    .padding(10)
                    .background(Color.red.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                // Editor + Optional Chunk Timeline Drawer
                HStack(spacing: 12) {
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: app.isDialogueMode ? $app.dialogueScript : $app.scriptText)
                            .font(.system(size: 14.5 * app.settings.uiTextScale, weight: .regular))
                            .lineSpacing(5)
                            .scrollContentBackground(.hidden)
                            .foregroundStyle(theme.textPrimary)
                            .padding(14)
                            .onChange(of: app.scriptText) { _, _ in app.saveDraftDebounced() }
                            .onChange(of: app.dialogueScript) { _, _ in app.saveDraftDebounced() }
                        if activeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(app.isDialogueMode
                                 ? "[Speaker 1]: Write lines prefixed by speaker tags…\n[Speaker 2]: Cast cloned or preset voices on the right."
                                 : "Write or paste your narration script here, or click Dictate above…")
                                .font(.system(size: 14.5))
                                .foregroundStyle(theme.textMuted)
                                .padding(.top, 22)
                                .padding(.leading, 19)
                                .allowsHitTesting(false)
                        }
                    }
                    .background(theme.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.border, lineWidth: 1))

                    if showChunkPreview {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Render Queue (\(previewChunks.count))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.textSecondary)
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 6) {
                                    ForEach(Array(previewChunks.enumerated()), id: \.offset) { idx, chunk in
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("#\(idx + 1)")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(theme.accent)
                                            Text(chunk)
                                                .font(.caption2)
                                                .foregroundStyle(theme.textSecondary)
                                                .lineLimit(3)
                                        }
                                        .padding(8)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(theme.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                }
                            }
                        }
                        .frame(width: 210)
                    }
                }

                HStack(spacing: 12) {
                    Label("\(wordCount) words", systemImage: "text.word.spacing")
                    Text("·").foregroundStyle(theme.textMuted)
                    Text("\(charCount) chars")
                    Text("·").foregroundStyle(theme.textMuted)
                    Text("~\(estimatedSeconds)s est.")
                    if charCount > 240 {
                        Text("·").foregroundStyle(theme.textMuted)
                        Text("\(estimatedChunks) chunks").foregroundStyle(theme.accent)
                    }
                    Spacer()
                    if let banner = app.statusBanner, !app.isGenerating {
                        Text(banner).font(.caption).foregroundStyle(theme.accent)
                    }
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(theme.textSecondary)

                if let err = app.studioError {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        Text(err).font(.caption).textSelection(.enabled)
                        Spacer()
                        Button("Dismiss") { app.studioError = nil }.buttonStyle(.borderless).font(.caption)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(20)
            .background(theme.canvas)

            Divider().overlay(theme.border)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Cumulative Execution Mode Picker
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Execution Tier")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.textSecondary)
                            Spacer()
                            if app.highestInstalledTier != .max {
                                Button("Upgrade") { app.showSetupWizard = true }
                                    .buttonStyle(.borderless)
                                    .font(.caption2)
                            }
                        }
                        Picker("Tier", selection: Binding(
                            get: { app.activeStudioTier },
                            set: { app.applyStudioTier($0) }
                        )) {
                            ForEach(QualityTier.allCases) { tier in
                                let unlocked = tier.rank <= app.highestInstalledTier.rank
                                Text(unlocked ? tier.rawValue : "\(tier.rawValue) (Download)").tag(tier)
                            }
                        }
                        .labelsHidden()
                        .onChange(of: app.activeStudioTier) { _, newVal in
                            if newVal.rank > app.highestInstalledTier.rank {
                                app.activeStudioTier = app.highestInstalledTier
                                app.showSetupWizard = true
                            }
                        }
                    }

                    if app.isDialogueMode {
                        dialogueSpeakerAssignmentSection
                    } else {
                        singleVoiceInspector
                    }

                    Divider().overlay(theme.border)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Language").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                        Picker("Language", selection: $app.selectedLanguage) {
                            ForEach(AppState.supportedLanguages, id: \.self) { lang in Text(lang).tag(lang) }
                        }
                        .labelsHidden()
                    }

                    Divider().overlay(theme.border)

                    DisclosureGroup("Advanced & Pro Mastering Controls", isExpanded: $showAdvancedControls) {
                        VStack(alignment: .leading, spacing: 10) {
                            if app.engineChoice != .kittenPreset {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("Quality Steps")
                                        Spacer()
                                        Text("\(app.steps)").foregroundStyle(theme.textSecondary).monospacedDigit()
                                    }
                                    .font(.caption)
                                    Slider(value: Binding(get: { Double(app.steps) }, set: { app.steps = Int($0.rounded()) }), in: 8...48, step: 4)
                                }
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Speaking Speed")
                                    Spacer()
                                    Text(String(format: "%.2f×", app.speed)).foregroundStyle(theme.textSecondary).monospacedDigit()
                                }
                                .font(.caption)
                                Slider(value: $app.speed, in: 0.7...1.5, step: 0.05)
                            }

                            if !app.isDialogueMode {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("Pitch Shift")
                                        Spacer()
                                        Text(String(format: "%+.1f st", app.settings.pitchSemitones))
                                            .foregroundStyle(theme.textSecondary).monospacedDigit()
                                    }
                                    .font(.caption)
                                    Slider(value: $app.settings.pitchSemitones, in: -6.0...6.0, step: 0.5)
                                        .onChange(of: app.settings.pitchSemitones) { _, _ in app.persistSettings() }
                                }

                                Picker("Mastering Chain", selection: $app.settings.fxPreset) {
                                    ForEach(StudioFxPreset.allCases) { p in Text(p.label).tag(p.rawValue) }
                                }
                                .font(.caption)
                                .onChange(of: app.settings.fxPreset) { _, _ in app.persistSettings() }
                            }

                            if app.engineChoice != .kittenPreset && !app.isDialogueMode {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("Guidance Scale")
                                        Spacer()
                                        Text(String(format: "%.1f", app.guidanceScale)).foregroundStyle(theme.textSecondary).monospacedDigit()
                                    }
                                    .font(.caption)
                                    Slider(value: $app.guidanceScale, in: 0.0...4.0, step: 0.5)
                                }
                            }

                            Toggle("Broadcast Loudness + 80 Hz HPF", isOn: $app.settings.masterAudio)
                                .font(.caption)
                                .onChange(of: app.settings.masterAudio) { _, _ in app.persistSettings() }

                            if !app.isDialogueMode && app.engineChoice != .kittenPreset {
                                HStack {
                                    Toggle("Fixed Seed", isOn: $app.useFixedSeed).font(.caption)
                                    Spacer()
                                    if app.useFixedSeed {
                                        TextField("Seed", value: $app.seedValue, format: .number)
                                            .textFieldStyle(.roundedBorder)
                                            .frame(width: 72)
                                            .font(.caption.monospacedDigit())
                                    }
                                }
                            }
                        }
                        .padding(.top, 8)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.textSecondary)

                    Spacer(minLength: 10)
                    generationControls
                }
                .padding(18)
            }
            .frame(width: 325)
            .background(theme.sidebarBg)
        }
    }

    private func toggleInlineDictation() {
        if app.recorder.isRecording {
            app.recorder.stopRecording()
        } else {
            app.recorder.startRecording { url, _ in
                Task {
                    do {
                        let res = try await app.transcribeReferenceAudio(audioPath: url.path, startS: nil, endS: nil, autoTrimLong: false)
                        let clean = res.text.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !clean.isEmpty {
                            if app.isDialogueMode {
                                app.dialogueScript += (app.dialogueScript.isEmpty ? "" : "\n") + "[Speaker]: \(clean)"
                            } else {
                                app.scriptText += (app.scriptText.isEmpty ? "" : " ") + clean
                            }
                        }
                    } catch {
                        app.studioError = error.localizedDescription
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var singleVoiceInspector: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Voice Engine")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.textSecondary)
            Picker("Engine", selection: $app.engineChoice) {
                ForEach(StudioEngineChoice.allCases) { choice in Text(choice.rawValue).tag(choice) }
            }
            .labelsHidden()
        }

        if app.engineChoice == .omnivoiceClone {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Cloned Voice Profile").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Spacer()
                    Button("+ New Voice") { app.selectedTab = .voices }
                        .buttonStyle(.borderless).font(.caption)
                }

                if app.profiles.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No saved voice profiles yet.").font(.caption).foregroundStyle(theme.textSecondary)
                        HStack(spacing: 8) {
                            Button("Create Voice") { app.selectedTab = .voices }.buttonStyle(.borderedProminent).controlSize(.small)
                            if app.demoVoiceAvailable {
                                Button("Add Demo") {
                                    Task {
                                        do { try await app.importBuiltInDemoVoice() }
                                        catch { app.studioError = error.localizedDescription }
                                    }
                                }
                                .buttonStyle(.bordered).controlSize(.small).disabled(!app.workerReady)
                            }
                        }
                    }
                    .padding(10)
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    Picker("Profile", selection: $app.selectedProfileId) {
                        ForEach(app.profiles) { prof in
                            Text("\(prof.name) (\(String(format: "%.1fs", prof.durationSeconds)))").tag(Optional(prof.id))
                        }
                    }
                    .labelsHidden()
                }
            }
        } else if app.engineChoice == .omnivoiceDesign {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Voice Design Attributes").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Spacer()
                    Button("Gallery") { app.selectedTab = .gallery }.buttonStyle(.borderless).font(.caption)
                }
                designRow("Gender", selection: $app.designGender, options: ["Auto", "male", "female"])
                designRow("Age", selection: $app.designAge, options: ["Auto", "child", "teenager", "young adult", "middle-aged", "elderly"])
                designRow("Pitch", selection: $app.designPitch, options: ["Auto", "very low pitch", "low pitch", "moderate pitch", "high pitch", "very high pitch"])
                designRow("Style", selection: $app.designStyle, options: ["Normal", "whisper"])
                designRow("Accent", selection: $app.designAccent, options: ["Auto", "american accent", "british accent", "australian accent", "indian accent", "canadian accent", "irish accent"])
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("KittenTTS Preset Voice").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Spacer()
                    Text("Apache-2.0").font(.caption2).foregroundStyle(.green)
                }
                Picker("Kitten Voice", selection: $app.kittenVoice) {
                    ForEach(AppState.kittenVoices, id: \.self) { v in Text(v).tag(v) }
                }
                .labelsHidden()
            }
        }
    }

    @ViewBuilder
    private var dialogueSpeakerAssignmentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Multi-Speaker Cast").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
            ForEach(detectedSpeakers, id: \.self) { spk in
                HStack {
                    Text(spk).font(.caption).lineLimit(1).frame(width: 82, alignment: .leading)
                    Picker(spk, selection: Binding(
                        get: { app.dialogueSpeakerProfiles[spk] ?? app.profiles.first?.id ?? "design:male, middle-aged, low pitch" },
                        set: { app.dialogueSpeakerProfiles[spk] = $0 }
                    )) {
                        ForEach(app.profiles) { p in Text("Clone: \(p.name)").tag(p.id) }
                        Text("Design: Studio Male").tag("design:male, middle-aged, low pitch")
                        Text("Design: Studio Female").tag("design:female, young adult, moderate pitch")
                        Text("Design: Deep Trailer").tag("design:male, elderly, very low pitch")
                        Text("Design: Soft Whisper").tag("design:female, young adult, low pitch, whisper")
                    }
                    .labelsHidden()
                }
            }
        }
    }

    private var glossaryEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pronunciation Glossary").font(.headline)
            Text("Automatically rewrites terms before synthesis (e.g., Zalvik → Zall-vik).").font(.caption).foregroundStyle(theme.textSecondary)
            HStack(spacing: 6) {
                TextField("Term", text: $newTerm).textFieldStyle(.roundedBorder)
                Text("→").foregroundStyle(theme.textSecondary)
                TextField("Spoken as", text: $newReplacement).textFieldStyle(.roundedBorder)
                Button("Add") {
                    let t = newTerm.trimmingCharacters(in: .whitespacesAndNewlines)
                    let r = newReplacement.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty && !r.isEmpty else { return }
                    app.pronunciationRules.append(PronunciationRule(term: t, replacement: r))
                    app.persistGlossary()
                    newTerm = ""
                    newReplacement = ""
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            List {
                ForEach(app.pronunciationRules) { rule in
                    HStack {
                        Text(rule.term).font(.caption.weight(.semibold))
                        Text("→").foregroundStyle(theme.textSecondary)
                        Text(rule.replacement).font(.caption)
                        Spacer()
                        Button("Test") {
                            app.scriptText = "Testing pronunciation of \(rule.term)."
                            app.isDialogueMode = false
                            Task { await app.generateSpeech() }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .disabled(!app.workerReady || app.isGenerating)
                        Button {
                            app.pronunciationRules.removeAll { $0.id == rule.id }
                            app.persistGlossary()
                        } label: { Image(systemName: "trash").font(.caption) }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .frame(height: 150)
        }
        .padding(14)
        .frame(width: 360)
    }

    private func designRow(_ title: String, selection: Binding<String>, options: [String]) -> some View {
        HStack {
            Text(title).font(.caption).frame(width: 56, alignment: .leading)
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { opt in Text(opt.capitalized).tag(opt) }
            }
            .labelsHidden()
        }
    }

    @ViewBuilder
    private var generationControls: some View {
        VStack(spacing: 10) {
            if app.isGenerating {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(app.progress.message).font(.caption).lineLimit(1)
                        Spacer()
                        Text(String(format: "%.1fs", app.elapsedSeconds))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(theme.textSecondary)
                    }
                    ProgressView(value: min(100, max(0, app.progress.percent)), total: 100)
                        .progressViewStyle(.linear)
                }

                Button(role: .destructive) {
                    app.cancelGeneration()
                } label: {
                    Label("Cancel Generation", systemImage: "stop.circle.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .keyboardShortcut(.escape, modifiers: [])
            } else {
                Button {
                    Task { await app.generateSpeech() }
                } label: {
                    Label(app.isDialogueMode ? "Render Dialogue" : "Generate Speech", systemImage: "waveform.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
                .foregroundStyle(theme.accentForeground)
                .controlSize(.large)
                .disabled(!app.workerReady || activeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
    }
}
