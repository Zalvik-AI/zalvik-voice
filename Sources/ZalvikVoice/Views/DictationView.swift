import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct DictationView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var dictatedText: String = ""
    @State private var convertedSourceText: String = ""
    @State private var lastRecordingPath: String = ""
    @State private var targetVoiceSelection: String = "" // ""=Design, profileId, or "kitten:Jasper"
    @State private var translateLanguage: String = "None"
    @State private var statusMsg: String?
    @State private var errorMsg: String?

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Live Dictation & Speech-to-Speech Voice Converter")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("Speak naturally into your mic — auto-transcribe offline, copy to clipboard, send to Studio, or re-voice your speech into any cloned voice.")
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary)
                }

                ThemedSurfaceCard {
                    VStack(spacing: 14) {
                        HStack {
                            HStack(spacing: 8) {
                                Circle().fill(app.recorder.isRecording ? Color.red : theme.accent).frame(width: 9, height: 9)
                                Text(app.recorder.isRecording ? "Listening Locally…" : "Microphone Ready (24 kHz PCM)")
                                    .font(.subheadline.weight(.semibold))
                            }
                            Spacer()
                            Text(String(format: "%.1fs", app.recorder.elapsedSeconds))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(theme.textSecondary)
                        }

                        LiveMicMeter(level: app.recorder.inputLevel, barCount: 40)

                        HStack(spacing: 10) {
                            Button {
                                if app.recorder.isRecording {
                                    app.recorder.stopRecording()
                                } else {
                                    errorMsg = nil; statusMsg = nil
                                    app.recorder.startRecording { url, _ in
                                        lastRecordingPath = url.path
                                        transcribeClip(url.path)
                                    }
                                }
                            } label: {
                                Label(app.recorder.isRecording ? "Stop & Transcribe" : "Start Live Dictation", systemImage: app.recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(app.recorder.isRecording ? theme.error : theme.accent)
                            .foregroundStyle(app.recorder.isRecording ? .white : theme.accentForeground)
                            .controlSize(.large)

                            Button("Drop Audio File…") { pickFile() }
                                .buttonStyle(.bordered)
                                .controlSize(.large)
                        }
                    }
                    .padding(16)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Dictated Transcript")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.textSecondary)
                        Spacer()
                        Button("Copy") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(dictatedText, forType: .string)
                            statusMsg = "Copied transcript to clipboard."
                        }
                        .buttonStyle(.bordered).controlSize(.mini).disabled(dictatedText.isEmpty)

                        Button("Send to Studio") {
                            app.scriptText = dictatedText
                            app.isDialogueMode = false
                            app.selectedTab = .studio
                        }
                        .buttonStyle(.bordered).controlSize(.mini).disabled(dictatedText.isEmpty)
                    }

                    TextEditor(text: $dictatedText)
                        .font(.system(size: 14.5))
                        .padding(10)
                        .scrollContentBackground(.hidden)
                        .background(theme.inputBg)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(theme.border, lineWidth: 1))
                }

                if !convertedSourceText.isEmpty {
                    Text("Converted Output: “\(convertedSourceText)”")
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary)
                }
                if let statusMsg { Text(statusMsg).font(.caption).foregroundStyle(.green) }
                if let errorMsg { Text(errorMsg).font(.caption).foregroundStyle(.red) }
            }
            .padding(20)
            .background(theme.canvas)

            Divider().overlay(theme.border)

            VStack(alignment: .leading, spacing: 14) {
                Text("Speech-to-Speech Converter")
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary)

                Text("Capture your phrasing via mic or file, optionally translate offline, and re-voice in any target persona.")
                    .font(.caption)
                    .foregroundStyle(theme.textSecondary)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Target Output Voice").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Picker("Target Voice", selection: $targetVoiceSelection) {
                        Text("Studio Voice Design").tag("")
                        ForEach(app.profiles) { p in Text("Clone: \(p.name)").tag(p.id) }
                        ForEach(AppState.kittenVoices, id: \.self) { k in Text("Kitten: \(k)").tag("kitten:\(k)") }
                    }
                    .labelsHidden()
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Optional Translation").font(.caption.weight(.semibold)).foregroundStyle(theme.textSecondary)
                    Picker("Translate", selection: $translateLanguage) {
                        Text("Same Language").tag("None")
                        ForEach(AppState.supportedLanguages.filter { $0 != "Auto-Detect" }, id: \.self) { Text($0).tag($0) }
                    }
                    .labelsHidden()
                }

                Spacer()

                Button {
                    runVoiceConvert()
                } label: {
                    Label(app.isGenerating ? "Converting…" : "Convert Last Recording / Clip", systemImage: "waveform.and.person.filled")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
                .foregroundStyle(theme.accentForeground)
                .controlSize(.large)
                .disabled(!app.workerReady || app.isGenerating || lastRecordingPath.isEmpty)
            }
            .padding(18)
            .frame(width: 295)
            .background(theme.sidebarBg)
        }
    }

    private func transcribeClip(_ path: String) {
        Task {
            do {
                let res = try await app.transcribeReferenceAudio(audioPath: path, startS: nil, endS: nil, autoTrimLong: false)
                dictatedText = res.text
                statusMsg = "Transcribed in \(String(format: "%.2fs", res.elapsedS)) via \(res.modelName)."
            } catch { errorMsg = error.localizedDescription }
        }
    }

    private func pickFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.audio, .movie, .wav, .mp3, .mpeg4Audio]
        if panel.runModal() == .OK, let url = panel.url {
            lastRecordingPath = url.path
            transcribeClip(url.path)
        }
    }

    private func runVoiceConvert() {
        guard !lastRecordingPath.isEmpty else { return }
        errorMsg = nil
        let prof = app.profiles.first { $0.id == targetVoiceSelection }
        let kv = targetVoiceSelection.hasPrefix("kitten:") ? String(targetVoiceSelection.dropFirst(7)) : nil
        Task {
            do {
                let res = try await app.convertVoice(
                    sourcePath: lastRecordingPath,
                    targetProfile: prof,
                    kittenVoiceName: kv,
                    translateToLang: translateLanguage == "None" ? nil : translateLanguage
                )
                convertedSourceText = res.finalText
                statusMsg = String(format: "Converted into %.1fs speech!", res.durationS)
            } catch { errorMsg = error.localizedDescription }
        }
    }
}
