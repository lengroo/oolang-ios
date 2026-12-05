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
                .preferredColorScheme(settings.appearance == 1 ? .light : settings.appearance == 2 ? .dark : nil)
                .transaction { transaction in
                    // The app's own toggle and the system setting both count: a user
                    // who turned on Reduce Motion system-wide gets it here too.
                    if settings.reduceMotion || UIAccessibility.isReduceMotionEnabled {
                        transaction.animation = nil
                    }
                }
        }
    }
}

/// The tabs, matching the Android app's main navigation: 首页, 动态, 消息, 我的.
/// The bar itself is not the system tab bar: upstream floats a glass capsule above
/// the content, with search as a separate floating button that opens the search
/// page. The TabView underneath keeps the navigation, its own bar hidden.
struct RootView: View {
    @EnvironmentObject private var account: AccountModel
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var router = Router.shared
    @State private var tab = 0
    @State private var showSearch = false

    private var tabs: [(index: Int, label: String, systemImage: String)] {
        var list: [(index: Int, label: String, systemImage: String)] = [(0, "首页", "house")]
        if !settings.hideExplore {
            list.append((1, "动态", "sparkles"))
        }
        list.append((2, "消息", "bell"))
        list.append((3, "我", "person.crop.circle"))
        return list
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: Binding(get: { tab }, set: { tab = $0; router.selectedTab = $0 })) {
                ForumHomeView()
                    .tag(0)

                if !settings.hideExplore {
                    ExploreView()
                        .tag(1)
                }

                MessageView()
                    .tag(2)

                MeView()
                    .tag(3)
            }
            .toolbar(.hidden, for: .tabBar)
            // The pill floats over the content, so the lists need room at the
            // bottom or their last row would slide underneath it.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: 84)
            }

            HStack(spacing: 12) {
                HStack(spacing: 2) {
                    ForEach(tabs, id: \.index) { item in
                        tabButton(item)
                    }
                }
                .padding(6)
                .background(.ultraThinMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 12, y: 4)

                Button {
                    showSearch = true
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(OolongTheme.accentDeep, in: Circle())
                        .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                }
                .accessibilityLabel("搜索")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
        .task {
            await account.refreshUser()
        }
        .sheet(isPresented: Binding(get: { account.sessionInvalid }, set: { if !$0 { account.sessionInvalid = false } })) {
            WebLoginView(notice: "登录已失效，请重新登录").environmentObject(account)
        }
        .fullScreenCover(isPresented: $showSearch) {
            SearchView(onClose: { showSearch = false })
        }
        .onOpenURL { url in
            if let link = DeepLink.parse(url) {
                router.open(link)
            }
        }
        .onChange(of: router.selectedTab) { value in
            if tab != value { tab = value }
        }
        // Hiding 动态 while it is selected leaves a blank tab: the selection
        // would point at a tab that no longer exists, so move back to 首页.
        .onChange(of: settings.hideExplore) { value in
            if value && tab == 1 { tab = 0 }
        }
    }

    /// One tab in the floating pill. Tapping the tab that is already selected
    /// reloads its feed, the way upstream's does.
    private func tabButton(_ item: (index: Int, label: String, systemImage: String)) -> some View {
        let active = tab == item.index
        return Button {
            if tab == item.index {
                router.reselectedTab = item.index
                router.reselectCount += 1
            } else {
                tab = item.index
                router.selectedTab = item.index
            }
        } label: {
            VStack(spacing: 2) {
                ZStack(alignment: .topTrailing) {
                    if item.index == 3, account.isSignedIn,
                       let url = account.user?.portraitURL ?? account.session?.portraitURL {
                        AvatarView(url: url, name: account.user?.displayName ?? "我", size: 22, ring: true)
                    } else {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 20, weight: active ? .semibold : .regular))
                    }
                    if item.index == 2, unreadCount > 0 {
                        CountPill(count: unreadCount)
                            .offset(x: 10, y: -6)
                    }
                }
                Text(item.label)
                    .font(.system(size: 11, weight: active ? .semibold : .regular))
            }
            .foregroundStyle(active ? Color.primary : OolongTheme.secondaryText)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(active ? OolongTheme.emphasisSoft : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.label)
    }

    private var unreadCount: Int {
        guard let reminder = account.reminder else { return 0 }
        return reminder.replyMe + reminder.atMe + reminder.agreeMe
    }
}
