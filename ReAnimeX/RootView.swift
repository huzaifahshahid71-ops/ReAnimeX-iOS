import SwiftUI
import WebKit

private struct PlayerTarget: Identifiable {
    let id = UUID()
    let url: URL
}

struct RootView: View {
    @AppStorage("siteURL") private var siteURL = "https://reanime.to"
    @AppStorage("adBlockEnabled") private var adBlockEnabled = true
    @EnvironmentObject private var downloads: DownloadManager
    @State private var tab = 0
    @State private var browser: WKWebView?
    @State private var playerTarget: PlayerTarget?

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                AnimeWebView(address: siteURL, adBlockEnabled: adBlockEnabled, onWebViewReady: { browser = $0 })
                    .navigationTitle("Watch").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .principal) {
                            Label("Re:anime X", systemImage: "play.rectangle.fill").font(.headline)
                        }
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Menu {
                                Button { openCurrentMediaInPlayer() } label: { Label("Play in native player", systemImage: "play.rectangle") }
                                Button { downloadCurrentMedia() } label: { Label("Download current video", systemImage: "arrow.down.to.line") }
                                Button { tab = 1 } label: { Label("Downloads", systemImage: "folder") }
                            } label: {
                                Image(systemName: "ellipsis.circle").font(.title3).padding(6).reGlass(in: Circle())
                            }
                        }
                    }
            }.tabItem { Label("Watch", systemImage: "play.rectangle") }.tag(0)

            DownloadsView().environmentObject(downloads)
                .tabItem { Label("Downloads", systemImage: "arrow.down.circle") }.tag(1)

            SettingsView(siteURL: $siteURL, adBlockEnabled: $adBlockEnabled)
                .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }.tag(2)
        }
        .tint(.purple)
        .fullScreenCover(item: $playerTarget) { target in
            NavigationStack {
                VideoPlayerView(url: target.url, title: target.url.lastPathComponent)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("Done") { playerTarget = nil }
                        }
                    }
            }.preferredColorScheme(.dark)
        }
    }

    private func currentMedia(_ completion: @escaping (URL) -> Void) {
        let script = "(function(){const v=document.querySelector('video');return v?.currentSrc || v?.querySelector('source')?.src || '';})()"
        browser?.evaluateJavaScript(script) { value, _ in
            guard let raw = value as? String, let url = URL(string: raw),
                  url.scheme?.lowercased() == "https" else { return }
            DispatchQueue.main.async { completion(url) }
        }
    }

    private func openCurrentMediaInPlayer() {
        currentMedia { playerTarget = PlayerTarget(url: $0) }
    }

    private func downloadCurrentMedia() {
        currentMedia { downloads.download($0) }
    }
}

struct SettingsView: View {
    @Binding var siteURL: String
    @Binding var adBlockEnabled: Bool
    @State private var draft = ""
    @State private var showSaved = false
    private let mirrors = ["https://reanime.to", "https://reanime.cz"]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "play.rectangle.fill")
                            .font(.system(size: 27, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 58, height: 58)
                            .background(LinearGradient(colors: [.purple, .blue], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 17))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Re:anime X").font(.headline)
                            Text("Unofficial iOS companion").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("iOS").font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 6).background(.thinMaterial, in: Capsule())
                    }.padding(.vertical, 5).padding(.horizontal, 3).reGlass(in: RoundedRectangle(cornerRadius: 20))
                }.listRowBackground(Color.clear)

                Section("Site domain") {
                    ForEach(mirrors, id: \.self) { domain in
                        Button {
                            siteURL = domain
                            draft = domain
                        } label: {
                            HStack {
                                Text(URL(string: domain)?.host ?? domain).foregroundStyle(.primary)
                                Spacer()
                                if siteURL == domain { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }
                        }
                    }
                    HStack {
                        TextField("https://custom-domain", text: $draft)
                            .textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                        Button("Save") { saveDomain() }.disabled(draft.isEmpty)
                    }
                }

                Section("Privacy") {
                    Toggle(isOn: $adBlockEnabled) {
                        Label("Block common ad hosts", systemImage: "shield.lefthalf.filled")
                    }
                    Text("Uses an on-device WebKit content rule list for common advertising and pop-up hosts.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Player") {
                    Label("Native playback & system controls", systemImage: "play.rectangle.on.rectangle")
                    Label("Picture in Picture", systemImage: "pip")
                    Label("HLS offline packages", systemImage: "arrow.down.to.line")
                    Text("Subtitle/audio track controls, custom gestures, chapter skipping and advanced PiP styling are still being ported.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("About") {
                    LabeledContent("Version", value: "0.2.0-dev")
                    Link("Source code", destination: URL(string: "https://github.com/huzaifahshahid71-ops/ReAnimeX-iOS")!)
                    Text("Independent, unofficial companion client. Use only services and content you are authorized to access.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .onAppear { draft = siteURL }
            .alert("Domain updated", isPresented: $showSaved) { Button("OK", role: .cancel) {} }
        }
    }

    private func saveDomain() {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: value), url.scheme == "https", url.host != nil else { return }
        siteURL = url.absoluteString
        showSaved = true
    }
}

private extension View {
    @ViewBuilder
    func reGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.12), lineWidth: 1))
        }
    }
}
