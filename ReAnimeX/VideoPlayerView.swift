import SwiftUI
import AVKit

struct VideoPlayerView: View {
    let url: URL
    let title: String
    @State private var player: AVPlayer
    @State private var audioGroup: AVMediaSelectionGroup?
    @State private var subtitleGroup: AVMediaSelectionGroup?
    @State private var audioOptions: [AVMediaSelectionOption] = []
    @State private var subtitleOptions: [AVMediaSelectionOption] = []

    init(url: URL, title: String = "Now Playing") {
        self.url = url
        self.title = title
        _player = State(initialValue: AVPlayer(url: url))
    }

    var body: some View {
        GeometryReader { geometry in
            VideoPlayerController(player: player)
                .background(.black)
                .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { tap in
                    let delta = tap.location.x < geometry.size.width / 2 ? -10.0 : 10.0
                    let seconds = max(0, CMTimeGetSeconds(player.currentTime()) + delta)
                    player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
                })
                .overlay(alignment: .topTrailing) {
                    if !audioOptions.isEmpty || !subtitleOptions.isEmpty {
                        trackMenu
                            .padding(.top, 14)
                            .padding(.trailing, 14)
                    }
                }
                .accessibilityLabel(title)
        }
        .background(.black)
        .task { await loadTracks() }
        .onAppear {
            player.automaticallyWaitsToMinimizeStalling = true
            player.currentItem?.preferredForwardBufferDuration = 25
            player.play()
        }
        .onDisappear { player.pause() }
    }

    private var trackMenu: some View {
        Menu {
            if !audioOptions.isEmpty, let group = audioGroup {
                Section("Audio") {
                    ForEach(audioOptions.indices, id: \.self) { index in
                        let option = audioOptions[index]
                        Button {
                            player.currentItem?.select(option, in: group)
                        } label: {
                            Text(option.displayName)
                        }
                    }
                }
            }
            if !subtitleOptions.isEmpty, let group = subtitleGroup {
                Section("Subtitles") {
                    Button("Off") { player.currentItem?.select(nil, in: group) }
                    ForEach(subtitleOptions.indices, id: \.self) { index in
                        let option = subtitleOptions[index]
                        Button {
                            player.currentItem?.select(option, in: group)
                        } label: {
                            Text(option.displayName)
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "captions.bubble.fill")
                .font(.headline)
                .padding(11)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
        }
        .accessibilityLabel("Audio and subtitle tracks")
    }

    @MainActor
    private func loadTracks() async {
        guard let asset = player.currentItem?.asset else { return }
        let audio = try? await asset.loadMediaSelectionGroup(for: .audible)
        let subtitles = try? await asset.loadMediaSelectionGroup(for: .legible)
        audioGroup = audio
        subtitleGroup = subtitles
        audioOptions = audio?.options ?? []
        subtitleOptions = subtitles?.options ?? []
    }
}

private struct VideoPlayerController: UIViewControllerRepresentable {
    let player: AVPlayer
    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        vc.player = player
        vc.showsPlaybackControls = true
        vc.allowsPictureInPicturePlayback = true
        vc.canStartPictureInPictureAutomaticallyFromInline = true
        vc.updatesNowPlayingInfoCenter = true
        vc.entersFullScreenWhenPlaybackBegins = false
        vc.exitsFullScreenWhenPlaybackEnds = false
        return vc
    }
    func updateUIViewController(_ vc: AVPlayerViewController, context: Context) {
        if vc.player !== player { vc.player = player }
    }
}
