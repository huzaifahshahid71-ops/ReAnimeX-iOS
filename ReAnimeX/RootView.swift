import SwiftUI

struct RootView: View {
    @AppStorage("siteURL") private var siteURL = "https://reanime.to"
    var body: some View {
        TabView {
            AnimeWebView(address: siteURL)
                .tabItem { Label("Browse", systemImage: "play.rectangle") }
            DownloadsView()
                .tabItem { Label("Downloads", systemImage: "arrow.down.circle") }
            SettingsView(siteURL: $siteURL)
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }.tint(.green)
    }
}

struct SettingsView: View {
    @Binding var siteURL: String
    @State private var draft = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("Website") {
                    TextField("https://reanime.to", text: $draft)
                        .textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                    Button("Save website") {
                        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard let url = URL(string: value), url.scheme == "https", url.host != nil else { return }
                        siteURL = url.absoluteString
                    }.disabled(draft.isEmpty)
                }
                Section("About") {
                    LabeledContent("App", value: "Re:anime X for iOS")
                    LabeledContent("Status", value: "Early development")
                    Text("Unofficial companion client. Use only services and content you are authorized to access.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle("Settings").onAppear { draft = siteURL }
        }
    }
}
