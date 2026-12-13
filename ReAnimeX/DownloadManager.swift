import Foundation
import AVFoundation
import SwiftUI

struct DownloadItem: Identifiable {
    let id: UUID
    var title: String
    var animeTitle: String
    var episodeLabel: String
    var episodeNumber: Double
    var fileURL: URL?
    var progress: Double
    var status: String
    var isHLS: Bool
}

final class DownloadManager: NSObject, ObservableObject, AVAssetDownloadDelegate, URLSessionDownloadDelegate {
    @Published private(set) var items: [DownloadItem] = []
    private var taskIDs: [Int: UUID] = [:]
    private var forcedExtensions: [Int: String] = [:]

    private lazy var session: AVAssetDownloadURLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: "com.huzaifahshahid.reanimex.downloads")
        config.isDiscretionary = false; config.sessionSendsLaunchEvents = true
        return AVAssetDownloadURLSession(configuration: config, assetDownloadDelegate: self, delegateQueue: .main)
    }()
    private lazy var fileSession: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: "com.huzaifahshahid.reanimex.direct-downloads")
        config.isDiscretionary = false; config.sessionSendsLaunchEvents = true
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    override init() { super.init(); restoreFiles() }

    func downloadFlixCloud(aid: String, title: String, completion: @escaping (Bool, String) -> Void) {
        let parsed = Self.parseEpisode(title)
        let id = UUID()
        items.insert(DownloadItem(id: id, title: parsed.displayTitle, animeTitle: parsed.anime,
            episodeLabel: parsed.episode, episodeNumber: parsed.number, fileURL: nil,
            progress: 0, status: "Preparing FlixCloud download…", isHLS: false), at: 0)
        Task {
            do {
                let url = try await FlixCloudDirectDownloader().resolveDownloadURL(episodeID: aid)
                await MainActor.run {
                    self.startFileDownload(url, id: id, forcedExtension: "mkv")
                    completion(true, "Download started. Progress is now available in Downloads.")
                }
            } catch {
                await MainActor.run {
                    self.update(id, status: "Failed: \(error.localizedDescription)")
                    completion(false, "Download could not be started: \(error.localizedDescription)")
                }
            }
        }
    }

    private func startFileDownload(_ url: URL, id: UUID, forcedExtension: String? = nil) {
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        request.setValue("https://flixcloud.cc/", forHTTPHeaderField: "Referer")
        let task = fileSession.downloadTask(with: request)
        task.taskDescription = id.uuidString
        taskIDs[task.taskIdentifier] = id
        if let forcedExtension { forcedExtensions[task.taskIdentifier] = forcedExtension }
        update(id, status: "Downloading")
        task.resume()
    }

    func download(_ url: URL, title: String? = nil, cookies: [HTTPCookie] = [], referer: String? = nil) {
        guard url.scheme?.lowercased() == "https" else { return }
        let sourceTitle = (title ?? url.deletingPathExtension().lastPathComponent).trimmingCharacters(in: .whitespacesAndNewlines)
        let parsed = Self.parseEpisode(sourceTitle.isEmpty ? "Episode" : sourceTitle)
        let id = UUID()
        let hls = url.pathExtension.lowercased() == "m3u8"
        items.insert(DownloadItem(id: id, title: parsed.displayTitle, animeTitle: parsed.anime, episodeLabel: parsed.episode,
            episodeNumber: parsed.number, fileURL: nil, progress: 0, status: "Preparing", isHLS: hls), at: 0)
        if hls {
            guard let task = session.makeAssetDownloadTask(asset: AVURLAsset(url: url), assetTitle: parsed.displayTitle, assetArtworkData: nil, options: nil) else {
                update(id, status: "Could not create HLS task"); return
            }
            task.taskDescription = id.uuidString; taskIDs[task.taskIdentifier] = id
            update(id, status: "Downloading HLS"); task.resume()
        } else {
            var request = URLRequest(url: url)
            request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
            if let referer { request.setValue(referer, forHTTPHeaderField: "Referer") }
            if !cookies.isEmpty { for (key, value) in HTTPCookie.requestHeaderFields(with: cookies) { request.setValue(value, forHTTPHeaderField: key) } }
            let task = fileSession.downloadTask(with: request)
            task.taskDescription = id.uuidString; taskIDs[task.taskIdentifier] = id
            update(id, status: "Downloading"); task.resume()
        }
    }

    func remove(_ item: DownloadItem) {
        if let url = item.fileURL { try? FileManager.default.removeItem(at: url) }
        items.removeAll { $0.id == item.id }
    }
    private func id(for task: URLSessionTask) -> UUID? { task.taskDescription.flatMap(UUID.init(uuidString:)) ?? taskIDs[task.taskIdentifier] }
    private func update(_ id: UUID, progress: Double? = nil, status: String? = nil, fileURL: URL? = nil) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        if let progress { items[index].progress = min(1, max(0, progress)) }
        if let status { items[index].status = status }
        if let fileURL { items[index].fileURL = fileURL }
    }
    private func safeName(_ value: String) -> String {
        let cleaned = value.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "\\", with: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Anime" : String(cleaned.prefix(100))
    }
    private func destination(anime: String, episode: String, ext: String) -> URL {
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = root.appendingPathComponent(safeName(anime), isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(safeName(episode)).appendingPathExtension(ext)
    }
    private static func parseEpisode(_ raw: String) -> (anime: String, episode: String, number: Double, displayTitle: String) {
        let text = raw.replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "-", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        let patterns = ["(?i)\\bS(\\d{1,2})\\s*E(\\d{1,3}(?:\\.\\d+)?)\\b", "(?i)\\b(?:episode|ep|e)\\s*#?\\s*(\\d{1,3}(?:\\.\\d+)?)\\b"]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern), let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let full = Range(match.range, in: text) {
                let token = String(text[full])
                let anime = String(text[..<full.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "·|:[]()")))
                let numberString = (1..<match.numberOfRanges).compactMap { Range(match.range(at: $0), in: text).map { String(text[$0]) } }.last ?? "0"
                let episode = token.uppercased().replacingOccurrences(of: "EPISODE", with: "Episode").replacingOccurrences(of: "EP", with: "Episode")
                let series = anime.isEmpty ? "Anime" : anime
                return (series, episode, Double(numberString) ?? 0, "\(series) — \(episode)")
            }
        }
        return (text.isEmpty ? "Anime" : text, "Episode", 0, text.isEmpty ? "Episode" : text)
    }
    private func restoreFiles() {
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        guard let folders = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return }
        var restored: [DownloadItem] = []
        for folder in folders {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else { continue }
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            for file in files {
                let episode = file.deletingPathExtension().lastPathComponent
                restored.append(DownloadItem(id: UUID(), title: "\(folder.lastPathComponent) — \(episode)", animeTitle: folder.lastPathComponent,
                    episodeLabel: episode, episodeNumber: Self.extractNumber(episode), fileURL: file, progress: 1,
                    status: "Downloaded", isHLS: file.pathExtension == "movpkg"))
            }
        }
        items = restored.sorted { $0.animeTitle.localizedCaseInsensitiveCompare($1.animeTitle) == .orderedAscending }
    }
    private static func extractNumber(_ text: String) -> Double {
        guard let range = text.range(of: "\\d+(?:\\.\\d+)?", options: .regularExpression) else { return .greatestFiniteMagnitude }
        return Double(text[range]) ?? .greatestFiniteMagnitude
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let id = id(for: downloadTask), let item = items.first(where: { $0.id == id }) else { return }
        let ext = forcedExtensions[downloadTask.taskIdentifier] ?? downloadTask.originalRequest?.url?.pathExtension.nonEmpty ?? "mp4"
        let target = destination(anime: item.animeTitle, episode: item.episodeLabel, ext: ext)
        do { try FileManager.default.moveItem(at: location, to: target); update(id, progress: 1, status: "Downloaded", fileURL: target) }
        catch { update(id, status: "Save failed: \(error.localizedDescription)") }
        forcedExtensions.removeValue(forKey: downloadTask.taskIdentifier)
    }
    func urlSession(_ session: URLSession, assetDownloadTask: AVAssetDownloadTask, didFinishDownloadingTo location: URL) {
        guard let id = id(for: assetDownloadTask), let item = items.first(where: { $0.id == id }) else { return }
        let target = destination(anime: item.animeTitle, episode: item.episodeLabel, ext: "movpkg")
        do { try FileManager.default.moveItem(at: location, to: target); update(id, progress: 1, status: "Downloaded", fileURL: target) }
        catch { update(id, status: "Save failed: \(error.localizedDescription)") }
    }
    func urlSession(_ session: URLSession, assetDownloadTask: AVAssetDownloadTask, didLoad timeRange: CMTimeRange,
                    totalTimeRangesLoaded loadedTimeRanges: [NSValue], timeRangeExpectedToLoad: CMTimeRange) {
        guard let id = id(for: assetDownloadTask) else { return }
        let loaded = loadedTimeRanges.reduce(0.0) { $0 + CMTimeGetSeconds($1.timeRangeValue.duration) }
        let expected = CMTimeGetSeconds(timeRangeExpectedToLoad.duration)
        if expected > 0 { update(id, progress: loaded / expected, status: "Downloading HLS") }
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let id = id(for: downloadTask), totalBytesExpectedToWrite > 0 else { return }
        update(id, progress: Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), status: "Downloading")
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let id = id(for: task) else { return }
        if let error { update(id, status: "Failed: \(error.localizedDescription)") }
        taskIDs.removeValue(forKey: task.taskIdentifier)
    }
}
private extension String { var nonEmpty: String? { isEmpty ? nil : self } }
