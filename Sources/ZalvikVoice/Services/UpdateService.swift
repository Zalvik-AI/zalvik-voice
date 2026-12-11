import AppKit
import CryptoKit
import Foundation

@MainActor
final class UpdateService: ObservableObject {
    @Published var isChecking: Bool = false
    @Published var isDownloading: Bool = false
    @Published var availableRelease: ReleaseManifest?
    @Published var statusMessage: String?
    @Published var errorMessage: String?

    let currentVersion: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"

    func checkForUpdates(feedUrlString: String) async {
        errorMessage = nil
        statusMessage = nil
        guard let url = URL(string: feedUrlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "https" || url.scheme == "http" else {
            errorMessage = "Invalid update manifest URL."
            return
        }

        isChecking = true
        defer { isChecking = false }

        do {
            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
            req.setValue("ZalvikVoice/\(currentVersion)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            let manifest = try JSONDecoder().decode(ReleaseManifest.self, from: data)
            if Self.isVersionNewer(manifest.version, than: currentVersion) {
                availableRelease = manifest
                statusMessage = "Update available: Zalvik Voice v\(manifest.version)"
            } else {
                availableRelease = nil
                statusMessage = "You are on the latest version (v\(currentVersion))."
            }
        } catch {
            errorMessage = "Update check unavailable (\(error.localizedDescription)). Offline inference remains unaffected."
        }
    }

    func downloadAndOpenUpdate() async {
        guard let rel = availableRelease, let dmgUrl = URL(string: rel.dmgUrl) else { return }
        isDownloading = true
        errorMessage = nil
        statusMessage = "Downloading Zalvik Voice v\(rel.version)..."
        defer { isDownloading = false }

        do {
            let (tempFile, response) = try await URLSession.shared.download(from: dmgUrl)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            if let expectedHash = rel.sha256?.trimmingCharacters(in: .whitespacesAndNewlines), !expectedHash.isEmpty {
                let fileData = try Data(contentsOf: tempFile)
                let digest = SHA256.hash(data: fileData).map { String(format: "%02x", $0) }.joined()
                if digest.lowercased() != expectedHash.lowercased() {
                    throw NSError(
                        domain: "ZalvikVoiceUpdate",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "SHA-256 verification failed for downloaded installer."]
                    )
                }
            }
            let dest = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
                .appendingPathComponent("Zalvik-Voice-\(rel.version)-arm64.dmg")
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: tempFile, to: dest)
            statusMessage = "Verified and saved to Downloads. Opening installer…"
            NSWorkspace.shared.open(dest)
        } catch {
            errorMessage = "Could not download update: \(error.localizedDescription)"
        }
    }

    static func isVersionNewer(_ candidate: String, than current: String) -> Bool {
        let a = candidate.split(separator: ".").compactMap { Int($0) }
        let b = current.split(separator: ".").compactMap { Int($0) }
        let n = max(a.count, b.count)
        for i in 0..<n {
            let va = i < a.count ? a[i] : 0
            let vb = i < b.count ? b[i] : 0
            if va != vb { return va > vb }
        }
        return false
    }
}
