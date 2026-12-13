import SwiftUI
import WebKit

private struct PlayerTarget: Identifiable {
    let id = UUID()
    let url: URL
}

struct RootView: View {
    @AppStorage("siteURL") private var siteURL = "https://reanime.to"
    @AppStorage("adBlockEnabled") private var adBlockEnabled = true
    @AppStorage("selectedProfileID") private var selectedProfileID = "default"
    @EnvironmentObject private var downloads: DownloadManager
    @State private var tab = 0
    @State private var browser: WKWebView?
    @State private var playerTarget: PlayerTarget?

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                AnimeWebView(address: siteURL, adBlockEnabled: adBlockEnabled, profileID: selectedProfileID,
                             onWebViewReady: { browser = $0 })
                    .id(selectedProfileID)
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

            SettingsView(siteURL: $siteURL, adBlockEnabled: $adBlockEnabled, selectedProfileID: $selectedProfileID)
                .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }.tag(2)
        }
        .tint(.purple)
        .fullScreenCover(item: $playerTarget) { target in
            NavigationStack {
                VideoPlayerView(url: target.url, title: target.url.lastPathComponent)
                    .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { playerTarget = nil } } }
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
    private func openCurrentMediaInPlayer() { currentMedia { playerTarget = PlayerTarget(url: $0) } }
    private func downloadCurrentMedia() { currentMedia { downloads.download($0) } }
}

