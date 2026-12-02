import SwiftUI
import WebKit

/// The login page, as LoginPage.kt shows it: the Baidu passport page in a web view, watched for
/// the moment it is logged in. When the page goes on to Tieba, the cookies are read out of the
/// same session and the app takes over without the page first showing Tieba.
struct WebLoginView: View {
    @EnvironmentObject private var account: AccountModel
    @Environment(\.dismiss) private var dismiss

    /// A reason shown above the page, such as the stored login having expired.
    let notice: String?

    @State private var phase: Phase = .web
    @State private var handed = false

    init(notice: String? = nil) {
        self.notice = notice
    }

    enum Phase: Equatable {
        case web
        case loggingIn
        case failed(String)
        case succeeded(name: String, avatar: URL?)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PassportWebView { cookies in
                    guard !handed else { return }
                    handed = true
                    logIn(cookies)
                }
                .ignoresSafeArea(edges: .bottom)

                if phase != .web {
                    Color.black.opacity(0.35).ignoresSafeArea()
                    card
                }
            }
            .overlay(alignment: .top) {
                if let notice, phase == .web {
                    Text(notice)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.orange, in: Capsule())
                        .padding(.top, 8)
                }
            }
            .navigationTitle("登录贴吧")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }

    private var card: some View {
        VStack(spacing: 14) {
            switch phase {
            case .web:
                EmptyView()
            case .loggingIn:
                ProgressView().controlSize(.large)
                Text("正在登录…").font(.footnote)
            case .failed(let message):
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                Button("返回登录页") {
                    handed = false
                    phase = .web
                }
                .buttonStyle(.borderedProminent)
            case .succeeded(let name, let avatar):
                AvatarView(url: avatar, name: name, size: 64)
                Text(name).font(.headline)
                Text("登录成功").font(.caption).foregroundStyle(OolongTheme.secondaryText)
            }
        }
        .padding(24)
        .frame(maxWidth: 280)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func logIn(_ cookies: LoginCookies) {
        phase = .loggingIn
        Task {
            do {
                let session = try await account.completeLogin(cookies: cookies)
                phase = .succeeded(name: session.displayName, avatar: session.portraitURL)
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                dismiss()
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }
}

/// A WKWebView on the passport page that reports the login cookies the moment the page moves on
/// to Tieba, and stops it there — LoginWebViewClient's job on Android.
struct PassportWebView: UIViewRepresentable {
    let onLoggedIn: (LoginCookies) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // A session of its own, so the account already signed in isn't found logged in again.
        configuration.websiteDataStore = .nonPersistent()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.load(URLRequest(url: LoginURL.passport))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onLoggedIn: onLoggedIn) }

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let onLoggedIn: (LoginCookies) -> Void
        private var reported = false

        init(onLoggedIn: @escaping (LoginCookies) -> Void) {
            self.onLoggedIn = onLoggedIn
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            check(webView, webView.url)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            check(webView, webView.url)
        }

        private func check(_ webView: WKWebView, _ url: URL?) {
            guard !reported, let url, LoginURL.isLoggedIn(url.absoluteString) else { return }
            WebCookieReader.cookieHeader(for: url, in: webView.configuration.websiteDataStore) { [weak self] header in
                guard let self, !self.reported, let header, let cookies = LoginCookies(cookieHeader: header) else { return }
                self.reported = true
                DispatchQueue.main.async {
                    webView.stopLoading()
                    self.onLoggedIn(cookies)
                }
            }
        }
    }
}
