import SwiftUI

struct OnboardingSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.zalvikTheme) var theme
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTier: QualityTier = .quality
    @State private var downloadError: String?

    private var readySet: Set<String> {
        Set((app.discovery?.allModels ?? []).filter(\.ready).map(\.repoId))
    }

    private func modelsForTier(_ tier: QualityTier) -> [DiscoveredModelInfo] {
        let catalog = app.discovery?.allModels ?? []
        let targets = Set(tier.targetRepoIds)
        return catalog.filter { targets.contains($0.repoId) }
    }

    private func missingModelsForTier(_ tier: QualityTier) -> [DiscoveredModelInfo] {
        modelsForTier(tier).filter { !readySet.contains($0.repoId) }
    }

    private func totalGbForTier(_ tier: QualityTier) -> Double {
        let mb = modelsForTier(tier).reduce(0.0) { $0 + ($1.ready ? max($1.sizeMb, 1) : $1.expectedSizeMb) }
        return mb / 1024.0
    }

    private func downloadGbForTier(_ tier: QualityTier) -> Double {
        let mb = missingModelsForTier(tier).reduce(0.0) { $0 + $1.expectedSizeMb }
        return mb / 1024.0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform.circle.fill")
                            .font(.title2)
                            .foregroundStyle(theme.accent)
                        Text("Zalvik Voice Setup")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(theme.textPrimary)
                    }
                    Text("No account, paywall, or sign-in required. Choose your local model tier and inspect storage before downloading anything.")
                        .font(.subheadline)
                        .foregroundStyle(theme.textSecondary)
                }
                Spacer()
                Label("Zero Login · Full Suite", systemImage: "lock.shield.fill")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.green.opacity(0.16))
                    .foregroundStyle(.green)
                    .clipShape(Capsule())
            }

            Divider().overlay(theme.border)

            Text("1. Choose Model Capability Tier (cumulative — higher tiers unlock lower modes)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.textSecondary)

            VStack(spacing: 8) {
                ForEach(QualityTier.allCases) { tier in
                    tierRow(tier)
                }
            }

            let missing = missingModelsForTier(selectedTier)
            HStack(spacing: 16) {
                storageMetric(title: "Total Tier Storage", value: String(format: "%.2f GB", totalGbForTier(selectedTier)), color: theme.textPrimary)
                Divider().frame(height: 28).overlay(theme.border)
                storageMetric(
                    title: "Download Needed",
                    value: missing.isEmpty ? "0.00 GB (Cached)" : String(format: "%.2f GB", downloadGbForTier(selectedTier)),
                    color: missing.isEmpty ? .green : theme.accent
                )
                Divider().frame(height: 28).overlay(theme.border)
                storageMetric(
                    title: "Free Disk Space",
                    value: String(format: "%.1f GB", app.workerStatus.freeDiskGb),
                    color: app.workerStatus.freeDiskGb < 12 ? .orange : theme.textSecondary
                )
                Spacer()
            }
            .padding(12)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(theme.border, lineWidth: 1))

            if let repoDownloading = app.downloadingRepoId {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Downloading \(repoDownloading) from Hugging Face…")
                        .font(.caption.weight(.medium))
                    ProgressView().progressViewStyle(.linear)
                }
            }

            if let downloadError {
                Text(downloadError).font(.caption).foregroundStyle(.red).textSelection(.enabled)
            }

            HStack {
                Text("Max unlocks all 4 modes; Quality unlocks 3; Balanced unlocks 2; Fast unlocks 1.")
                    .font(.caption)
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                if !missing.isEmpty {
                    Button {
                        Task {
                            downloadError = nil
                            do {
                                try await app.installTierModels(selectedTier)
                                app.settings.hasCompletedSetup = true
                                app.persistSettings()
                                dismiss()
                            } catch {
                                downloadError = error.localizedDescription
                            }
                        }
                    } label: {
                        if app.downloadingRepoId != nil {
                            HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Downloading…") }
                        } else {
                            Text("Download Missing & Continue")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(app.downloadingRepoId != nil)
                }

                Button(missing.isEmpty ? "Continue to Zalvik Voice" : "Skip for Now") {
                    app.settings.hasCompletedSetup = true
                    app.settings.qualityTier = app.highestInstalledTier
                    app.applyStudioTier(app.highestInstalledTier)
                    app.persistSettings()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(app.downloadingRepoId != nil)
            }
        }
        .padding(24)
        .frame(width: 700, height: 615)
        .background(theme.canvas)
        .onAppear {
            selectedTier = app.highestInstalledTier
        }
    }

    private func tierRow(_ tier: QualityTier) -> some View {
        let isSelected = selectedTier == tier
        let missing = missingModelsForTier(tier).count
        return Button {
            selectedTier = tier
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? theme.accent : theme.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(tier.rawValue)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                        if missing == 0 {
                            Text("Ready Offline")
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(Color.green.opacity(0.15))
                                .foregroundStyle(.green)
                                .clipShape(Capsule())
                        } else {
                            Text("\(missing) to download")
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(theme.accent.opacity(0.16))
                                .foregroundStyle(theme.accent)
                                .clipShape(Capsule())
                        }
                    }
                    Text(tier.subtitle)
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary)
                }
                Spacer()
            }
            .padding(10)
            .background(isSelected ? theme.accent.opacity(0.14) : theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? theme.accent : theme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func storageMetric(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(theme.textSecondary)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(color)
        }
    }
}
