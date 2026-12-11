import AVFoundation
import Foundation

@MainActor
final class AudioPlayerService: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var currentTrack: AudioTrack?
    @Published var isPlaying: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var playbackRate: Float = 1.0
    @Published var volume: Float = 1.0
    @Published var isLooping: Bool = false
    @Published var waveformBins: [Double] = Array(repeating: 0.15, count: 64)
    @Published var errorMessage: String?

    private var player: AVAudioPlayer?
    private var timer: Timer?

    func loadAndPlay(track: AudioTrack, autoPlay: Bool = true) {
        stopTimer()
        player?.stop()
        errorMessage = nil

        do {
            let p = try AVAudioPlayer(contentsOf: track.url)
            p.delegate = self
            p.enableRate = true
            p.rate = playbackRate
            p.volume = volume
            p.numberOfLoops = isLooping ? -1 : 0
            p.prepareToPlay()
            player = p
            currentTrack = track
            duration = max(0.01, p.duration)
            currentTime = 0
            waveformBins = Self.extractWaveformBins(url: track.url, binCount: 64)

            if autoPlay {
                p.play()
                isPlaying = true
                startTimer()
            } else {
                isPlaying = false
            }
        } catch {
            errorMessage = "Could not play audio file: \(error.localizedDescription)"
            isPlaying = false
        }
    }

    func togglePlayPause() {
        guard let p = player else { return }
        if p.isPlaying {
            p.pause()
            isPlaying = false
            stopTimer()
        } else {
            if p.currentTime >= p.duration - 0.03 {
                p.currentTime = 0
                currentTime = 0
            }
            p.enableRate = true
            p.rate = playbackRate
            p.volume = volume
            p.numberOfLoops = isLooping ? -1 : 0
            p.play()
            isPlaying = true
            startTimer()
        }
    }

    func seek(to seconds: Double) {
        guard let p = player else { return }
        let clamped = max(0, min(seconds, p.duration))
        p.currentTime = clamped
        currentTime = clamped
    }

    func skip(by delta: Double) {
        seek(to: currentTime + delta)
    }

    func setRate(_ rate: Float) {
        playbackRate = rate
        player?.enableRate = true
        player?.rate = rate
    }

    func setVolume(_ vol: Float) {
        volume = max(0, min(1, vol))
        player?.volume = volume
    }

    func toggleLoop() {
        isLooping.toggle()
        player?.numberOfLoops = isLooping ? -1 : 0
    }

    func stop() {
        stopTimer()
        player?.stop()
        player = nil
        isPlaying = false
        currentTime = 0
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if !self.isLooping {
                self.isPlaying = false
                self.currentTime = self.duration
                self.stopTimer()
            }
        }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let p = self.player else { return }
                self.currentTime = p.currentTime
                if !p.isPlaying && !self.isLooping {
                    self.isPlaying = false
                    self.stopTimer()
                }
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private static func extractWaveformBins(url: URL, binCount: Int) -> [Double] {
        guard let file = try? AVAudioFile(forReading: url) else {
            return Array(repeating: 0.2, count: binCount)
        }
        let frameCount = AVAudioFrameCount(min(file.length, 48000 * 120))
        guard frameCount > 0,
              let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount) else {
            return Array(repeating: 0.2, count: binCount)
        }
        do { try file.read(into: buf) } catch { return Array(repeating: 0.2, count: binCount) }
        guard let ch = buf.floatChannelData?[0] else { return Array(repeating: 0.2, count: binCount) }
        let total = Int(buf.frameLength)
        let strideLen = max(1, total / binCount)
        var bins: [Double] = []
        bins.reserveCapacity(binCount)
        for b in 0..<binCount {
            let start = b * strideLen
            let end = min(total, start + strideLen)
            if start >= end { bins.append(0.08); continue }
            var peak: Float = 0
            let step = max(1, (end - start) / 64)
            var idx = start
            while idx < end { peak = max(peak, abs(ch[idx])); idx += step }
            bins.append(min(1.0, max(0.08, Double(peak))))
        }
        let maxBin = bins.max() ?? 1.0
        return maxBin > 0.01 ? bins.map { max(0.08, $0 / maxBin) } : bins
    }
}
