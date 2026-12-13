import SwiftUI
import AVKit

struct VideoPlayerView: View {
    let url: URL
    let title: String
    @State private var player: AVPlayer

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
                .accessibilityLabel(title)
        }
        .background(.black)
        .onAppear {
            player.automaticallyWaitsToMinimizeStalling = true
            player.play()
        }
        .onDisappear { player.pause() }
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
