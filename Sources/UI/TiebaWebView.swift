import SwiftUI
import WebKit

/// The in-app web pages Oolong opens, with the session cookie attached so the page is signed in.
struct TiebaWebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        attachSession(to: webView)
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    private func attachSession(to webView: WKWebView) {
        guard let session = SessionStore.shared.session else { return }
        let store = webView.configuration.websiteDataStore.httpCookieStore
        let pairs: [(String, String)] = [
            ("BDUSS", session.bduss),
            ("STOKEN", session.stoken ?? ""),
            ("BAIDUID", session.baiduId ?? ""),
            ("CUID", ""),
        ]
        for (name, value) in pairs where !value.isEmpty {
            let cookie = HTTPCookie(properties: [
                .domain: ".baidu.com",
                .path: "/",
                .name: name,
                .value: value,
                .secure: "TRUE",
                .expires: Date().addingTimeInterval(60 * 60 * 24 * 365),
            ])
            if let cookie { store.setCookie(cookie) }
        }
    }
}
