import SwiftUI

struct ProjectsView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme

    @State private var newProjectName: String = ""
    @State private var newProjectDesc: String = ""
    @State private var newTerm: String = ""
    @State private var newReplacement: String = ""

    private let starterTemplates: [(title: String, mode: Bool, text: String, desc: String)] = [
        ("Podcast Episode Intro", false, "[warm, calm] Welcome back to the show. [pause 350ms] Today we are exploring local-first artificial intelligence running directly on workstation hardware.", "Balanced host intro with pause cues"),
        ("Multi-Speaker Product Demo", true, "[Host]: Notice how fast this renders without leaving your local network.\n[Engineer]: Every stem, cloned voice, and transcript stays encrypted on local storage.", "2-voice dialogue template"),
        ("Audiobook Chapter Opening", false, "[calm, measured] Chapter One. Rain tapped against the observatory glass long before the instruments registered the signal.", "Long-form narration template"),
        ("Technical Documentary", false, "Every millisecond matters when processing audio offline. From sub-bass rumble filtering to broadcast loudness normalization.", "Documentary explainer template"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZalvikTokens.spacingLG) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Projects, Production Templates & Pronunciation Dictionary")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("Organize generated takes by project, launch ready-to-edit script templates, and enforce custom phonetic spellings across engines.")
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary)
                }

                // 1. Projects
                ThemedSurfaceCard {
                    HStack(spacing: 10) {
                        TextField("New project name (e.g. Q4 Product Launch)", text: $newProjectName)
                            .textFieldStyle(.roundedBorder)
                        TextField("Optional notes", text: $newProjectDesc)
                            .textFieldStyle(.roundedBorder)
                        Button("Create Project") {
                            app.createProject(name: newProjectName, description: newProjectDesc)
                            newProjectName = ""
                            newProjectDesc = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.accent)
                        .foregroundStyle(theme.accentForeground)
                        .disabled(newProjectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(14)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 12)], spacing: 12) {
                    ForEach(app.projects) { proj in
                        let isActive = app.settings.activeProjectId == proj.id
                        let takesCount = app.history.filter { ($0.projectId ?? "default") == proj.id }.count
                        ThemedSurfaceCard(highlighted: isActive) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Image(systemName: isActive ? "folder.fill" : "folder").font(.title3).foregroundStyle(theme.accent)
                                    Text(proj.name).font(.headline).foregroundStyle(theme.textPrimary)
                                    Spacer()
                                    if isActive {
                                        Text("Active").font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 7).padding(.vertical, 2)
                                            .background(theme.surfaceElevated).foregroundStyle(theme.accent).clipShape(Capsule())
                                    }
                                }
                                Text(proj.description.isEmpty ? "Local project workspace" : proj.description)
                                    .font(.caption).foregroundStyle(theme.textSecondary)
                                HStack {
                                    Text("\(takesCount) rendered takes").font(.caption2.monospacedDigit()).foregroundStyle(theme.textMuted)
                                    Spacer()
                                    if !isActive {
                                        Button("Activate") {
                                            app.settings.activeProjectId = proj.id
                                            app.persistSettings()
                                        }.buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground).controlSize(.small)
                                    }
                                    Button("View Takes") {
                                        app.settings.activeProjectId = proj.id
                                        app.persistSettings()
                                        app.selectedTab = .history
                                    }.buttonStyle(.bordered).controlSize(.small)
                                    if proj.id != "default" {
                                        Button(role: .destructive) { app.deleteProject(proj) } label: { Image(systemName: "trash") }
                                            .buttonStyle(.borderless)
                                    }
                                }
                            }
                            .padding(14)
                        }
                    }
                }

                Divider().overlay(theme.border)

                // 2. Starter Script Templates
                VStack(alignment: .leading, spacing: 10) {
                    Text("Starter Script Templates").font(.headline).foregroundStyle(theme.textPrimary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 12)], spacing: 12) {
                        ForEach(starterTemplates, id: \.title) { tpl in
                            ThemedSurfaceCard {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(tpl.title).font(.subheadline.weight(.semibold)).foregroundStyle(theme.textPrimary)
                                    Text(tpl.desc).font(.caption).foregroundStyle(theme.textSecondary)
                                    Button("Load into Create") {
                                        app.isDialogueMode = tpl.mode
                                        if tpl.mode { app.dialogueScript = tpl.text } else { app.scriptText = tpl.text }
                                        app.saveDraftDebounced()
                                        app.selectedTab = .studio
                                    }
                                    .buttonStyle(.bordered).controlSize(.small)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                            }
                        }
                    }
                }

                Divider().overlay(theme.border)

                // 3. Pronunciation Dictionary
                ThemedSurfaceCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Custom Pronunciation Dictionary (\(app.pronunciationRules.count))")
                            .font(.headline).foregroundStyle(theme.textPrimary)
                        Text("Replace acronyms, brand names, or phonetic spellings automatically before synthesis across all local & remote engines.")
                            .font(.caption).foregroundStyle(theme.textSecondary)
                        HStack(spacing: 10) {
                            TextField("Word or term (e.g. SQL)", text: $newTerm).textFieldStyle(.roundedBorder)
                            TextField("Spoken form (e.g. Sequel)", text: $newReplacement).textFieldStyle(.roundedBorder)
                            Button("Add Rule") {
                                let t = newTerm.trimmingCharacters(in: .whitespacesAndNewlines)
                                let r = newReplacement.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !t.isEmpty, !r.isEmpty else { return }
                                app.pronunciationRules.append(PronunciationRule(term: t, replacement: r))
                                app.persistGlossary()
                                newTerm = ""; newReplacement = ""
                            }
                            .buttonStyle(.borderedProminent).tint(theme.accent).foregroundStyle(theme.accentForeground)
                        }
                        ForEach(app.pronunciationRules) { rule in
                            HStack {
                                Text(rule.term).font(.caption.weight(.semibold))
                                Image(systemName: "arrow.right").font(.caption2).foregroundStyle(theme.textMuted)
                                Text(rule.replacement).font(.caption).foregroundStyle(theme.accent)
                                Spacer()
                                Button(role: .destructive) {
                                    app.pronunciationRules.removeAll { $0.id == rule.id }
                                    app.persistGlossary()
                                } label: { Image(systemName: "trash").font(.caption) }.buttonStyle(.borderless)
                            }
                            .padding(8).background(theme.inputBg).clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    .padding(14)
                }
            }
            .padding(20)
        }
        .background(theme.canvas)
    }
}
