import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var downloads: DownloadManager
    var body: some View {
        NavigationStack {
            List {
                if downloads.items.isEmpty {
                    ContentUnavailableView("No downloads yet", systemImage: "arrow.down.circle",
                                           description: Text("Downloaded files will appear here."))
                }
                ForEach(downloads.items) { item in
                    ShareLink(item: item.fileURL) { Label(item.title, systemImage: "doc") }
                }
            }.navigationTitle("Downloads")
        }
    }
}
