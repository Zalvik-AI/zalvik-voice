import AVFoundation
import AppKit
import Foundation

@MainActor
final class AudioRecorderService: NSObject, ObservableObject, AVAudioRecorderDelegate {
    @Published var isRecording: Bool = false
    @Published var elapsedSeconds: Double = 0
    @Published var inputLevel: Double = 0
    @Published var errorMessage: String?
    @Published var permissionDenied: Bool = false

    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var currentOutputURL: URL?
    private var onFinished: ((URL, Double) -> Void)?

    func startRecording(onComplete: @escaping (URL, Double) -> Void) {
        errorMessage = nil
        permissionDenied = false
        onFinished = onComplete

        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        switch status {
        case .authorized:
            beginCapture()
        case .notDetermined:
            Task {
                let granted = await AVCaptureDevice.requestAccess(for: .audio)
                if granted {
                    self.beginCapture()
                } else {
                    self.permissionDenied = true
                    self.errorMessage = "Microphone access declined. Enable Zalvik Voice in System Settings → Privacy & Security → Microphone."
                }
            }
        case .denied, .restricted:
            permissionDenied = true
            errorMessage = "Microphone access blocked. Enable Zalvik Voice in System Settings → Privacy & Security → Microphone."
        @unknown default:
            errorMessage = "Microphone status unavailable."
        }
    }

    func stopRecording() {
        stopTimer()
        guard let rec = recorder else { return }
        let recordedDuration = max(rec.currentTime, elapsedSeconds)
        rec.stop()
        recorder = nil
        isRecording = false
        inputLevel = 0

        if let url = currentOutputURL {
            currentOutputURL = nil
            onFinished?(url, recordedDuration)
        }
    }

    func openMicrophonePrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }

    private func beginCapture() {
        let outURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("zalvik-mic-\(UUID().uuidString.prefix(8)).wav")

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 24000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
        ]

        do {
            let rec = try AVAudioRecorder(url: outURL, settings: settings)
            rec.delegate = self
            rec.isMeteringEnabled = true
            guard rec.prepareToRecord(), rec.record() else {
                errorMessage = "Could not start microphone recording."
                return
            }
            recorder = rec
            currentOutputURL = outURL
            elapsedSeconds = 0
            inputLevel = 0
            isRecording = true
            startTimer()
        } catch {
            errorMessage = "Microphone recording failed: \(error.localizedDescription)"
        }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let rec = self.recorder, rec.isRecording else { return }
                self.elapsedSeconds = rec.currentTime
                rec.updateMeters()
                let db = rec.averagePower(forChannel: 0)
                self.inputLevel = max(0.0, min(1.0, (Double(db) + 55.0) / 55.0))
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}
