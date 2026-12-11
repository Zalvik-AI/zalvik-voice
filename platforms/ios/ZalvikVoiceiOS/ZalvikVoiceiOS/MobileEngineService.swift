import AVFoundation
import Foundation
import SwiftUI

enum MobileMode: String, CaseIterable, Identifiable {
    case remote = "Workstation Remote"
    case offline = "On-Device Offline"

    var id: String { rawValue }
}

struct RemoteVoiceOption: Codable, Identifiable, Hashable {
    let id: String
    let label: String
}

struct RemoteVoicesPayload: Codable {
    let voices: [RemoteVoiceOption]
}

@MainActor
final class MobileEngineService: NSObject, ObservableObject, AVAudioPlayerDelegate, AVAudioRecorderDelegate {
    @Published var serverUrl: String = UserDefaults.standard.string(forKey: "zalvik_ios_url") ?? "http://192.168.1.10:8765"
    @Published var authToken: String = UserDefaults.standard.string(forKey: "zalvik_ios_token") ?? ""
    @Published var connected: Bool = false
    @Published var serverPlatform: String = "Not Connected"
    @Published var voices: [RemoteVoiceOption] = [
        RemoteVoiceOption(id: "kitten:Jasper", label: "KittenTTS · Jasper"),
        RemoteVoiceOption(id: "kitten:Bella", label: "KittenTTS · Bella"),
    ]
    @Published var selectedVoiceId: String = "kitten:Jasper"
    @Published var mode: MobileMode = .remote
    @Published var scriptText: String = "Hello from Zalvik Voice on iOS. Synthesized cleanly with zero cloud telemetry."
    @Published var speed: Double = 1.0
    @Published var isBusy: Bool = false
    @Published var statusMessage: String = "Ready"
    @Published var errorMessage: String?

    @Published var isRecording: Bool = false
    @Published var isPlaying: Bool = false
    @Published var lastAudioURL: URL?

    private let speechSynthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private var audioRecorder: AVAudioRecorder?

    func persistConnection() {
        UserDefaults.standard.set(serverUrl.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "zalvik_ios_url")
        UserDefaults.standard.set(authToken.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "zalvik_ios_token")
    }

    func probeWorkstation() async {
        persistConnection()
        errorMessage = nil
        isBusy = true
        defer { isBusy = false }

        let base = serverUrl.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let healthURL = URL(string: "\(base)/health") else {
            errorMessage = "Invalid workstation URL."
            return
        }

        do {
            let (data, resp) = try await URLSession.shared.data(from: healthURL)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            if let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                serverPlatform = obj["platform"] as? String ?? "Connected Workstation"
            }
            connected = true
            statusMessage = "Connected to \(serverPlatform)"

            if let vUrl = URL(string: "\(base)/v1/voices") {
                var req = URLRequest(url: vUrl)
                let tok = authToken.trimmingCharacters(in: .whitespacesAndNewlines)
                if !tok.isEmpty { req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization") }
                let (vData, vResp) = try await URLSession.shared.data(for: req)
                if let vr = vResp as? HTTPURLResponse, (200...299).contains(vr.statusCode),
                   let decoded = try? JSONDecoder().decode(RemoteVoicesPayload.self, from: vData),
                   !decoded.voices.isEmpty {
                    voices = decoded.voices
                    selectedVoiceId = decoded.voices[0].id
                }
            }
        } catch {
            connected = false
            serverPlatform = "Offline"
            errorMessage = error.localizedDescription
        }
    }

    func generateSpeech() async {
        errorMessage = nil
        let clean = scriptText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            errorMessage = "Enter a script to speak."
            return
        }

        if mode == .offline {
            speakOfflineAVSpeech(clean)
            return
        }

        isBusy = true
        defer { isBusy = false }
        let base = serverUrl.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(base)/v1/audio/speech") else {
            errorMessage = "Invalid API URL."
            return
        }

        do {
            var req = URLRequest(url: url, timeoutInterval: 90)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let tok = authToken.trimmingCharacters(in: .whitespacesAndNewlines)
            if !tok.isEmpty { req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization") }

            let body: [String: Any] = [
                "model": selectedVoiceId.hasPrefix("kitten:") ? "kitten-tts-mini" : "omnivoice-mlx",
                "input": clean,
                "voice": selectedVoiceId,
                "speed": speed,
                "fx_preset": "broadcast_warm",
                "response_format": "wav",
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)

            statusMessage = "Generating audio on workstation..."
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                let errTxt = String(data: data, encoding: .utf8) ?? "Server rejected request"
                throw NSError(domain: "ZalvikVoiceiOS", code: 1, userInfo: [NSLocalizedDescriptionKey: errTxt])
            }

            let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("zalvik-ios-\(Int(Date().timeIntervalSince1970)).wav")
            try data.write(to: outURL)
            lastAudioURL = outURL
            playAudio(url: outURL)
            statusMessage = "Synthesized cleanly (\(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)))"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func speakOfflineAVSpeech(_ text: String) {
        speechSynthesizer.stopSpeaking(at: .immediate)
        let stripped = text.replacingOccurrences(of: #"\[[^\]]+\]"#, with: "", options: .regularExpression)
        let utterance = AVSpeechUtterance(string: stripped)
        utterance.rate = Float(0.5 * speed)
        speechSynthesizer.speak(utterance)
        statusMessage = "Speaking locally via iOS on-device voice"
    }

    func toggleRecording() {
        if isRecording {
            audioRecorder?.stop()
            isRecording = false
            statusMessage = "Recorded local reference clip"
            return
        }
        errorMessage = nil
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent("zalvik-mic-\(Int(Date().timeIntervalSince1970)).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 24000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ]
            audioRecorder = try AVAudioRecorder(url: dest, settings: settings)
            audioRecorder?.delegate = self
            audioRecorder?.record()
            lastAudioURL = dest
            isRecording = true
            statusMessage = "Recording locally..."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func playLastAudio() {
        guard let url = lastAudioURL else { return }
        if isPlaying {
            audioPlayer?.stop()
            isPlaying = false
        } else {
            playAudio(url: url)
        }
    }

    private func playAudio(url: URL) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.delegate = self
            audioPlayer?.play()
            isPlaying = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.isPlaying = false
        }
    }
}
