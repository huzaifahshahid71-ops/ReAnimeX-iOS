import SwiftUI
import WebKit

struct AnimeWebView: UIViewRepresentable {
    let address: String
    let adBlockEnabled: Bool
    var onWebViewReady: (WKWebView) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.contentInsetAdjustmentBehavior = .automatic
        web.scrollView.contentInset = .zero
        web.scrollView.scrollIndicatorInsets = .zero
        context.coordinator.applyBlocker(to: web, enabled: adBlockEnabled)
        web.load(URLRequest(url: safeURL(address)))
        onWebViewReady(web)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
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

    final class Coordinator: NSObject {
        private var lastBlockerFingerprint: String?
        func applyBlocker(to web: WKWebView, enabled: Bool) {
            let fingerprint = "\(enabled)"
            guard lastBlockerFingerprint != fingerprint else { return }
            lastBlockerFingerprint = fingerprint
            let controller = web.configuration.userContentController
            controller.removeAllContentRuleLists()
            guard enabled else { return }
            let hosts = ["doubleclick\\.net", "googlesyndication\\.com", "googleadservices\\.com",
                         "adservice\\.google\\.com", "popads\\.net", "popcash\\.net", "exoclick\\.com"]
            let rules = hosts.map { host in
                #"{"trigger":{"url-filter":"https?://([^/]+\\.)?\#(host)/.*"},"action":{"type":"block"}}"#
            }
            let json = "[\(rules.joined(separator: ","))]"
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: "ReAnimeXAdBlock", encodedContentRuleList: json
            ) { [weak web] list, _ in
                guard let list, let web else { return }
                DispatchQueue.main.async { web.configuration.userContentController.add(list) }
            }
        }
    }
}
