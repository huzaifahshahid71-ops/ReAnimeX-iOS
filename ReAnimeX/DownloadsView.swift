import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var downloads: DownloadManager
    var body: some View {
        NavigationStack {
            Group {
                if downloads.items.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "arrow.down.circle").font(.system(size: 42)).foregroundStyle(.secondary)
                        Text("No downloads yet").font(.headline)
                        Text("Downloaded files will appear here.").font(.subheadline).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(downloads.items) { item in
                            ShareLink(item: item.fileURL) { Label(item.title, systemImage: "doc") }
                        }
                    }
                }
            }.navigationTitle("Downloads")
        }
    }
}
