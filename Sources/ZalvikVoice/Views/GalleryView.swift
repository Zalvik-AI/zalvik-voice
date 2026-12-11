import SwiftUI

struct GalleryView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var search: String = ""
    @State private var selectedCategory: String = "All"

    private let categories = ["All", "Commercial", "Audiobook", "Documentary", "Multilingual", "Podcast", "Mood"]

    private var filtered: [GalleryVoice] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return AppState.voiceGalleryCatalog.filter { gv in
            let catOk = selectedCategory == "All" || gv.category == selectedCategory
            let qOk = q.isEmpty
                || gv.name.lowercased().contains(q)
                || gv.language.lowercased().contains(q)
                || gv.tags.contains { $0.lowercased().contains(q) }
            return catOk && qOk
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Voice Gallery (\(AppState.voiceGalleryCatalog.count) Personas & Presets)")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("Instant commercial-safe Apache-2.0 KittenTTS voices and curated OmniVoice personas — audition or use directly.")
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary)
                }
                Spacer()
                TextField("Search personas, tags, language…", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 240)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(categories, id: \.self) { cat in
                        let selected = selectedCategory == cat
                        Button(cat) { selectedCategory = cat }
                            .buttonStyle(.borderedProminent)
                            .tint(selected ? theme.accent : theme.surface)
                            .foregroundStyle(selected ? theme.accentForeground : theme.textSecondary)
                            .controlSize(.small)
                    }
                }
            }

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 12)], spacing: 12) {
                    ForEach(filtered) { gv in
                        ThemedSurfaceCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Circle()
                                        .fill(theme.surfaceElevated)
                                        .overlay(Circle().strokeBorder(theme.accent, lineWidth: 1.5))
                                        .frame(width: 34, height: 34)
                                        .overlay(Text(String(gv.name.prefix(1))).font(.headline).foregroundStyle(theme.accent))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(gv.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(theme.textPrimary)
                                            .lineLimit(1)
                                        Text("\(gv.category) · \(gv.language)")
                                            .font(.caption2)
                                            .foregroundStyle(theme.textSecondary)
                                    }
                                    Spacer()
                                    if gv.commercialSafe {
                                        Text("Commercial")
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Color.green.opacity(0.16))
                                            .foregroundStyle(.green)
                                            .clipShape(Capsule())
                                    }
                                }

                                Text("“\(gv.sampleLine)”")
                                    .font(.caption)
                                    .foregroundStyle(theme.textSecondary)
                                    .lineLimit(2)

                                HStack(spacing: 6) {
                                    ForEach(gv.tags, id: \.self) { tag in
                                        Text(tag)
                                            .font(.caption2)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(theme.inputBg)
                                            .foregroundStyle(theme.textMuted)
                                            .clipShape(Capsule())
                                    }
                                }

                                HStack(spacing: 8) {
                                    Button {
                                        Task { await app.auditionGalleryVoice(gv) }
                                    } label: {
                                        Label("Audition", systemImage: "play.fill")
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .disabled(!app.workerReady || app.isGenerating)

                                    Spacer()

                                    Button("Use in Studio") {
                                        app.useGalleryVoiceInStudio(gv)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(theme.accent)
                                    .foregroundStyle(theme.accentForeground)
                                    .controlSize(.small)
                                }
                            }
                            .padding(14)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(20)
        .background(theme.canvas)
    }
}
