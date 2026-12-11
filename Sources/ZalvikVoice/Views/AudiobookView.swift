import SwiftUI
import UniformTypeIdentifiers

struct AudiobookView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var rawManuscript: String = """
    # Chapter 1: Arrival on Apple Silicon
    The terminal stayed silent until local weights spun up across the GPU cores. Every syllable stayed strictly private inside the room.

    # Chapter 2: Complete Creative Ownership
    Instead of paying per character or locking features behind annual keys, every chapter renders at full studio depth locally on macOS.
    """
    @State private var isBatchMode: Bool = false
    @State private var batchInputText: String = """
    Welcome to Zalvik Voice local batch rendering.
    Every line is synthesized cleanly with broadcast normalization.
    Export takes individually as WAV, MP3, M4A, or FLAC.
    """
    @State private var pauseBetweenChaptersMs: Int = 550
    @State private var statusMessage: String?
    @State private var errorMessage: String?

    private var readyCount: Int {
        app.audiobookChapters.filter { $0.status == "Ready" }.count
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Audiobook & Batch Generation")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        Text("Import .txt/.md chapters for stitched audiobooks or queue multiple script lines for batch WAV/MP3 output.")
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer()
                    Picker("Mode", selection: $isBatchMode) {
                        Text("Audiobook Chapters").tag(false)
                        Text("Batch Lines").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 270)
                    Button("Import Book / Doc…") { importManuscriptFile() }
                        .buttonStyle(.bordered).controlSize(.small)
                    if !isBatchMode {
                        Button("Split Chapters") {
                            app.splitIntoAudiobookChapters(rawManuscript)
                            statusMessage = "Parsed \(app.audiobookChapters.count) chapters."
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.accent)
                        .foregroundStyle(theme.accentForeground)
                        .controlSize(.small)
                    } else {
                        Button("Queue Lines") {
                            app.loadBatchLinesFromText(batchInputText)
                            statusMessage = "Queued \(app.batchLines.count) batch lines."
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.accent)
                        .foregroundStyle(theme.accentForeground)
                        .controlSize(.small)
                    }
                }

                if isBatchMode {
                    TextEditor(text: $batchInputText)
                        .font(.system(size: 13.5))
                        .padding(10)
                        .scrollContentBackground(.hidden)
                        .background(theme.inputBg)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(theme.border, lineWidth: 1))
                        .frame(height: 150)

                    HStack {
                        Text("Batch Queue (\(app.batchLines.count) lines)").font(.headline)
                        Spacer()
                        Button {
                            if app.batchLines.isEmpty { app.loadBatchLinesFromText(batchInputText) }
                            Task { await app.runBatchLineGeneration() }
                        } label: {
                            Label(app.isGenerating ? "Rendering Batch…" : "Run Batch Generation", systemImage: "play.fill")
                        }
                        .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                        .disabled(!app.workerReady || app.isGenerating)
                    }

                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(app.batchLines) { b in
                                HStack {
                                    Text(b.text).font(.caption).lineLimit(1)
                                    Spacer()
                                    Text(b.status).font(.caption2.monospacedDigit()).foregroundStyle(theme.accent)
                                    if let wav = b.wavPath {
                                        Button("Play") {
                                            app.player.loadAndPlay(track: AudioTrack(title: "Batch Item", subtitle: b.text, url: URL(fileURLWithPath: wav), wavPath: wav), autoPlay: true)
                                        }.buttonStyle(.bordered).controlSize(.mini)
                                    }
                                }
                                .padding(8).background(theme.surface).clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                } else {
                    TextEditor(text: $rawManuscript)
                    .font(.system(size: 13.5))
                    .lineSpacing(4)
                    .padding(10)
                    .scrollContentBackground(.hidden)
                    .background(theme.inputBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(theme.border, lineWidth: 1))
                    .frame(height: 170)

                HStack {
                    Text("Cast & Chapter Queue (\(app.audiobookChapters.count))")
                        .font(.headline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer()
                    if app.isGenerating {
                        Text(app.progress.message)
                            .font(.caption)
                            .foregroundStyle(theme.accent)
                    }
                }

                if app.audiobookChapters.isEmpty {
                    ThemedSurfaceCard {
                        VStack(spacing: 8) {
                            Text("Click “Split Chapters” above to break paragraphs or markdown `# Chapters` into castable audiobook tracks.")
                                .font(.caption)
                                .foregroundStyle(theme.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(24)
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach($app.audiobookChapters) { $chap in
                                ThemedSurfaceCard {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack {
                                            TextField("Title", text: $chap.title)
                                                .textFieldStyle(.roundedBorder)
                                                .frame(minWidth: 255, maxWidth: 320)

                                            Picker("Voice", selection: $chap.voiceAssignment) {
                                                Text("Active Studio Voice").tag("")
                                                ForEach(app.profiles) { p in Text("Clone: \(p.name)").tag(p.id) }
                                                ForEach(AppState.kittenVoices, id: \.self) { k in Text("Kitten: \(k)").tag("kitten:\(k)") }
                                            }
                                            .frame(width: 190)
                                            .labelsHidden()

                                            Spacer()

                                            Text(chap.status)
                                                .font(.caption2.weight(.semibold))
                                                .padding(.horizontal, 7).padding(.vertical, 3)
                                                .background((chap.status == "Ready" ? Color.green : theme.accent).opacity(0.16))
                                                .foregroundStyle(chap.status == "Ready" ? .green : theme.accent)
                                                .clipShape(Capsule())

                                            if let wav = chap.wavPath, chap.status == "Ready" {
                                                Button {
                                                    app.player.loadAndPlay(
                                                        track: AudioTrack(title: chap.title, subtitle: String(format: "%.1fs chapter", chap.durationSeconds), url: URL(fileURLWithPath: wav), wavPath: wav),
                                                        autoPlay: true
                                                    )
                                                } label: { Image(systemName: "play.fill") }
                                                .buttonStyle(.bordered).controlSize(.small)
                                            }
                                        }

                                        Text(chap.text)
                                            .font(.caption)
                                            .foregroundStyle(theme.textSecondary)
                                            .lineLimit(2)
                                    }
                                    .padding(12)
                                }
                            }
                        }
                    }
                }

                } // end if-else isBatchMode

                if let statusMessage { Text(statusMessage).font(.caption).foregroundStyle(theme.accent) }
                if let errorMessage { Text(errorMessage).font(.caption).foregroundStyle(.red) }
            }
            .padding(20)
            .background(theme.canvas)

            Divider().overlay(theme.border)

            VStack(alignment: .leading, spacing: 14) {
                Text("Audiobook Master")
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary)

                ThemedSurfaceCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Chapters Ready:")
                            Spacer()
                            Text("\(readyCount) / \(app.audiobookChapters.count)").monospacedDigit()
                        }
                        .font(.caption)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Chapter Pause Gap")
                                Spacer()
                                Text("\(pauseBetweenChaptersMs) ms").monospacedDigit().foregroundStyle(theme.textSecondary)
                            }
                            .font(.caption)
                            Slider(value: Binding(get: { Double(pauseBetweenChaptersMs) }, set: { pauseBetweenChaptersMs = Int($0.rounded()) }), in: 150...2000, step: 50)
                        }
                    }
                    .padding(12)
                }

                Spacer()

                Button {
                    Task {
                        if app.audiobookChapters.isEmpty { app.splitIntoAudiobookChapters(rawManuscript) }
                        await app.renderAllAudiobookChapters()
                        statusMessage = "Rendered \(readyCount) chapters cleanly."
                    }
                } label: {
                    Label(app.isGenerating ? "Rendering Chapters…" : "Render All Chapters", systemImage: "waveform.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent)
                .foregroundStyle(theme.accentForeground)
                .controlSize(.large)
                .disabled(!app.workerReady || app.isGenerating)

                Button {
                    Task {
                        errorMessage = nil
                        do {
                            let res = try await app.compileStitchedAudiobook(pauseMs: pauseBetweenChaptersMs)
                            statusMessage = String(format: "Compiled %.1fs mastered audiobook!", res.durationS)
                        } catch { errorMessage = error.localizedDescription }
                    }
                } label: {
                    Label("Compile & Stitch Audiobook", systemImage: "book.closed.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(!app.workerReady || app.isGenerating || readyCount == 0)
            }
            .padding(18)
            .frame(width: 280)
            .background(theme.sidebarBg)
        }
        .onAppear {
            if app.audiobookChapters.isEmpty { app.splitIntoAudiobookChapters(rawManuscript) }
        }
    }

    private func importManuscriptFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        let exts = ["md", "markdown", "docx", "epub", "pdf"]
        panel.allowedContentTypes = [.plainText] + exts.compactMap { UTType(filenameExtension: $0) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let ext = url.pathExtension.lowercased()
        if ext == "txt" || ext == "md" || ext == "markdown" {
            if let content = try? String(contentsOf: url, encoding: .utf8) {
                rawManuscript = content
                app.splitIntoAudiobookChapters(content)
                statusMessage = "Imported \(app.audiobookChapters.count) chapter(s) from \(url.lastPathComponent)."
            }
            return
        }
        errorMessage = nil
        statusMessage = "Extracting chapters from \(url.lastPathComponent)…"
        Task { @MainActor in
            do {
                let res = try await app.worker.call(op: "import_document", params: ["path": url.path])
                guard let chaps = res["chapters"] as? [[String: Any]], !chaps.isEmpty else {
                    errorMessage = "No readable text chapters were found in \(url.lastPathComponent)."
                    statusMessage = nil
                    return
                }
                let markdown = chaps.map { ch -> String in
                    let title = (ch["title"] as? String ?? "Chapter").trimmingCharacters(in: .whitespacesAndNewlines)
                    let text = (ch["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    return "# \(title)\n\(text)"
                }.joined(separator: "\n\n")
                rawManuscript = markdown
                app.splitIntoAudiobookChapters(markdown)
                statusMessage = "Imported \(chaps.count) chapter(s) from \(url.lastPathComponent)."
            } catch {
                errorMessage = "Failed to extract document: \(error.localizedDescription)"
                statusMessage = nil
            }
        }
    }
}
