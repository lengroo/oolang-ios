import SwiftUI

@main
struct OolongApp: App {
    @StateObject private var account = AccountModel()

    init() {
        NetworkStatus.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(account)
                .tint(OolongTheme.accent)
        }
    }
}

/// The tabs, matching the Android app's main navigation: 逛吧, 发现, 搜索, 消息, 我的.
struct RootView: View {
    @EnvironmentObject private var account: AccountModel
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            ForumHomeView()
                .tabItem { Label("逛吧", systemImage: "bubble.left.and.bubble.right") }
                .tag(0)

            ExploreView()
                .tabItem { Label("发现", systemImage: "sparkles") }
                .tag(1)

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
    }

    private var unreadCount: Int {
        guard let reminder = account.reminder else { return 0 }
        return reminder.replyMe + reminder.atMe + reminder.agreeMe
    }
}
