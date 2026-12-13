import SwiftUI

@main
struct ReAnimeXApp: App {
    @StateObject private var downloads = DownloadManager()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(downloads).preferredColorScheme(.dark)
        }
    }
}
