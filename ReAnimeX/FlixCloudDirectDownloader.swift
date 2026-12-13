import Foundation

enum FlixCloudDownloadError: LocalizedError {
    case invalidEpisode, metadataUnavailable, invalidMetadata, processingFailed, timedOut
    var errorDescription: String? {
        switch self {
        case .invalidEpisode: return "No valid FlixCloud episode ID was found."
        case .metadataUnavailable: return "FlixCloud did not return download metadata."
        case .invalidMetadata: return "FlixCloud's download response was not recognized."
        case .processingFailed: return "FlixCloud could not prepare this episode for download."
        case .timedOut: return "FlixCloud took too long to prepare the download. Try again."
        }
    }
}

struct FlixCloudDirectDownloader {
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 180
        return URLSession(configuration: config)
    }()

    func resolveDownloadURL(episodeID: String) async throws -> URL {
        guard episodeID.range(of: "^[a-zA-Z0-9]+$", options: .regularExpression) != nil,
              let metadataURL = URL(string: "https://flixcloud.cc/d/\(episodeID)/__data.json") else {
            throw FlixCloudDownloadError.invalidEpisode
        }
        var request = URLRequest(url: metadataURL)
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("https://flixcloud.cc/", forHTTPHeaderField: "Referer")
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let body = String(data: data, encoding: .utf8) else {
            throw FlixCloudDownloadError.metadataUnavailable
        }
        let fileID = try capture("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}", in: body)
        let token = try capture("eyJ[\\w-]+\\.[\\w-]+\\.[\\w-]+", in: body)
        let base = (try? capture("https://fetch[0-9]*\\.flixcloud\\.cc", in: body)) ?? "https://flixcloud.cc"
        guard let progressURL = URL(string: "\(base)/download/\(fileID)/progress?token=\(token)"),
              let finalURL = URL(string: "\(base)/download/\(fileID)?token=\(token)") else {
            throw FlixCloudDownloadError.invalidMetadata
        }
        try await waitUntilReady(progressURL)
        return finalURL
    }

    private func capture(_ pattern: String, in text: String) throws -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range, in: text) else { throw FlixCloudDownloadError.invalidMetadata }
        return String(text[range])
    }

    private func waitUntilReady(_ url: URL) async throws {
        var request = URLRequest(url: url)
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("https://flixcloud.cc/", forHTTPHeaderField: "Referer")
        request.timeoutInterval = 90
        let (bytes, response) = try await session.bytes(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw FlixCloudDownloadError.processingFailed }
        let deadline = Date().addingTimeInterval(90)
        for try await line in bytes.lines {
            if Date() > deadline { throw FlixCloudDownloadError.timedOut }
            if line.contains("\"status\":\"ready\"") || line.contains("\"status\": \"ready\"") { return }
            if line.contains("\"status\":\"failed\"") || line.contains("\"status\": \"failed\"") { throw FlixCloudDownloadError.processingFailed }
        }
        throw FlixCloudDownloadError.timedOut
    }
}
