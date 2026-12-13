import Foundation
import AVFoundation
import SwiftUI

struct DownloadItem: Identifiable {
    let id: UUID
    var title: String
    var fileURL: URL?
    var progress: Double
    var status: String
    var isHLS: Bool
}

final class DownloadManager: NSObject, ObservableObject, AVAssetDownloadDelegate, URLSessionDownloadDelegate {
    @Published private(set) var items: [DownloadItem] = []
    private var taskIDs: [Int: UUID] = [:]

    private lazy var session: AVAssetDownloadURLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: "com.huzaifahshahid.reanimex.downloads")
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        return AVAssetDownloadURLSession(configuration: config, assetDownloadDelegate: self, delegateQueue: .main)
    }()

    private lazy var fileSession: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: "com.huzaifahshahid.reanimex.direct-downloads")
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    override init() {
        super.init()
        restoreFiles()
    }

    func download(_ url: URL, title: String? = nil, cookies: [HTTPCookie] = [], referer: String? = nil) {
        guard url.scheme == "https" else { return }
        let name = title ?? url.deletingPathExtension().lastPathComponent
        let id = UUID()
        let hls = url.pathExtension.lowercased() == "m3u8"
        items.insert(DownloadItem(id: id, title: name.isEmpty ? "Episode" : name,
                                  fileURL: nil, progress: 0, status: "Preparing", isHLS: hls), at: 0)
        if hls {
            guard let task = session.makeAssetDownloadTask(asset: AVURLAsset(url: url),
                    assetTitle: name, assetArtworkData: nil, options: nil) else {
                update(id, status: "Could not create HLS task")
                return
            }
            task.taskDescription = id.uuidString
            taskIDs[task.taskIdentifier] = id
            update(id, status: "Downloading HLS")
            task.resume()
        } else {
            var request = URLRequest(url: url)
            request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            if let referer { request.setValue(referer, forHTTPHeaderField: "Referer") }
            if !cookies.isEmpty {
                for (key, value) in HTTPCookie.requestHeaderFields(with: cookies) { request.setValue(value, forHTTPHeaderField: key) }
            }
            let task = fileSession.downloadTask(with: request)
            task.taskDescription = id.uuidString
            taskIDs[task.taskIdentifier] = id
            update(id, status: "Downloading")
            task.resume()
        }
    }

    func remove(_ item: DownloadItem) {
        if let url = item.fileURL { try? FileManager.default.removeItem(at: url) }
        items.removeAll { $0.id == item.id }
    }

    private func id(for task: URLSessionTask) -> UUID? {
        task.taskDescription.flatMap(UUID.init(uuidString:)) ?? taskIDs[task.taskIdentifier]
    }

    private func update(_ id: UUID, progress: Double? = nil, status: String? = nil, fileURL: URL? = nil) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        if let progress { items[index].progress = min(1, max(0, progress)) }
        if let status { items[index].status = status }
        if let fileURL { items[index].fileURL = fileURL }
    }

    private func destination(_ name: String, ext: String) -> URL {
        let safe = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("\(safe)-\(UUID().uuidString.prefix(6))").appendingPathExtension(ext)
    }

    private func restoreFiles() {
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        guard let files = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return }
        items = files.map { url in
            DownloadItem(id: UUID(), title: url.deletingPathExtension().lastPathComponent, fileURL: url,
                         progress: 1, status: "Downloaded", isHLS: url.pathExtension == "movpkg")
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let id = id(for: downloadTask) else { return }
        let source = downloadTask.originalRequest?.url
        let target = destination(source?.deletingPathExtension().lastPathComponent ?? "Download",
                                 ext: source?.pathExtension.isEmpty == false ? source!.pathExtension : "mp4")
        do { try FileManager.default.moveItem(at: location, to: target); update(id, progress: 1, status: "Downloaded", fileURL: target) }
        catch { update(id, status: "Save failed: \(error.localizedDescription)") }
    }

    func urlSession(_ session: URLSession, assetDownloadTask: AVAssetDownloadTask, didFinishDownloadingTo location: URL) {
        guard let id = id(for: assetDownloadTask) else { return }
        let name = items.first(where: { $0.id == id })?.title ?? "Episode"
        let target = destination(name, ext: "movpkg")
        do { try FileManager.default.moveItem(at: location, to: target); update(id, progress: 1, status: "Downloaded", fileURL: target) }
        catch { update(id, status: "Save failed: \(error.localizedDescription)") }
    }

    func urlSession(_ session: URLSession, assetDownloadTask: AVAssetDownloadTask,
                    didLoad timeRange: CMTimeRange, totalTimeRangesLoaded loadedTimeRanges: [NSValue],
                    timeRangeExpectedToLoad: CMTimeRange) {
        guard let id = id(for: assetDownloadTask) else { return }
        let loaded = loadedTimeRanges.reduce(0.0) { $0 + CMTimeGetSeconds($1.timeRangeValue.duration) }
        let expected = CMTimeGetSeconds(timeRangeExpectedToLoad.duration)
        if expected > 0 { update(id, progress: loaded / expected, status: "Downloading HLS") }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let id = id(for: task) else { return }
        if let error { update(id, status: "Failed: \(error.localizedDescription)") }
        taskIDs.removeValue(forKey: task.taskIdentifier)
    }
}
