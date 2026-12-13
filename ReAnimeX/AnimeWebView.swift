import SwiftUI
import WebKit

struct AnimeWebView: UIViewRepresentable {
    let address: String
    let adBlockEnabled: Bool
    var onDownload: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onDownload: onDownload) }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "reAnimeNative")
        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        context.coordinator.applyBlocker(to: web, enabled: adBlockEnabled)
        web.load(URLRequest(url: safeURL(address)))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.onDownload = onDownload
        context.coordinator.applyBlocker(to: web, enabled: adBlockEnabled)
        let target = safeURL(address)
        if web.url?.host != target.host { web.load(URLRequest(url: target)) }
    }

    private func safeURL(_ value: String) -> URL {
        guard let url = URL(string: value), url.scheme == "https", url.host != nil else {
            return URL(string: "https://reanime.to")!
        }
        return url
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        var onDownload: (URL) -> Void
        private var lastBlockerState: Bool?
        init(onDownload: @escaping (URL) -> Void) { self.onDownload = onDownload }

        func applyBlocker(to web: WKWebView, enabled: Bool) {
            guard lastBlockerState != enabled else { return }
            lastBlockerState = enabled
            let controller = web.configuration.userContentController
            controller.removeAllContentRuleLists()
            guard enabled else { return }
            let patterns = ["doubleclick\\\\.net", "googlesyndication\\\\.com", "googleadservices\\\\.com",
                            "adservice\\\\.google\\\\.com", "popads\\\\.net", "popcash\\\\.net", "exoclick\\\\.com"]
            let rules = patterns.map { #"{"trigger":{"url-filter":"https?://([^/]+\\\\.)?\#($0)/.*"},"action":{"type":"block"}}"# }
            let json = "[\(rules.joined(separator: ","))]"
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: "ReAnimeXAdBlock", encodedContentRuleList: json
            ) { [weak web] list, _ in
                guard let list, let web else { return }
                DispatchQueue.main.async { web.configuration.userContentController.add(list) }
            }
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "reAnimeNative",
                  let body = message.body as? [String: Any],
                  body["type"] as? String == "download",
                  let value = body["url"] as? String,
                  let url = URL(string: value), url.scheme == "https" else { return }
            onDownload(url)
        }
    }
}
