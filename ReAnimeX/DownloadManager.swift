import Foundation
import SwiftUI

struct DownloadItem: Identifiable {
    let id: UUID
    let title: String
    let fileURL: URL
}

final class DownloadManager: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published private(set) var items: [DownloadItem] = []
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: "com.huzaifahshahid.reanimex.downloads")
        config.isDiscretionary = false
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()
    func download(_ url: URL) {
        guard url.scheme == "https" else { return }
        session.downloadTask(with: url).resume()
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let rawName = downloadTask.originalRequest?.url?.lastPathComponent ?? UUID().uuidString
        let name = rawName.isEmpty ? UUID().uuidString : rawName
        let destination = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(name)
        do {
            if FileManager.default.fileExists(atPath: destination.path) { try FileManager.default.removeItem(at: destination) }
            try FileManager.default.moveItem(at: location, to: destination)
            DispatchQueue.main.async { self.items.append(DownloadItem(id: UUID(), title: name, fileURL: destination)) }
        } catch { print("Download save failed: \(error)") }
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error { print("Download failed: \(error)") }
    }
}
