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

/// Two tabs, as the port's scope allows: browsing the forums, and the account.
struct RootView: View {
    var body: some View {
        TabView {
            ForumHomeView()
                .tabItem { Label("逛吧", systemImage: "bubble.left.and.bubble.right") }
            MeView()
                .tabItem { Label("我的", systemImage: "person.crop.circle") }
        }
    }
}
