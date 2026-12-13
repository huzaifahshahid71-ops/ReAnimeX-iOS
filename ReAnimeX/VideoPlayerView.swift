import SwiftUI
import AVKit
import MediaPlayer
import AVFAudio

private struct MediaChapter: Identifiable {
    let id = UUID()
    let title: String
    let time: CMTime
}

struct VideoPlayerView: View {
    let url: URL
    let title: String
    @State private var player: AVPlayer
    @State private var audioGroup: AVMediaSelectionGroup?
    @State private var subtitleGroup: AVMediaSelectionGroup?
    @State private var audioOptions: [AVMediaSelectionOption] = []
    @State private var subtitleOptions: [AVMediaSelectionOption] = []
    @State private var chapters: [MediaChapter] = []
    @State private var controlsVisible = true
    @State private var gestureMessage: String?
    @State private var isSeeking = false
    @State private var seekPreview: Double = 0
    @State private var playbackRate: Float = 1
    @State private var timeObserver: Any?
    @State private var didSkipOutro = false
    @AppStorage("streamBufferSeconds") private var bufferSeconds = 30.0
    @AppStorage("skipIntroSeconds") private var skipIntroSeconds = 0.0
    @AppStorage("skipOutroSeconds") private var skipOutroSeconds = 0.0
    @AppStorage("gestureSeekSeconds") private var gestureSeekSeconds = 10.0

