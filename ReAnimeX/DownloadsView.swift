import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var downloads: DownloadManager
    @State private var selected: DownloadItem?
    @State private var searchText = ""

    private var filteredItems: [DownloadItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = downloads.items.filter {
            query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)
                || $0.animeTitle.localizedCaseInsensitiveContains(query)
                || $0.episodeLabel.localizedCaseInsensitiveContains(query)
        }
        return matching.sorted {
            if $0.animeTitle.localizedCaseInsensitiveCompare($1.animeTitle) != .orderedSame {
                return $0.animeTitle.localizedCaseInsensitiveCompare($1.animeTitle) == .orderedAscending
            }
            return $0.episodeNumber < $1.episodeNumber
        }
    }

    private var animeGroups: [String] {
        Array(Set(filteredItems.map(\.animeTitle))).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            Group {
                if downloads.items.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "arrow.down.circle").font(.system(size: 46)).foregroundStyle(.secondary)
                        Text("No downloads yet").font(.headline)
                        Text("Downloaded episodes will be grouped by anime and episode here.")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredItems.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").font(.system(size: 36)).foregroundStyle(.secondary)
                        Text("No matching downloads").font(.headline)
                        Text("Try another anime or episode title.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(animeGroups, id: \.self) { anime in
                            Section(anime) {
                                ForEach(filteredItems.filter { $0.animeTitle == anime }) { item in
                                    HStack(spacing: 12) {
                                        Image(systemName: item.isHLS ? "film.stack" : "video")
                                            .font(.title2).foregroundStyle(.tint).frame(width: 40, height: 40)
                                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(item.episodeLabel).font(.subheadline.weight(.semibold)).lineLimit(1)
                                            if item.fileURL == nil {
                                                ProgressView(value: item.progress)
                                                HStack {
                                                    Text(item.status).font(.caption).foregroundStyle(.secondary)
                                                    Spacer()
                                                    if item.status == "Downloading" || item.status == "Downloading HLS" {
                                                        Text("\(Int(item.progress * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                                    }
                                                }
                                            } else {
                                                Text(item.isHLS ? "Offline HLS package" : "Downloaded file")
                                                    .font(.caption).foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer()
                                        if let url = item.fileURL {
                                            Menu {
                                                Button { selected = item } label: { Label("Play", systemImage: "play.fill") }
                                                ShareLink(item: url) { Label("Export", systemImage: "square.and.arrow.up") }
                                                Button(role: .destructive) { downloads.remove(item) } label: { Label("Delete", systemImage: "trash") }
                                            } label: { Image(systemName: "ellipsis.circle").font(.title3) }
                                        }
                                    }.padding(.vertical, 4)
                                }
                            }
                        }
                    }.listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Downloads")
            .searchable(text: $searchText, prompt: "Search anime or episode")
            .fullScreenCover(item: $selected) { item in
                if let url = item.fileURL {
                    NavigationStack {
                        VideoPlayerView(url: url, title: item.title)
                            .navigationTitle(item.title).navigationBarTitleDisplayMode(.inline)
                            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { selected = nil } } }
                    }.preferredColorScheme(.dark)
                }
            }
        }
    }
}
