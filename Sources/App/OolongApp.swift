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
/// page. There is no TabView underneath either (see the body comment): the four
/// tab pages live in a plain ZStack and only the selected one shows.
struct RootView: View {
    @EnvironmentObject private var account: AccountModel
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var router = Router.shared
    @State private var tab = 0
    @State private var mountedTabs: Set<Int> = [0]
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
            // The four tabs, kept alive once visited. A TabView is deliberately
            // not used here: it brings the system tab bar with it, and the bar's
            // glass background keeps rendering as a blurred band under the
            // floating pill even when the bar itself is hidden
            // (.toolbar(.hidden, for: .tabBar) does not remove it on this iOS).
            // A plain switch would destroy a tab's state on every leave, so the
            // tabs stay mounted once visited and only the selected one is
            // visible and hit-testable.
            ZStack {
                if mountedTabs.contains(0) {
                    ForumHomeView()
                        .opacity(tab == 0 ? 1 : 0)
                        .allowsHitTesting(tab == 0)
                }
                if !settings.hideExplore, mountedTabs.contains(1) {
                    ExploreView()
                        .opacity(tab == 1 ? 1 : 0)
                        .allowsHitTesting(tab == 1)
                }
                if mountedTabs.contains(2) {
                    MessageView()
                        .opacity(tab == 2 ? 1 : 0)
                        .allowsHitTesting(tab == 2)
                }
                if mountedTabs.contains(3) {
                    MeView()
                        .opacity(tab == 3 ? 1 : 0)
                        .allowsHitTesting(tab == 3)
                }
            }
            // The pill floats over the content, so the lists need room at the
            // bottom or their last row would slide underneath it.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: 84)
            }

            // Nagram-iOS style (NextAlone/Nagram-iOS, from its look — its UIKit
            // code cannot be dropped into this SwiftUI app): a glass pill with a
            // thin border, the selected tab in accent blue with no bubble behind
            // it, and a matching glass search circle.
            HStack(spacing: 12) {
                HStack(spacing: 2) {
                    ForEach(tabs, id: \.index) { item in
                        tabButton(item)
                    }
                }
                .padding(6)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 100, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 100, style: .continuous).stroke(Color.primary.opacity(0.15), lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
                // The active-state change must not animate the bar's layout:
                // an animated font-weight change squeezes the buttons and the
                // labels wrap to two lines mid-switch.
                .animation(nil, value: tab)

                Button {
                    showSearch = true
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 60, height: 60)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 1))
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
        .onChange(of: tab) { value in
            mountedTabs.insert(value)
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
                        AvatarView(url: url, name: account.user?.displayName ?? "我", size: 24, ring: true)
                    } else {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 24, weight: active ? .semibold : .regular))
                    }
                    if item.index == 2, unreadCount > 0 {
                        CountPill(count: unreadCount)
                            .offset(x: 10, y: -6)
                    }
                }
                Text(item.label)
                    .font(.system(size: 11, weight: active ? .semibold : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(active ? OolongTheme.accent : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        // Equal-width buttons that fill the pill: the labels sit at the exact
        // width boundary at 11 pt, so a content-sized button lets a semibold
        // label wrap to two lines and the whole pill grows taller.
        .frame(maxWidth: .infinity)
        .buttonStyle(.plain)
        .accessibilityLabel(item.label)
    }

    private var unreadCount: Int {
        guard let reminder = account.reminder else { return 0 }
        return reminder.replyMe + reminder.atMe + reminder.agreeMe
    }
}
