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
    @State private var downloadMessage: String?
    @State private var isStartingDownload = false

    var body: some View {
        TabView(selection: $tab) {
            AnimeWebView(address: siteURL, adBlockEnabled: adBlockEnabled, onWebViewReady: { browser = $0 })
                .toolbar(.hidden, for: .navigationBar)
                .tabItem { Label("Watch", systemImage: "play.rectangle.fill") }.tag(0)
            DownloadsView().environmentObject(downloads)
                .tabItem { Label("Downloads", systemImage: "arrow.down.circle") }.tag(1)
            SettingsView(siteURL: $siteURL, adBlockEnabled: $adBlockEnabled, accentHex: $accentHex)
                .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }.tag(2)
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 2) {
                    navigationButton("Watch", icon: "play.rectangle.fill", index: 0)
                    navigationButton("Downloads", icon: "arrow.down.circle", index: 1)
                    navigationButton("Settings", icon: "slider.horizontal.3", index: 2)
                }
                .padding(5)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.10), lineWidth: 1))
                Button(action: downloadCurrentEpisode) {
                    HStack(spacing: 8) {
                        if isStartingDownload { ProgressView().tint(.black) }
                        else { Image(systemName: "arrow.down.to.line") }
                        Text("Download").font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 17).frame(height: 52)
                    .background(Color(hex: accentHex), in: Capsule())
                }
                .disabled(isStartingDownload)
                .accessibilityLabel("Download current episode")
                .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
            }
            .padding(.horizontal, 12).padding(.top, 9).padding(.bottom, 5)
            .background(.ultraThinMaterial)
        }
        .tint(Color(hex: accentHex))
        .alert("Episode download", isPresented: Binding(get: { downloadMessage != nil }, set: { if !$0 { downloadMessage = nil } })) {
            Button("OK", role: .cancel) { downloadMessage = nil }
        } message: { Text(downloadMessage ?? "") }
        .fullScreenCover(item: $playerTarget) { target in
            NavigationStack {
                VideoPlayerView(url: target.url, title: target.url.lastPathComponent)
                    .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { playerTarget = nil } } }
            }.preferredColorScheme(.dark)
        }
    }

    private func navigationButton(_ title: String, icon: String, index: Int) -> some View {
        Button { tab = index } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold))
                Text(title).font(.system(size: 9, weight: .medium))
            }
            .foregroundStyle(tab == index ? Color(hex: accentHex) : .secondary)
            .frame(maxWidth: .infinity).frame(height: 43)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == index ? .isSelected : [])
    }

    private func downloadCurrentEpisode() {
        guard !isStartingDownload else { return }
        guard let browser else { downloadMessage = "Open an episode first, then tap Download."; return }
        isStartingDownload = true
        let script = """
        (() => {
          const urls = [];
          for (const f of document.querySelectorAll('iframe')) { try { urls.push(new URL(f.src, location.href).href); } catch (_) {} }
          for (const a of document.querySelectorAll('a[href]')) { try { urls.push(new URL(a.href, location.href).href); } catch (_) {} }
          const hit = urls.find(x => /flixcloud\\.cc\\/(?:e|d)\\/[a-z0-9]+/i.test(x));
          const aid = hit?.match(/flixcloud\\.cc\\/(?:e|d)\\/([a-z0-9]+)/i)?.[1];
          const title = document.querySelector('[class*=episode-title],.episode-title,[class*=watch-title],h1')?.textContent?.trim()
            || document.querySelector('meta[property="og:title"]')?.content || document.title || 'Episode';
          return { aid, title, source: hit || '' };
        })()
        """
        browser.evaluateJavaScript(script) { value, error in
            DispatchQueue.main.async {
                guard error == nil, let result = value as? [String: Any],
                      let aid = result["aid"] as? String, !aid.isEmpty else {
                    isStartingDownload = false
                    downloadMessage = "Couldn't find this episode's FlixCloud download source. Make sure the episode is open and the FlixCloud server is selected."
                    return
                }
                let title = (result["title"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Episode"
                downloads.downloadFlixCloud(aid: aid, title: title) { success, message in
                    DispatchQueue.main.async {
                        isStartingDownload = false
                        downloadMessage = message
                        if success { tab = 1 }
                    }
                }
            }
        }
    }
}

struct SettingsView: View {
    @Binding var siteURL: String
    @Binding var adBlockEnabled: Bool
    @Binding var accentHex: String
    @State private var pickedAccent = Color(red: 0.67, green: 0.96, blue: 0.02)
    @State private var draft = ""
    @State private var showSaved = false
    private let mirrors = ["https://reanime.to", "https://reanime.cz"]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "play.rectangle.fill").font(.system(size: 27, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 58, height: 58)
                            .background(LinearGradient(colors: [Color(red: 0.72, green: 1.0, blue: 0.0), Color(red: 0.42, green: 0.78, blue: 0.0)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 17))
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
                        Button { siteURL = domain; draft = domain } label: {
                            HStack {
                                Text(URL(string: domain)?.host ?? domain).foregroundStyle(.primary)
                                Spacer()
                                if siteURL == domain { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }
                        }
                    }
                    HStack {
                        TextField("https://custom-domain", text: $draft).textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                        Button("Save") { saveDomain() }.disabled(draft.isEmpty)
                    }
                }
                Section("Appearance") {
                    ColorPicker("Liquid Glass accent", selection: $pickedAccent, supportsOpacity: false)
                    Text("Re:Anime lime is the default. Choose any accent color for selected tabs, controls and glass highlights.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Privacy") {
                    Toggle(isOn: $adBlockEnabled) { Label("Block common ad hosts", systemImage: "shield.lefthalf.filled") }
                    Text("Uses an on-device WebKit content rule list for common advertising and pop-up hosts.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Player") {
                    Label("Native playback & system controls", systemImage: "play.rectangle.on.rectangle")
                    Label("Picture in Picture", systemImage: "pip")
                    Label("FlixCloud direct MKV downloads", systemImage: "arrow.down.to.line")
                    Text("Downloads are resolved through the host's direct-download flow; blob-based player URLs are not used.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("About") {
                    LabeledContent("Version", value: "0.3.0-dev")
                    Link("Source code", destination: URL(string: "https://github.com/huzaifahshahid71-ops/ReAnimeX-iOS")!)
                    Text("Independent, unofficial companion client. Use only services and content you are authorized to access.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .onAppear { draft = siteURL; pickedAccent = Color(hex: accentHex) }
            .onChange(of: pickedAccent) { newValue in accentHex = newValue.hexString }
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
    @ViewBuilder func reGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) { self.glassEffect(.regular, in: shape) }
        else { self.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(.white.opacity(0.12), lineWidth: 1)) }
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
        let ui = UIColor(self); var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        #else
        return "#ABF505"
        #endif
    }
}
