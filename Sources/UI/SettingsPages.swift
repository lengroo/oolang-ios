import SwiftUI
import UniformTypeIdentifiers

/// Applies the chosen text size, or nothing when the system size is followed.
/// The four tab roots call this so the size reaches every page pushed from them.
extension View {
    @ViewBuilder
    func appFontSize() -> some View {
        if let category = SettingsStore.shared.effectiveSizeCategory {
            self.environment(\.sizeCategory, category)
        } else {
            self
        }
    }
}

// MARK: - 外观

/// 外观：主题、搜索栏位置、楼中楼样式、字体大小、深浅色、减弱动效。
/// 上游还有语言、应用图标、动态取色、界面风格、材质、通透度、预测性返回：语言由 iOS 系统
/// 按应用管理，图标没有可换的备选包，动态取色是 Android Monet，界面风格与材质是悬浮条本身
/// （在 OolongApp.swift 里），预测性返回是 Android 系统手势——这些都没有对应的开关。
struct AppearanceSettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared

    /// The font-size picker value: "system", or one of upstream's TextScale steps.
    private var fontSizeSelection: Binding<String> {
        Binding(
            get: { settings.fontScaleFollowSystem ? "system" : String(settings.fontScale) },
            set: { value in
                if value == "system" {
                    settings.fontScaleFollowSystem = true
                } else {
                    settings.fontScaleFollowSystem = false
                    settings.fontScale = Double(value) ?? 1.0
                }
            }
        )
    }

    var body: some View {
        Form {
            Section {
                Picker("主题选择", selection: $settings.accentName) {
                    ForEach(AccentChoice.allCases) { choice in
                        HStack {
                            Circle().fill(choice.color).frame(width: 14, height: 14)
                            Text(choice.rawValue)
                        }
                        .tag(choice.rawValue)
                    }
                }
                Picker("搜索栏", selection: $settings.searchAtTop) {
                    Text("底栏旁").tag(false)
                    Text("顶部").tag(true)
                }
            }

            Section {
                Picker("楼中楼样式", selection: $settings.subPostStyle) {
                    Text("时间线").tag("timeline")
                    Text("经典").tag("classic")
                }
                Toggle("默认收起楼中楼", isOn: $settings.subPostsCollapsed)
            } footer: {
                Text("时间线把回复直接展开在楼层下；经典把回复收到一个单独的页面里。")
            }

            Section {
                Picker("字体大小", selection: fontSizeSelection) {
                    Text("跟随系统").tag("system")
                    Text("特小").tag("0.8")
                    Text("较小").tag("0.9")
                    Text("默认").tag("1.0")
                    Text("稍大").tag("1.1")
                    Text("大").tag("1.2")
                    Text("更大").tag("1.35")
                    Text("很大").tag("1.5")
                    Text("超大").tag("1.75")
                    Text("最大").tag("2.0")
                }
            }

            Section {
                Picker("外观", selection: $settings.appearance) {
                    Text("跟随系统").tag(0)
                    Text("浅色").tag(1)
                    Text("深色").tag(2)
                }
                Toggle("减弱动态效果", isOn: $settings.reduceMotion)
            }
        }
        .navigationTitle("外观")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 浏览

/// 浏览：首页列表、动态、排序、悬浮按钮、显示、图片与视频。
struct BrowseSettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared

    /// The single-column switch writes the home grid's column count: 1 or 2.
    private var listSingle: Binding<Bool> {
        Binding(
            get: { settings.followedGridColumns == 1 },
            set: { settings.followedGridColumns = $0 ? 1 : 2 }
        )
    }

    var body: some View {
        Form {
            Section {
                Toggle("吧列表单列显示", isOn: listSingle)
                Toggle("显示最近浏览的吧", isOn: $settings.homePageShowHistoryForum)
                Toggle("隐藏「动态」入口", isOn: $settings.hideExplore)
                Toggle("自动刷新「动态」", isOn: $settings.feedAutoRefresh)
            } header: {
                Text("首页")
            }

            Section {
                Picker("默认排序", selection: $settings.defaultSortType) {
                    Text("按回复时间").tag(0)
                    Text("按发帖时间").tag(1)
                    Text("按热度").tag(2)
                }
                Picker("悬浮按钮", selection: $settings.forumFabFunction) {
                    Text("隐藏").tag("hide")
                    Text("回到顶部").tag("back_to_top")
                    Text("刷新").tag("refresh")
                }
                Picker("楼中楼排序", selection: $settings.subPostSort) {
                    Text("热门").tag("hot")
                    Text("最早").tag("earliest")
                }
                Toggle("打开时只看楼主", isOn: $settings.collectThreadSeeLz)
                Toggle("打开时倒序浏览", isOn: $settings.collectThreadDescSort)
            } header: {
                Text("帖子")
            } footer: {
                Text("打开时只看楼主、倒序浏览只对「我的收藏」里打开的帖子生效。")
            }

            Section {
                Toggle("同时显示用户名和昵称", isOn: $settings.showBothUsernameAndNickname)
                Toggle("隐藏 IP 属地", isOn: $settings.hideIpLocation)
            } header: {
                Text("显示")
            }

            Section {
                Picker("加载方式", selection: $settings.imageLoadType) {
                    Text("智能省流量").tag(0)
                    Text("智能无图").tag(1)
                    Text("始终高质量").tag(2)
                    Text("始终无图").tag(3)
                }
                Toggle("夜间模式下压暗图片", isOn: $settings.imageDarkenWhenNightMode)
                Toggle("离开应用时转为小窗播放", isOn: $settings.videoAutoPip)
                Toggle("在列表中收起图片和视频", isOn: $settings.hideMedia)
                Toggle("大图继续滑到评论区的图", isOn: $settings.viewerLoadsReplyImages)
                Toggle("大图也加载楼中楼的图片", isOn: $settings.viewerLoadsSubReplyImages)
            } header: {
                Text("图片和视频")
            } footer: {
                Text("智能省流量：自动加载；智能无图：只在 Wi-Fi 下自动加载；始终高质量：自动加载；始终无图：点一下才加载。收起图片和视频目前只对帖子详情页生效。")
            }
        }
        .navigationTitle("浏览")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 发帖与回帖

/// 发帖与回帖：风险提示、隐藏回帖入口、图片水印。
/// 上游的「使用应用内选图」没有对应的 iOS 实现：iOS 直接用系统照片选择器。
struct PostSettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared

    var body: some View {
        Form {
            Section {
                Toggle("发帖与回帖风险提示", isOn: $settings.postOrReplyWarning)
            } footer: {
                Text("打开时，发帖和回帖的编辑框上方会出现提示：「在本应用回帖，账号可能受到限制」，点「不再提示」后不再出现。")
            }

            Section {
                Toggle("隐藏回帖入口", isOn: $settings.hideReply)
            }

            Section {
                Picker("图片水印", selection: $settings.picWatermarkType) {
                    Text("无水印").tag(0)
                    Text("显示用户名").tag(1)
                    Text("显示吧名").tag(2)
                }
            } footer: {
                Text("发帖和回帖时上传的图片按这里打水印。")
            }
        }
        .navigationTitle("发帖与回帖")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 屏蔽

/// 屏蔽：视频帖、官方活动帖、低等级用户、防剧透、被屏蔽内容、屏蔽规则。
struct BlockSettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var blockRules = BlockRuleStore.shared

    @State private var spoilerText = ""

    /// The level below which a user is filtered, 2...18 like upstream's stepper.
    private var lowLevelBelow: Binding<Int> {
        Binding(
            get: { Int(settings.blockLowLevelBelow) ?? 3 },
            set: { settings.blockLowLevelBelow = String($0) }
        )
    }

    var body: some View {
        Form {
            Section {
                Toggle("不看视频帖", isOn: $settings.blockVideo)
                Toggle("不看官方活动帖", isOn: $settings.blockActivity)
                Toggle("过滤低等级用户", isOn: $settings.blockLowLevel)
                if settings.blockLowLevel {
                    Stepper("低于 Lv.\(lowLevelBelow.wrappedValue) 的用户", value: lowLevelBelow, in: 2...18)
                }
            }

            Section {
                HStack(spacing: 8) {
                    TextField("输入要防剧透的词", text: $spoilerText)
                    Button("屏蔽 7 天") {
                        blockRules.addSpoiler(keyword: spoilerText)
                        spoilerText = ""
                    }
                    .disabled(spoilerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            } header: {
                Text("防剧透")
            } footer: {
                Text("屏蔽一个词 7 天，到期自动解除。规则可以在下面的屏蔽规则里看到。")
            }

            Section {
                Picker("被屏蔽的内容", selection: $settings.hideBlockedContent) {
                    Text("折叠为一行").tag(false)
                    Text("完全隐藏").tag(true)
                }
                .pickerStyle(.segmented)
                NavigationLink {
                    BlockRuleListView()
                } label: {
                    HStack {
                        Text("屏蔽规则")
                        Spacer()
                        Text("\(blockRules.rules.count) 条").foregroundStyle(OolongTheme.secondaryText)
                    }
                }
            } footer: {
                Text("视频帖和官方活动帖直接移除；关键词和低等级用户按这里折叠或隐藏，点折叠行可以照常打开帖子。")
            }
        }
        .navigationTitle("屏蔽")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The keyword rules: add, enable/disable, delete, export, import.
struct BlockRuleListView: View {
    @ObservedObject private var blockRules = BlockRuleStore.shared

    @State private var keywordText = ""
    @State private var exportURL: URL?
    @State private var showImporter = false
    @State private var importError: String?

    var body: some View {
        List {
            Section {
                HStack(spacing: 8) {
                    TextField("输入关键词", text: $keywordText)
                    Button("添加") {
                        blockRules.add(keyword: keywordText)
                        keywordText = ""
                        refreshExportURL()
                    }
                    .disabled(keywordText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            Section {
                if blockRules.rules.isEmpty {
                    Text("还没有规则").foregroundStyle(OolongTheme.secondaryText)
                }
                ForEach(blockRules.rules) { rule in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.keyword)
                            if let expiresAt = rule.expiresAt {
                                Text("防剧透，到 \(expiresAt.formatted(date: .numeric, time: .omitted)) 自动解除")
                                    .font(.caption)
                                    .foregroundStyle(OolongTheme.secondaryText)
                            } else if !rule.isActive {
                                Text("已过期")
                                    .font(.caption)
                                    .foregroundStyle(OolongTheme.secondaryText)
                            }
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { rule.enabled },
                            set: { _ in blockRules.toggle(rule) }
                        ))
                        .labelsHidden()
                    }
                }
                .onDelete { offsets in
                    for index in offsets {
                        blockRules.remove(blockRules.rules[index])
                    }
                    refreshExportURL()
                }
            } header: {
                Text("屏蔽规则")
            } footer: {
                Text("标题或预览里含有关键词的帖子会被屏蔽。左滑可以删除一条规则。")
            }

            Section {
                if let exportURL {
                    ShareLink(item: exportURL) {
                        Label("导出规则", systemImage: "square.and.arrow.up")
                    }
                }
                Button {
                    showImporter = true
                } label: {
                    Label("导入规则", systemImage: "square.and.arrow.down")
                }
            }

            if let importError {
                Section {
                    Text(importError).foregroundStyle(OolongTheme.errorText)
                }
            }
        }
        .navigationTitle("屏蔽规则")
        .navigationBarTitleDisplayMode(.inline)
        .task { refreshExportURL() }
        .onChange(of: blockRules.rules) { _ in refreshExportURL() }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first, url.startAccessingSecurityScopedResource() else {
                    importError = "打不开这个文件"
                    return
                }
                defer { url.stopAccessingSecurityScopedResource() }
                guard let data = try? Data(contentsOf: url) else {
                    importError = "读不到这个文件"
                    return
                }
                blockRules.importData(data)
                importError = nil
                refreshExportURL()
            case .failure:
                importError = "导入失败"
            }
        }
    }

    private func refreshExportURL() {
        guard let data = blockRules.exportData() else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("oolong-block-rules.json")
        try? data.write(to: url)
        exportURL = url
    }
}

// MARK: - 隐私

/// 隐私：黑名单、屏蔽的吧、保存浏览记录、隐身模式。
struct PrivacySettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared

    var body: some View {
        Form {
            Section {
                NavigationLink("黑名单") {
                    BlackListView()
                }
                NavigationLink("屏蔽的吧") {
                    DislikedForumsView()
                }
            }

            Section {
                Toggle("保存浏览记录", isOn: $settings.recordThreadHistory)
                Toggle("隐身模式", isOn: $settings.incognito)
            } footer: {
                Text("隐身模式下，浏览的帖子不写入浏览记录。")
            }
        }
        .navigationTitle("隐私")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 一键签到

/// 一键签到：慢速、官方一键、自动签到、上次签到。
/// 上游的「闹钟和提醒」是 Android 的精确闹钟与电池优化，iOS 没有对应项：自动签到
/// 走系统的后台刷新任务，时间只是给系统的建议，真正跑起来由系统决定。
struct SignSettingsView: View {
    @EnvironmentObject private var account: AccountModel
    @ObservedObject private var settings = SettingsStore.shared

    @State private var signing = false
    @State private var signNotice: String?

    /// The auto-sign time as a Date for the picker, from the stored "HH:mm".
    private var signTime: Binding<Date> {
        Binding(
            get: {
                let parts = settings.autoSignTime.split(separator: ":").compactMap { Int($0) }
                var comps = DateComponents()
                comps.hour = parts.count > 0 ? parts[0] : 9
                comps.minute = parts.count > 1 ? parts[1] : 0
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { date in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                settings.autoSignTime = String(format: "%02d:%02d", comps.hour ?? 9, comps.minute ?? 0)
            }
        )
    }

    private var lastSignText: String? {
        guard settings.lastSignDate > 0, settings.lastSignTotal > 0 else { return nil }
        let date = Date(timeIntervalSince1970: settings.lastSignDate)
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日 HH:mm"
        return "\(formatter.string(from: date)) · \(settings.lastSignSigned)/\(settings.lastSignTotal)"
    }

    var body: some View {
        Form {
            Section {
                Toggle("慢速签到", isOn: $settings.oksignSlowMode)
                Toggle("优先使用官方一键签到", isOn: $settings.oksignUseOfficialOksign)
            } footer: {
                Text("慢速签到把每个吧之间的间隔延长到 3.5–8 秒；关掉是 2 秒。官方一键签到先批量签，能签的都签了，剩下的再一个一个签；关掉就全部一个一个签。")
            }

            Section {
                Toggle("自动签到", isOn: $settings.autoSign)
                if settings.autoSign {
                    DatePicker("自动签到时间", selection: signTime, displayedComponents: .hourAndMinute)
                }
                if let lastSignText {
                    LabeledContent("上次签到", value: lastSignText)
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
            } footer: {
                Text(signNotice ?? "iOS 不允许应用在后台随意定时运行；这里的时间只是给系统的建议，真正跑起来由系统决定。")
            }
        }
        .navigationTitle("一键签到")
        .navigationBarTitleDisplayMode(.inline)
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
}

// MARK: - 通用

/// 通用：剪贴板链接、存储空间、诊断。
/// 上游还有外部链接打开方式、使用 Oolong 打开贴吧链接、桌面小部件、发送使用统计、
/// 发送崩溃日志：帖子正文里的链接目前不可点，所以没有打开方式可设；用 Oolong 打开
/// 贴吧链接要服务端配合（Associated Domains），桌面小部件是单独的扩展目标，使用统计
/// 和崩溃上报在 iOS 端没有上传通道——崩溃会记进诊断日志。
struct GeneralSettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared

    var body: some View {
        Form {
            Section {
                Toggle("识别剪贴板中的链接", isOn: $settings.clipboardLinks)
            } footer: {
                Text("复制了贴吧链接后回到首页，会问要不要打开它。第一次读取剪贴板时，系统会问是否允许粘贴。")
            }

            Section {
                NavigationLink("存储空间") {
                    StorageSettingsView()
                }
            }

            Section {
                NavigationLink("诊断日志") {
                    DiagnosticsView()
                }
            } header: {
                Text("诊断")
            } footer: {
                Text("只记网络失败、登录失效、验证码和签到结果，最近 200 条；崩溃会在下次启动时记进来，出了问题可以从里面导出。")
            }
        }
        .navigationTitle("通用")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The storage page: how much the caches hold, and clearing them.
struct StorageSettingsView: View {
    @State private var cacheSize: String = "计算中…"
    @State private var showClearConfirm = false
    @State private var cleared = false

    var body: some View {
        Form {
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
            } footer: {
                Text("只会清掉下载过的图片，账号和设置不受影响。")
            }
        }
        .navigationTitle("存储空间")
        .navigationBarTitleDisplayMode(.inline)
        .task { await measureCache() }
        .confirmationDialog("清理图片缓存？", isPresented: $showClearConfirm) {
            Button("清理", role: .destructive) {
                Task { await clearCache() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("只会清掉下载过的图片，账号和设置不受影响。")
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

// MARK: - 账号

/// The accounts on this device: switch between them, add one, or sign one out.
struct AccountManageView: View {
    @EnvironmentObject private var account: AccountModel

    @State private var showLogin = false
    @State private var showSignOutConfirm = false
    @State private var signOutTarget: Session?

    var body: some View {
        List {
            if account.accounts.isEmpty {
                Section {
                    Text("还没有登录过账号").foregroundStyle(OolongTheme.secondaryText)
                }
            } else {
                Section {
                    ForEach(account.accounts) { session in
                        Button {
                            if session.id != account.session?.id {
                                account.switchTo(session.id)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(url: session.portraitURL, name: session.displayName, size: 44, ring: false)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(session.displayName).font(.headline)
                                    if session.id == account.session?.id {
                                        Text("当前账号").font(.caption).foregroundStyle(OolongTheme.accentText)
                                    }
                                }
                                Spacer()
                                if session.id == account.session?.id {
                                    Image(systemName: "checkmark").foregroundStyle(OolongTheme.accentText)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                signOutTarget = session
                                showSignOutConfirm = true
                            } label: {
                                Label("退出", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text("已登录账号")
                }
            }
            Section {
                Button("添加账号") {
                    showLogin = true
                }
            }
        }
        .navigationTitle("账号")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showLogin) {
            WebLoginView().environmentObject(account)
        }
        .confirmationDialog("退出这个账号？", isPresented: $showSignOutConfirm) {
            Button("退出登录", role: .destructive) {
                if let target = signOutTarget {
                    account.signOut(target.id)
                }
            }
            Button("取消", role: .cancel) {}
        }
    }
}