    init(url: URL, title: String = "Now Playing") {
        self.url = url
        self.title = title
        _player = State(initialValue: AVPlayer(url: url))
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                VideoPlayerController(player: player)
                    .background(.black)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 28)
                            .onChanged { value in
                                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                                if !isSeeking {
                                    isSeeking = true
                                    seekPreview = CMTimeGetSeconds(player.currentTime())
                                }
                                let delta = Double(value.translation.width / max(geometry.size.width, 1)) * 120
                                seekPreview = max(0, seekPreview + delta)
                                gestureMessage = "Seek to \(timeString(seekPreview))"
                            }
                            .onEnded { value in
                                if isSeeking {
                                    let delta = Double(value.translation.width / max(geometry.size.width, 1)) * 120
                                    let target = max(0, CMTimeGetSeconds(player.currentTime()) + delta)
                                    player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
                                    isSeeking = false
                                    showMessage("Seeking")
                                } else if abs(value.translation.height) > 35 {
                                    let amount = Double(value.translation.height / max(geometry.size.height, 1)) * 0.8
                                    if value.startLocation.x < geometry.size.width / 2 {
                                        let newValue = min(1, max(0, UIScreen.main.brightness - amount))
                                        UIScreen.main.brightness = newValue
                                        showMessage("Brightness \(Int(newValue * 100))%")
                                    } else {
                                        let newValue = min(1, max(0, AVAudioSession.sharedInstance().outputVolume - Float(amount)))
                                        VolumeView.setVolume(newValue)
                                        showMessage("Volume \(Int(newValue * 100))%")
                                    }
                                }
                            }
                    )
                    .simultaneousGesture(
                        SpatialTapGesture(count: 2).onEnded { tap in
                            seek(tap.location.x < geometry.size.width / 2 ? -gestureSeekSeconds : gestureSeekSeconds)
                        }
                    )
                    .onLongPressGesture(minimumDuration: 0.45, pressing: { pressing in
                        if pressing { player.rate = 2; gestureMessage = "2× speed" }
                        else { player.rate = 1; gestureMessage = nil }
                    }, perform: {})
                if controlsVisible {
                    VStack {
                        HStack {
                            Text(title).font(.headline).lineLimit(1)
                            Spacer()
                            trackMenu
                        }.padding()
                        Spacer()
                        if !chapters.isEmpty {
                            chapterStrip
                        }
                        HStack {
                            Button { seek(-gestureSeekSeconds) } label: {
                                Label("−\(Int(gestureSeekSeconds))s", systemImage: "gobackward.10")
                            }
                            Spacer()
                            Button {
                                playbackRate = playbackRate == 1 ? 2 : 1
                                player.rate = playbackRate
                            } label: { Text(playbackRate == 1 ? "1×" : "2×").font(.headline) }
                            Spacer()
                            Button { seek(gestureSeekSeconds) } label: {
                                Label("+\(Int(gestureSeekSeconds))s", systemImage: "goforward.10")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.black.opacity(0.65))
                        .padding()
                    }
                    .foregroundStyle(.white)
                    .transition(.opacity)
                }
                if let gestureMessage {
                    Text(gestureMessage)
                        .font(.title2.bold())
                        .padding(.horizontal, 20).padding(.vertical, 12)
                        .background(.black.opacity(0.7), in: Capsule())
                        .foregroundStyle(.white)
                        .transition(.opacity)
                }
                VolumeView().frame(width: 1, height: 1).opacity(0.01)
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 1) {
                withAnimation(.easeInOut(duration: 0.18)) { controlsVisible.toggle() }
            }
        }
        .background(.black)
        .task { await loadTracksAndChapters() }
        .onAppear {
            player.automaticallyWaitsToMinimizeStalling = true
            player.currentItem?.preferredForwardBufferDuration = bufferSeconds
            player.play()
        }
        .onDisappear {
            player.pause(); player.rate = 1
            if let timeObserver { player.removeTimeObserver(timeObserver) }
            timeObserver = nil
        }
    }

    private var trackMenu: some View {
        Menu {
            if !audioOptions.isEmpty, let group = audioGroup {
                Section("Audio") {
                    ForEach(audioOptions.indices, id: \.self) { index in
                        let option = audioOptions[index]
                        Button(option.displayName) { player.currentItem?.select(option, in: group) }
                    }
                }
            }
            if !subtitleOptions.isEmpty, let group = subtitleGroup {
                Section("Subtitles") {
                    Button("Off") { player.currentItem?.select(nil, in: group) }
                    ForEach(subtitleOptions.indices, id: \.self) { index in
                        let option = subtitleOptions[index]
                        Button(option.displayName) { player.currentItem?.select(option, in: group) }
                    }
                }
            }
            if !chapters.isEmpty {
                Section("Chapters") {
                    ForEach(chapters) { chapter in
                        Button("\(chapter.title) · \(timeString(CMTimeGetSeconds(chapter.time)))") {
                            player.seek(to: chapter.time)
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "captions.bubble.fill")
                .font(.headline).padding(11)
                .background(.ultraThinMaterial, in: Circle())
        }
        .accessibilityLabel("Audio, subtitles and chapters")
    }

    private var chapterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(chapters) { chapter in
                    Button {
                        player.seek(to: chapter.time)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(chapter.title).font(.caption.bold()).lineLimit(1)
                            Text(timeString(CMTimeGetSeconds(chapter.time))).font(.caption2).opacity(0.75)
                        }
                        .padding(10).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }.padding(.horizontal)
        }
    }

    private func seek(_ delta: Double) {
        let target = max(0, CMTimeGetSeconds(player.currentTime()) + delta)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        showMessage(delta < 0 ? "−\(Int(abs(delta))) seconds" : "+\(Int(delta)) seconds")
    }

    private func showMessage(_ message: String) {
        gestureMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            withAnimation { gestureMessage = nil }
        }
    }

    private func timeString(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "0:00" }
        let value = max(0, Int(seconds))
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    @MainActor
    private func loadTracksAndChapters() async {
        guard let asset = player.currentItem?.asset else { return }
        let audio = try? await asset.loadMediaSelectionGroup(for: .audible)
        let subtitles = try? await asset.loadMediaSelectionGroup(for: .legible)
        audioGroup = audio
        subtitleGroup = subtitles
        audioOptions = audio?.options ?? []
        subtitleOptions = subtitles?.options ?? []
        if let groups = try? await asset.loadChapterMetadataGroups(
            withTitleLocale: [Locale.current],
            containingItemsWithCommonKeys: [.commonKeyTitle]
        ) {
            var found: [MediaChapter] = []
            for group in groups {
                guard let item = group.items.first,
                      let name = try? await item.load(.stringValue),
                      !name.isEmpty else { continue }
                found.append(MediaChapter(title: name, time: group.timeRange.start))
            }
            chapters = found.sorted { CMTimeCompare($0.time, $1.time) < 0 }
        }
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
        return vc
    }
    func updateUIViewController(_ vc: AVPlayerViewController, context: Context) {
        if vc.player !== player { vc.player = player }
    }
}

private struct VolumeView: UIViewRepresentable {
    private static weak var volumeSlider: UISlider?
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        DispatchQueue.main.async { Self.volumeSlider = view.subviews.compactMap { $0 as? UISlider }.first }
        return view
    }
    func updateUIView(_ view: MPVolumeView, context: Context) {}
    static func setVolume(_ value: Float) {
        DispatchQueue.main.async {
            volumeSlider?.setValue(value, animated: false)
            volumeSlider?.sendActions(for: .valueChanged)
        }
    }
}
