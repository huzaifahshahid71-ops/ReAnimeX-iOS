import SwiftUI
import UIKit
import WebKit

private struct PlayerTarget: Identifiable {
    let id = UUID()
    let url: URL
}

struct RootView: View {
    @AppStorage("siteURL") private var siteURL = "https://reanime.to"
    @AppStorage("adBlockEnabled") private var adBlockEnabled = true
    @AppStorage("accentHex") private var accentHex = "#ABF505"
    @EnvironmentObject private var downloads: DownloadManager
    @State private var tab = 0
    @State private var browser: WKWebView?
    @State private var playerTarget: PlayerTarget?
    @State private var downloadError: String?

    var body: some View {
        TabView(selection: $tab) {
            AnimeWebView(address: siteURL, adBlockEnabled: adBlockEnabled, onWebViewReady: { browser = $0 })
                .toolbar(.hidden, for: .navigationBar)
                .tabItem { Label("Watch", systemImage: "play.rectangle.fill") }.tag(0)

            DownloadsView().environmentObject(downloads)
                .tabItem { Label("Downloads", systemImage: "arrow.down.circle") }.tag(1)

            SettingsView(siteURL: $siteURL, adBlockEnabled: $adBlockEnabled, accentHex: $accentHex, onDownloadCurrentMedia: downloadCurrentMedia)
                .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }.tag(2)
        }
        .tint(Color(hex: accentHex))
        .toolbarBackground(Color.black, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .alert("Unable to download", isPresented: Binding(get: { downloadError != nil }, set: { if !$0 { downloadError = nil } })) { Button("OK", role: .cancel) { downloadError = nil } } message: { Text(downloadError ?? "No downloadable media found.") }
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

    private func currentMedia(_ completion: @escaping (URL, String, [HTTPCookie], String?) -> Void) {
        guard let browser else { downloadError = "Open an episode first, then try again."; return }
        let script = """
        (() => {
          const v = document.querySelector('video');
          const candidates = [v && v.currentSrc, v && v.src,
            ...(v ? Array.from(v.querySelectorAll('source')).map(x => x.src) : []),
            ...performance.getEntriesByType('resource').map(x => x.name)].filter(Boolean);
          const url = candidates.find(x => /^https?:/i.test(x) && /\\.(m3u8|mp4|m4v|mov|webm)(?:$|[?#])/i.test(x))
            || (v && v.currentSrc) || '';
          const title = document.querySelector('[class*=episode-title],.episode-title,[class*=watch-title],h1')?.textContent?.trim()
            || document.querySelector('meta[property="og:title"]')?.content || document.title
            || location.pathname.split('/').filter(Boolean).pop() || 'Episode';
          return { url, title };
        })()
        """
        browser.evaluateJavaScript(script) { value, error in
            guard error == nil, let result = value as? [String: Any], let raw = result["url"] as? String, let url = URL(string: raw), ["https", "http"].contains(url.scheme?.lowercased() ?? "") else {
                DispatchQueue.main.async { self.downloadError = "This player uses a protected or blob-based stream. A direct media URL isn't exposed, so this source needs a site-specific downloader." }
                return
            }
            let title = (result["title"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Episode"
            browser.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                DispatchQueue.main.async { completion(url, title, cookies, browser.url?.absoluteString) }
            }
        }
    }
    private func openCurrentMediaInPlayer() {
        currentMedia { url, _, _, _ in playerTarget = PlayerTarget(url: url) }
    }

    private func downloadCurrentMedia() {
        currentMedia { url, title, cookies, referer in downloads.download(url, title: title, cookies: cookies, referer: referer) }
    }
}

struct SettingsView: View {
    @Binding var siteURL: String
    @Binding var adBlockEnabled: Bool
    @Binding var accentHex: String
    var onDownloadCurrentMedia: () -> Void
    @State private var pickedAccent = Color(red: 0.67, green: 0.96, blue: 0.02)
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
                            .background(LinearGradient(colors: [Color(red: 0.72, green: 1.0, blue: 0.0), Color(red: 0.42, green: 0.78, blue: 0.0)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 17))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Re:anime X").font(.headline)
                            Text("Unofficial iOS companion").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("iOS").font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 6).background(.thinMaterial, in: Capsule())
                    }.padding(.vertical, 5).padding(.horizontal, 3).reGlass(in: RoundedRectangle(cornerRadius: 20))
                    Button(action: onDownloadCurrentMedia) { Label("Download current episode", systemImage: "arrow.down.to.line").frame(maxWidth: .infinity).padding(.vertical, 12) }.buttonStyle(.borderedProminent).tint(Color(red: 0.67, green: 0.96, blue: 0.02)).foregroundStyle(.black)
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

                Section("Appearance") {
                    ColorPicker("Liquid Glass accent", selection: $pickedAccent, supportsOpacity: false)
                    Text("Re:Anime lime is the default. Choose any accent color for selected tabs, controls and glass highlights.")
                        .font(.footnote).foregroundStyle(.secondary)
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
            .onAppear { draft = siteURL; pickedAccent = Color(hex: accentHex) }
            .onChange(of: pickedAccent) { _, newValue in accentHex = newValue.hexString }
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

private extension Color {
    init(hex: String) {
        let value = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let number = UInt64(value, radix: 16) ?? 0xABF505
        self.init(.sRGB, red: Double((number >> 16) & 0xFF) / 255, green: Double((number >> 8) & 0xFF) / 255, blue: Double(number & 0xFF) / 255, opacity: 1)
    }
    var hexString: String {
        #if canImport(UIKit)
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        #else
        return "#ABF505"
        #endif
    }
}