struct SettingsView: View {
    @Binding var siteURL: String
    @Binding var adBlockEnabled: Bool
    @Binding var selectedProfileID: String
    @AppStorage("customDomains") private var customDomainsRaw = "[]"
    @AppStorage("customBlockedHosts") private var customBlockedHostsRaw = "[]"
    @AppStorage("streamBufferSeconds") private var streamBufferSeconds = 30.0
    @AppStorage("skipIntroSeconds") private var skipIntroSeconds = 0.0
    @AppStorage("skipOutroSeconds") private var skipOutroSeconds = 0.0
    @AppStorage("gestureSeekSeconds") private var gestureSeekSeconds = 10.0
    @State private var draft = ""
    @State private var newHost = ""
    @State private var showSaved = false
    @State private var profileName = ""
    private let builtInDomains = ["https://reanime.to", "https://reanime.cz"]
    private var customDomains: [String] { (try? JSONDecoder().decode([String].self, from: Data(customDomainsRaw.utf8))) ?? [] }
    private var blockedHosts: [String] { (try? JSONDecoder().decode([String].self, from: Data(customBlockedHostsRaw.utf8))) ?? [] }
    private var profiles: [BrowserProfile] { ProfileStore.load() }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "play.rectangle.fill").font(.system(size: 27, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 58, height: 58)
                            .background(LinearGradient(colors: [.purple, .blue], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 17))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Re:anime X").font(.headline)
                            Text("Unofficial iOS companion").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("iOS").font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 6).background(.thinMaterial, in: Capsule())
                    }.padding(.vertical, 5).reGlass(in: RoundedRectangle(cornerRadius: 20))
                }.listRowBackground(Color.clear)

                Section("Site domains") {
                    ForEach(builtInDomains + customDomains, id: \.self) { domain in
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
                        .swipeActions {
                            if customDomains.contains(domain) {
                                Button(role: .destructive) { saveDomains(customDomains.filter { $0 != domain }) } label: { Label("Delete", systemImage: "trash") }
                            }
                        }
                    }
                    HStack {
                        TextField("https://custom-domain", text: $draft).textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                        Button("Add") { addDomain() }.disabled(draft.isEmpty)
                    }
                }

                Section("Browser profiles") {
                    Picker("Active profile", selection: $selectedProfileID) {
                        ForEach(profiles) { profile in Text(profile.name).tag(profile.id) }
                    }
                    HStack {
                        TextField("New profile name", text: $profileName)
                        Button("Add") {
                            let value = profileName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !value.isEmpty else { return }
                            var list = profiles
                            let profile = BrowserProfile(id: UUID().uuidString, name: value)
                            list.append(profile)
                            ProfileStore.save(list)
                            selectedProfileID = profile.id
                            profileName = ""
                        }.disabled(profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    Text("Each profile uses a separate WebKit website-data store on iOS 17+. On iOS 16 profiles are isolated in memory and their cookies do not persist after relaunch.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Ad & tracker blocking") {
                    Toggle(isOn: $adBlockEnabled) { Label("Enable content blocking", systemImage: "shield.lefthalf.filled") }
                    ForEach(blockedHosts, id: \.self) { host in
                        HStack {
                            Text(host).font(.subheadline)
                            Spacer()
                            Button(role: .destructive) { saveHosts(blockedHosts.filter { $0 != host }) } label: { Image(systemName: "minus.circle") }
                        }
                    }
                    HStack {
                        TextField("example-ad-domain.com", text: $newHost).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Button("Block") { addHost() }.disabled(newHost.isEmpty)
                    }
                    Text("Custom entries block matching hostnames and subdomains. This is a domain blocklist, not a full EasyList/uBlock filter engine.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Streaming") {
                    VStack(alignment: .leading) {
                        LabeledContent("Forward buffer", value: "\(Int(streamBufferSeconds)) seconds")
                        Slider(value: $streamBufferSeconds, in: 5...90, step: 5)
                    }
                    VStack(alignment: .leading) {
                        LabeledContent("Double-tap seek", value: "\(Int(gestureSeekSeconds)) seconds")
                        Slider(value: $gestureSeekSeconds, in: 5...30, step: 5)
                    }
                    VStack(alignment: .leading) {
                        LabeledContent("Skip intro", value: "\(Int(skipIntroSeconds)) seconds")
                        Slider(value: $skipIntroSeconds, in: 0...180, step: 5)
                    }
                    VStack(alignment: .leading) {
                        LabeledContent("Skip outro", value: "\(Int(skipOutroSeconds)) seconds")
                        Slider(value: $skipOutroSeconds, in: 0...180, step: 5)
                    }
                    Text("AVPlayer controls the HLS segment pipeline. Buffer tuning is available; Android-style custom segment prefetch and cache orchestration are not exposed by AVFoundation.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("About") {
                    LabeledContent("Version", value: "0.3.0-dev")
                    Link("Source code", destination: URL(string: "https://github.com/huzaifahshahid71-ops/ReAnimeX-iOS")!)
                    Text("Unofficial client. Use only services and content you are authorized to access.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .onAppear { draft = siteURL }
            .onChange(of: selectedProfileID) { _ in showSaved = true }
            .alert("Settings updated", isPresented: $showSaved) { Button("OK", role: .cancel) {} }
        }
    }

    private func addDomain() {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: value), url.scheme == "https", let host = url.host, !host.isEmpty else { return }
        if !builtInDomains.contains(value), !customDomains.contains(value) { saveDomains(customDomains + [value]) }
        siteURL = url.absoluteString
        showSaved = true
    }
    private func saveDomains(_ list: [String]) {
        if let data = try? JSONEncoder().encode(list), let value = String(data: data, encoding: .utf8) { customDomainsRaw = value }
    }
    private func addHost() {
        let host = newHost.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard host.contains("."), !host.contains("/"), !host.contains(" ") else { return }
        saveHosts(Array(Set(blockedHosts + [host])).sorted())
        newHost = ""
    }
    private func saveHosts(_ list: [String]) {
        if let data = try? JSONEncoder().encode(list), let value = String(data: data, encoding: .utf8) { customBlockedHostsRaw = value }
    }
}

private struct BrowserProfile: Codable, Identifiable {
    let id: String
    let name: String
}
private enum ProfileStore {
    static let key = "browserProfiles"
    static func load() -> [BrowserProfile] {
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([BrowserProfile].self, from: data), !list.isEmpty { return list }
        let initial = [BrowserProfile(id: "default", name: "Default")]
        save(initial)
        return initial
    }
    static func save(_ list: [BrowserProfile]) {
        if let data = try? JSONEncoder().encode(list) { UserDefaults.standard.set(data, forKey: key) }
    }
}

private extension View {
    @ViewBuilder
    func reGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) { self.glassEffect(.regular, in: shape) }
        else { self.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(.white.opacity(0.12), lineWidth: 1)) }
    }
}
