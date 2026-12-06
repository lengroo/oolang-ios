import SwiftUI
import WebKit

/// The login page, as LoginPage.kt shows it: the Baidu passport page in a web view, watched for
/// the moment it is logged in. When the page goes on to Tieba, the cookies are read out of the
/// same session and the app takes over without the page first showing Tieba.
struct WebLoginView: View {
    @ObservedObject private var settings = SettingsStore.shared
    @EnvironmentObject private var account: AccountModel
    @Environment(\.dismiss) private var dismiss

    /// A reason shown above the page, such as the stored login having expired.
    let notice: String?

    @State private var phase: Phase = .web
    @State private var handed = false
    /// Whether the passport page is still loading: the sheet opens on a blank
    /// web view otherwise, with nothing to show until the page arrives.
    @State private var pageLoading = true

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
                PassportWebView(
                    onLoggedIn: { cookies in
                        guard !handed else { return }
                        handed = true
                        logIn(cookies)
                    },
                    onLoading: { loading in withAnimation(OolongMotion.fadeIn) { pageLoading = loading } }
                )
                .ignoresSafeArea(edges: .bottom)

                if pageLoading && phase == .web {
                    ProgressView()
                        .controlSize(.large)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(OolongTheme.background)
                        .transition(.opacity)
                }

                if phase != .web {
                    Color.black.opacity(0.35).ignoresSafeArea()
                        .transition(.opacity)
                    card
                        .transition(OolongMotion.swap)
                }
            }
            .overlay(alignment: .top) {
                if let notice, phase == .web {
                    // Dark burnt-orange text on a pale orange tint: white text on
                    // the orange fill was 2.2:1, and system orange text on white
                    // is 2.2:1 too, so neither the fill nor the plain orange works.
                    Text(notice)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(OolongTheme.warningText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.orange.opacity(0.12), in: Capsule())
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
                    withAnimation(OolongMotion.dismiss) {
                        handed = false
                        phase = .web
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(OolongTheme.accentDeep)
            case .succeeded(let name, let avatar):
                AvatarView(url: avatar, name: name, size: 64)
                Text(name).font(.headline)
                Text("登录成功").font(.caption).foregroundStyle(OolongTheme.secondaryText)
                Button("完成") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(OolongTheme.accentDeep)
            }
        }
        .padding(24)
        .frame(maxWidth: 280)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .animation(OolongMotion.settle, value: phase)
    }

    private func logIn(_ cookies: LoginCookies) {
        withAnimation(OolongMotion.present) { phase = .loggingIn }
        Task {
            do {
                let session = try await account.completeLogin(cookies: cookies)
                withAnimation(OolongMotion.present) { phase = .succeeded(name: session.displayName, avatar: session.portraitURL) }
                // Four seconds to read the success card, and no auto-dismiss at
                // all while VoiceOver is running: the card's 完成 button is the
                // way out then, so the note can always be re-read.
                if !UIAccessibility.isVoiceOverRunning {
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                    dismiss()
                }
            } catch {
                withAnimation(OolongMotion.present) { phase = .failed(error.localizedDescription) }
            }
        }
    }
}

/// A WKWebView on the passport page that reports the login cookies the moment the page moves on
/// to Tieba, and stops it there — LoginWebViewClient's job on Android.
struct PassportWebView: UIViewRepresentable {
    let onLoggedIn: (LoginCookies) -> Void
    /// Whether the page is still loading, so the caller can show a spinner
    /// instead of a blank web view.
    var onLoading: (Bool) -> Void = { _ in }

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

    func makeCoordinator() -> Coordinator { Coordinator(onLoggedIn: onLoggedIn, onLoading: onLoading) }

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let onLoggedIn: (LoginCookies) -> Void
        private let onLoading: (Bool) -> Void
        private var reported = false

        init(onLoggedIn: @escaping (LoginCookies) -> Void, onLoading: @escaping (Bool) -> Void) {
            self.onLoggedIn = onLoggedIn
            self.onLoading = onLoading
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onLoading(true)
            check(webView, webView.url)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onLoading(false)
            check(webView, webView.url)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            onLoading(false)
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
