import SwiftUI
import WebKit

struct AnimeWebView: UIViewRepresentable {
    let address: String
    let adBlockEnabled: Bool
    let profileID: String
    var onWebViewReady: (WKWebView) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = dataStore(for: profileID)
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        context.coordinator.applyBlocker(to: web, enabled: adBlockEnabled)
        web.load(URLRequest(url: safeURL(address)))
        onWebViewReady(web)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        if context.coordinator.profileID != profileID {
            context.coordinator.profileID = profileID
            let replacement = makeConfiguredWebView()
            web.removeFromSuperview()
            onWebViewReady(replacement)
            return
        }
        context.coordinator.applyBlocker(to: web, enabled: adBlockEnabled)
        let target = safeURL(address)
        if web.url?.host != target.host { web.load(URLRequest(url: target)) }
    }

    private func makeConfiguredWebView() -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = dataStore(for: profileID)
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        web.load(URLRequest(url: safeURL(address)))
        return web
    }

    private func dataStore(for id: String) -> WKWebsiteDataStore {
        if #available(iOS 17.0, *) {
            let uuid = UUID(uuidString: id) ?? UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
            return WKWebsiteDataStore(forIdentifier: uuid)
        }
        return .nonPersistent()
    }

    private func safeURL(_ value: String) -> URL {
        guard let url = URL(string: value), url.scheme == "https", url.host != nil else {
            return URL(string: "https://reanime.to")!
        }
        return url
    }

    final class Coordinator: NSObject {
        var profileID = "default"
        private var lastBlockerState: Bool?
        func applyBlocker(to web: WKWebView, enabled: Bool) {
            guard lastBlockerState != enabled else { return }
            lastBlockerState = enabled
            let controller = web.configuration.userContentController
            controller.removeAllContentRuleLists()
            guard enabled else { return }
            let custom = (try? JSONDecoder().decode([String].self,
                from: Data((UserDefaults.standard.string(forKey: "customBlockedHosts") ?? "[]").utf8))) ?? []
            let hosts = ["doubleclick.net", "googlesyndication.com", "googleadservices.com",
                         "adservice.google.com", "popads.net", "popcash.net", "exoclick.com"] + custom
            let rules = hosts.map { host in
                let escaped = NSRegularExpression.escapedPattern(for: host)
                return #"{"trigger":{"url-filter":"^https?://([^/]+\\.)?#(escaped)(/|$)"},"action":{"type":"block"}}"#
            }
            let json = "[\(rules.joined(separator: ","))]"
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: "ReAnimeXAdBlock-\(hosts.count)", encodedContentRuleList: json
            ) { [weak web] list, _ in
                guard let list, let web else { return }
                DispatchQueue.main.async { web.configuration.userContentController.add(list) }
            }
        }
    }
}
