import SwiftUI

@main
struct OolongApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var account = AccountModel()
    @ObservedObject private var settings = SettingsStore.shared

    init() {
        DiagnosticsStore.installUncaughtExceptionHandler()
        NetworkStatus.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(account)
                .tint(AccentPalette.current)
                .transaction { transaction in
                    if settings.reduceMotion {
                        transaction.animation = nil
                    }
                }
        }
    }
}

/// The tabs, matching the Android app's main navigation: 逛吧, 发现, 搜索, 消息, 我的.
struct RootView: View {
    @EnvironmentObject private var account: AccountModel
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var router = Router.shared
    @State private var tab = 0

    var body: some View {
        TabView(selection: Binding(get: { tab }, set: { tab = $0; router.selectedTab = $0 })) {
            ForumHomeView()
                .tabItem { Label("逛吧", systemImage: "bubble.left.and.bubble.right") }
                .tag(0)

            if !settings.hideExplore {
                ExploreView()
                    .tabItem { Label("发现", systemImage: "sparkles") }
                    .tag(1)
            }

            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
                .tag(2)

            MessageView()
                .tabItem { Label("消息", systemImage: "bell") }
                .badge(unreadCount)
                .tag(3)

            MeView()
                .tabItem { Label("我的", systemImage: "person.crop.circle") }
                .tag(4)
        }
        .task {
            await account.refreshUser()
        }
        .sheet(isPresented: Binding(get: { account.sessionInvalid }, set: { if !$0 { account.sessionInvalid = false } })) {
            WebLoginView(notice: "登录已失效，请重新登录").environmentObject(account)
        }
        .onOpenURL { url in
            if let link = DeepLink.parse(url) {
                router.open(link)
            }
        }
        .onChange(of: router.selectedTab) { value in
            if tab != value { tab = value }
        }
    }

    private var unreadCount: Int {
        guard let reminder = account.reminder else { return 0 }
        return reminder.replyMe + reminder.atMe + reminder.agreeMe
    }
}
