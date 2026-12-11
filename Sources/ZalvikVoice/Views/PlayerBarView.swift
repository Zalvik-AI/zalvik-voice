import AppKit
import SwiftUI

struct PlayerBarView: View {
    @ObservedObject var player: AudioPlayerService
    @Environment(\.zalvikTheme) var theme
    let onExportWav: (AudioTrack) -> Void
    let onExportMp3: (AudioTrack) -> Void
    let onExportM4a: (AudioTrack) -> Void

    private static let rates: [Float] = [0.8, 1.0, 1.25, 1.5]

    private func formatTime(_ sec: Double) -> String {
        let clamped = max(0, sec)
        let mins = Int(clamped) / 60
        let secs = clamped - Double(mins * 60)
        return String(format: "%d:%04.1f", mins, secs)
    }

    var body: some View {
        if let track = player.currentTrack {
            VStack(spacing: 0) {
                Divider().overlay(theme.border)
                HStack(spacing: 12) {
                    // Transport controls
                    HStack(spacing: 6) {
                        Button { player.skip(by: -5) } label: { Image(systemName: "gobackward.5") }
                            .buttonStyle(.borderless)
                            .foregroundStyle(theme.textSecondary)

                        Button { player.togglePlayPause() } label: {
                            Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(theme.accent)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(.plain)

                        Button { player.skip(by: 5) } label: { Image(systemName: "goforward.5") }
                            .buttonStyle(.borderless)
                            .foregroundStyle(theme.textSecondary)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        Text(track.subtitle)
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                    }
                    .frame(width: 190, alignment: .leading)

                    HStack(spacing: 8) {
                        Text(formatTime(player.currentTime))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(theme.textSecondary)
                            .frame(width: 42, alignment: .trailing)

                        WaveformScrubber(
                            bins: player.waveformBins,
                            progress: player.duration > 0 ? player.currentTime / player.duration : 0,
                            accent: theme.accent,
                            muted: theme.border,
                            onSeek: { ratio in player.seek(to: ratio * player.duration) }
                        )
                        .frame(height: 30)

                        Text(formatTime(player.duration))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(theme.textSecondary)
                            .frame(width: 42, alignment: .leading)
                    }

                    // Rate & loop controls
                    HStack(spacing: 6) {
                        Button {
                            let curIdx = Self.rates.firstIndex(of: player.playbackRate) ?? 1
                            let next = Self.rates[(curIdx + 1) % Self.rates.count]
                            player.setRate(next)
                        } label: {
                            Text(String(format: "%.2g×", player.playbackRate))
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .frame(width: 38)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Cycle playback speed")

                        Button { player.toggleLoop() } label: {
                            Image(systemName: "repeat")
                                .foregroundStyle(player.isLooping ? theme.accent : theme.textSecondary)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Loop playback")
                    }

                    HStack(spacing: 6) {
                        Button("WAV") { onExportWav(track) }.buttonStyle(.bordered).controlSize(.small)
                        Button("MP3") { onExportMp3(track) }.buttonStyle(.bordered).controlSize(.small)
                        Button("M4A") { onExportM4a(track) }.buttonStyle(.bordered).controlSize(.small)
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([track.url])
                        } label: {
                            Image(systemName: "folder")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Reveal in Finder")
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(theme.sidebarBg)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

private struct WaveformScrubber: View {
    let bins: [Double]
    let progress: Double
    let accent: Color
    let muted: Color
    let onSeek: (Double) -> Void

    var body: some View {
        GeometryReader { geo in
            let count = max(1, bins.count)
            let totalWidth = geo.size.width
            let spacing: CGFloat = 2
            let barWidth = max(2, (totalWidth - spacing * CGFloat(count - 1)) / CGFloat(count))
            let clamped = max(0, min(1, progress))

            HStack(alignment: .center, spacing: spacing) {
                ForEach(Array(bins.enumerated()), id: \.offset) { idx, val in
                    let played = (Double(idx) + 0.5) / Double(count) <= clamped
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(played ? accent : muted)
                        .frame(width: barWidth, height: max(4, CGFloat(val) * (geo.size.height - 4)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    onSeek(max(0, min(1, value.location.x / max(1, totalWidth))))
                }
            )
        }
    }
}
