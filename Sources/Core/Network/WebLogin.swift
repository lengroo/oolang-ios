import Foundation
import WebKit

/// The Baidu passport page Oolong opens, exactly as LoginPage.kt spells it.
enum LoginURL {
    static let passport = URL(string: "https://wappass.baidu.com/passport?login&u=https%3A%2F%2Ftieba.baidu.com%2Findex%2Ftbwise%2Fmine")!

    /// Where the login page goes once logged in; the app takes over there.
    static let loggedInPrefixes = [
        "https://tieba.baidu.com/index/tbwise/",
        "https://tiebac.baidu.com/index/tbwise/",
    ]

    static func isLoggedIn(_ url: String) -> Bool {
        loggedInPrefixes.contains { url.hasPrefix($0) }
    }
}

/// The cookies the passport page left: what LoginWebViewClient reads out of the session.
struct LoginCookies {
    let bduss: String
    let stoken: String
    let baiduId: String?
    let cookie: String

    /// Reads the login out of a cookie header, or nil while it is not complete.
    init?(cookieHeader: String) {
        var map: [String: String] = [:]
        for pair in cookieHeader.split(separator: ";") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { continue }
            let name = parts[0].trimmingCharacters(in: .whitespaces).uppercased()
            let value = parts[1].trimmingCharacters(in: .whitespaces)
            map[name] = value
        }
        guard let bduss = map["BDUSS"], !bduss.isEmpty,
              let stoken = map["STOKEN"], !stoken.isEmpty else { return nil }
        self.bduss = bduss
        self.stoken = stoken
        self.baiduId = map["BAIDUID"]
        self.cookie = cookieHeader
    }
}

/// Reads the cookies a WKWebView holds for a URL, as WebSessions.cookies does on Android.
enum WebCookieReader {
    static func cookieHeader(for url: URL, in store: WKWebsiteDataStore, completion: @escaping (String?) -> Void) {
        store.httpCookieStore.getAllCookies { cookies in
            let host = url.host ?? "baidu.com"
            let matching = cookies.filter { cookie in
                let domain = cookie.domain.hasPrefix(".") ? String(cookie.domain.dropFirst()) : cookie.domain
                return host == domain || host.hasSuffix("." + domain)
            }
            guard !matching.isEmpty else { completion(nil); return }
            completion(matching.map { "\($0.name)=\($0.value)" }.joined(separator: "; "))
        }
    }
}
