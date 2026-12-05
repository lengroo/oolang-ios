import SwiftUI

/// The settings page: reading, media, theme, cache and about — the settings of SettingsPage.kt
/// that have something to act on in this port.
struct SettingsView: View {
    @EnvironmentObject private var account: AccountModel
    @ObservedObject private var settings = SettingsStore.shared

    @State private var cacheSize: String = "计算中…"
    @State private var showClearConfirm = false
    @State private var showSignOutConfirm = false
    @State private var cleared = false
    @State private var signing = false
    @State private var signNotice: String?

    var body: some View {
        Form {
            Section {
                Toggle("隐藏视频", isOn: $settings.hideMedia)
                Toggle("隐藏回复框", isOn: $settings.hideReply)
                Toggle("隐藏发现页", isOn: $settings.hideExplore)
                Toggle("楼中楼默认折叠", isOn: $settings.subPostsCollapsed)
                Toggle("打开时刷新信息流", isOn: $settings.feedAutoRefresh)
                Toggle("首页显示最近逛过", isOn: $settings.homePageShowHistoryForum)
                Toggle("记录帖子浏览历史", isOn: $settings.recordThreadHistory)
            } header: {
                Text("浏览")
            } footer: {
                Text("这些开关影响列表和帖子页的默认行为，与安卓端同名设置一一对应。")
            }

            Section {
                Picker("默认排序", selection: $settings.defaultSortType) {
                    Text("按回复时间").tag(0)
                    Text("按发帖时间").tag(1)
                    Text("按热度").tag(2)
                }
                Picker("图片加载", selection: $settings.imageLoadType) {
                    Text("自动").tag(0)
                    Text("仅 Wi-Fi 加载大图").tag(1)
                    Text("不自动加载").tag(2)
                }
                Toggle("大图继续滑到评论区的图", isOn: $settings.viewerLoadsReplyImages)
                Toggle("大图也加载楼中楼的图片", isOn: $settings.viewerLoadsSubReplyImages)
                Toggle("夜间压暗图片", isOn: $settings.imageDarkenWhenNightMode)
                Toggle("视频自动画中画", isOn: $settings.videoAutoPip)
            } header: {
                Text("图片与视频")
            }

            Section {
                Picker("强调色", selection: $settings.accentName) {
                    ForEach(AccentChoice.allCases) { choice in
                        HStack {
                            Circle().fill(choice.color).frame(width: 14, height: 14)
                            Text(choice.rawValue)
                        }
                        .tag(choice.rawValue)
                    }
                }
                Picker("外观", selection: $settings.appearance) {
                    Text("跟随系统").tag(0)
                    Text("浅色").tag(1)
                    Text("深色").tag(2)
                }
                Toggle("减少动效", isOn: $settings.reduceMotion)
            } header: {
                Text("外观")
            }

            Section {
                Toggle("自动签到", isOn: $settings.autoSign)
                if settings.autoSign {
                    HStack {
                        Text("签到时间")
                        Spacer()
                        Text(settings.autoSignTime).foregroundStyle(OolongTheme.secondaryText)
                    }
                }
                Button {
                    Task { await signNow() }
                } label: {
                    HStack {
                        Text("立即签到一次")
                        Spacer()
                        if signing { ProgressView() }
                    }
                }
                .disabled(signing || !account.isSignedIn)
            } header: {
                Text("签到")
            } footer: {
                Text(signNotice ?? "iOS 不允许应用在后台随意定时运行；这里的时间只是给系统的建议，真正跑起来由系统决定。")
            }

            Section {
                HStack {
                    Text("图片缓存")
                    Spacer()
                    Text(cacheSize).foregroundStyle(OolongTheme.secondaryText)
                }
                Button("清理缓存", role: .destructive) {
                    showClearConfirm = true
                }
                if cleared {
                    Text("已清理").font(.footnote).foregroundStyle(OolongTheme.accentText)
                }
            } header: {
                Text("存储")
            }

            Section {
                NavigationLink("诊断日志") {
                    DiagnosticsView()
                }
            } header: {
                Text("诊断")
            } footer: {
                Text("只记网络失败、登录失效、验证码和签到结果，最近 200 条，出了问题可以从里面导出。")
            }

            Section {
                LabeledContent("版本", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                LabeledContent("构建", value: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")
                LabeledContent("客户端身份", value: "22.10.1.0")
                LabeledContent("登录账号", value: account.session?.displayName ?? "未登录")
            } header: {
                Text("关于")
            } footer: {
                Text("Oolong 的非官方 iOS 移植，协议层与安卓端一致。")
            }

            // Upstream has no sign-out on the account page; it lives here.
            if account.isSignedIn {
                Section {
                    Button("退出登录", role: .destructive) {
                        showSignOutConfirm = true
                    }
                } header: {
                    Text("账号")
                }
            }
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .tint(OolongTheme.accent)
        .task { await measureCache() }
        .confirmationDialog("退出登录？", isPresented: $showSignOutConfirm) {
            Button("退出登录", role: .destructive) { account.signOut() }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog("清理图片缓存？", isPresented: $showClearConfirm) {
            Button("清理", role: .destructive) {
                Task { await clearCache() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("只会清掉下载过的图片，账号和设置不受影响。")
        }
    }

    private func signNow() async {
        guard account.isSignedIn else {
            signNotice = "先登录再签到"
            return
        }
        signing = true
        signNotice = "正在签到…"
        defer { signing = false }
        do {
            let report = try await SignAll.run { text in
                signNotice = text
            }
            signNotice = report.summary
        } catch {
            signNotice = error.localizedDescription
        }
    }

    private func measureCache() async {
        let size = await CacheCleaner.size() + CacheStore.shared.size()
        cacheSize = ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    private func clearCache() async {
        CacheStore.shared.removeAll()
        await CacheCleaner.clear()
        RemoteImageCache.shared.removeAll()
        cleared = true
        await measureCache()
    }
}

/// The on-disk cache the settings can measure and clear.
enum CacheCleaner {
    static func size() async -> Int64 {
        await Task.detached(priority: .utility) {
            let manager = FileManager.default
            let folders = [
                manager.urls(for: .cachesDirectory, in: .userDomainMask).first,
                manager.temporaryDirectory,
            ].compactMap { $0 }

            var total: Int64 = 0
            for folder in folders {
                guard let enumerator = manager.enumerator(
                    at: folder,
                    includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
                    options: [.skipsHiddenFiles]
                ) else { continue }
                for case let url as URL in enumerator {
                    let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
                    if values?.isRegularFile == true {
                        total += Int64(values?.fileSize ?? 0)
                    }
                }
            }
            return total
        }.value
    }

    static func clear() async {
        await Task.detached(priority: .utility) {
            let manager = FileManager.default
            for folder in [manager.urls(for: .cachesDirectory, in: .userDomainMask).first, manager.temporaryDirectory].compactMap({ $0 }) {
                guard let contents = try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { continue }
                for url in contents {
                    try? manager.removeItem(at: url)
                }
            }
            URLCache.shared.removeAllCachedResponses()
        }.value
    }
}
