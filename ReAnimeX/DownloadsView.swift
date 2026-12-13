import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var downloads: DownloadManager
    @State private var selected: DownloadItem?

    var body: some View {
        NavigationStack {
            Group {
                if downloads.items.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "arrow.down.circle").font(.system(size: 46)).foregroundStyle(.secondary)
                        Text("No downloads yet").font(.headline)
                        Text("HLS packages and direct media downloads will appear here.")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(downloads.items) { item in
                            HStack(spacing: 12) {
                                Image(systemName: item.isHLS ? "film.stack" : "video")
                                    .font(.title2).foregroundStyle(.purple).frame(width: 40, height: 40)
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    if item.fileURL == nil {
                                        ProgressView(value: item.progress)
                                        Text(item.status).font(.caption).foregroundStyle(.secondary)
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
                    }.listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Downloads")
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
