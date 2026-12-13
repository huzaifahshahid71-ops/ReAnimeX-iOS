import SwiftUI
import WebKit

struct AnimeWebView: UIViewRepresentable {
    let address: String
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "reAnimeNative")
        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.load(URLRequest(url: safeURL(address)))
        return web
    }
    func updateUIView(_ web: WKWebView, context: Context) {
        let target = safeURL(address)
        if web.url?.host != target.host { web.load(URLRequest(url: target)) }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    private func safeURL(_ value: String) -> URL {
        if let url = URL(string: value), url.scheme == "https", url.host != nil { return url }
        return URL(string: "https://reanime.to")!
    }
    final class Coordinator: NSObject, WKScriptMessageHandler {
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "reAnimeNative" else { return }
            // Native bridge intentionally inert until a validated message contract is implemented.
        }
    }
}
