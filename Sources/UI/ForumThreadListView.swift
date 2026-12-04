import SwiftUI

/// One forum's threads: c/f/frs/page, paged the way the Android list pages it.
struct ForumThreadListView: View {
    let forumName: String

    @EnvironmentObject private var account: AccountModel
    @State private var forum: ForumDetail?
    @State private var threads: [ThreadSummary] = []
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var sortType = 0
    /// Whether the sort order has been taken from the forum's own pick (or the global
    /// default) yet, so the first page already comes in the picked order.
    @State private var sortApplied = false
    /// Whether the first page has loaded: returning from a thread re-runs .task, and
    /// without this the list would clear and refetch on every return. Pull-to-refresh,
    /// posting and sort changes still call reload() directly.
    @State private var didLoad = false
    @State private var viewerRequest: ViewerRequest?
    @ObservedObject private var settings = SettingsStore.shared
    /// The like and open actions for this list's rows.
    @StateObject private var rowActions = ThreadRowActions()
    @State private var following = false
    @State private var followBusy = false
    @State private var tabs: [ForumTab] = []
    @State private var selectedTab: ForumTab?
    @State private var sheet: Sheet?
    @State private var ruleText: String?
    @State private var ruleError: String?

    /// One sheet at a time for this list's own presentations: the composer and
    /// the forum rules. (The login sheet stays on `rowActions.showLogin`: that
    /// state belongs to the row actions shared with the explore feed, and the
    /// compose button only opens the composer when signed in, so the two can
    /// never be up together.)
    private enum Sheet: Identifiable {
        case composer
        case rule

        var id: String {
            switch self {
            case .composer: return "composer"
            case .rule: return "rule"
            }
        }
    }

    init(forumName: String) {
        self.forumName = forumName
    }

    var body: some View {
        List {
            if let forum {
                Section {
                    ForumHeaderView(
                        forum: forum,
                        isFollowing: following,
                        busy: followBusy,
                        onToggleFollow: { Task { await toggleFollow() } }
                    )
                        .listRowInsets(EdgeInsets(top: 8, leading: OolongTheme.padding, bottom: 8, trailing: OolongTheme.padding))
                }
            }

            if !tabs.isEmpty {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            tabButton(nil, label: "全部")
                            ForEach(tabs) { tab in
                                tabButton(tab, label: tab.tabName)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: OolongTheme.padding, bottom: 4, trailing: OolongTheme.padding))
                }
            }

            if let errorMessage {
                Section {
                    ErrorBanner(message: errorMessage) {
                        Task { await reload() }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }

            Section {
                if threads.isEmpty && isLoading {
                    LoadingRow()
                } else if threads.isEmpty && errorMessage == nil {
                    EmptyHint(
                        title: "这个吧还没有帖子",
                        systemImage: "text.bubble",
                        detail: "下拉可以刷新再看一次"
                    )
                    .listRowSeparator(.hidden)
                }
                ForEach(threads) { thread in
                    threadRow(thread)
                }
                if hasMore && !threads.isEmpty {
                    if isLoading {
                        LoadingRow()
                    } else {
                        LoadMoreButton { Task { await loadMore() } }
                    }
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(forumName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("排序", selection: $sortType) {
                        Text("按回复时间").tag(0)
                        Text("按发帖时间").tag(1)
                        Text("按热度").tag(2)
                    }
                    .disabled(selectedTab != nil)
                    Divider()
                    Button {
                        Task { await loadRule() }
                    } label: {
                        Label("查看吧规", systemImage: "doc.text")
                    }
                    .disabled(forum == nil)
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
                .accessibilityLabel("排序和吧规")
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    ForumSearchView(forumName: forumName, forumId: forum?.id ?? 0)
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("吧内搜索")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if account.isSignedIn {
                        sheet = .composer
                    } else {
                        rowActions.showLogin = true
                    }
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("发帖")
                .disabled(forum == nil)
            }
        }
        .refreshable { await reload() }
        .task {
            if !sortApplied {
                sortType = ForumSortStore.sortType(for: forumName, default: settings.defaultSortType)
                sortApplied = true
            }
            if !didLoad {
                await reload()
                // A failed or empty first load retries on the next appear; a loaded
                // list stays put when coming back from a thread.
                didLoad = !threads.isEmpty
            }
        }
        .navigationDestination(isPresented: rowActions.isThreadPresented) {
            if let thread = rowActions.selectedThread {
                ThreadDetailView(thread: thread, forumName: forumName)
            }
        }
        .sheet(isPresented: $rowActions.showLogin) { WebLoginView().environmentObject(account) }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .composer:
                NewThreadComposer(forumId: forum?.id ?? 0, forumName: forumName) { _ in
                    Task { await reload() }
                }
                .environmentObject(account)
            case .rule:
                NavigationStack {
                    ScrollView {
                        if let ruleText {
                            Text(ruleText)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                        } else if let ruleError {
                            Text(ruleError)
                                .font(.footnote)
                                .foregroundStyle(OolongTheme.secondaryText)
                                .padding()
                        } else {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                    }
                    .navigationTitle("\(forumName)吧规")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { self.sheet = nil }
                        }
                    }
                }
            }
        }
        .fullScreenCover(item: $viewerRequest) { request in
            PhotoViewer(images: request.images, startIndex: request.startIndex, threadId: request.threadId, forumId: request.forumId, loadReplies: request.loadReplies, loadSubReplies: request.loadSubReplies)
        }
        .onChange(of: sortType) { _ in
            ForumSortStore.save(sortType, for: forumName)
            Task { await reload() }
        }
    }

    /// One of the forum's own tabs, or 全部 for the plain list.
    private func tabButton(_ tab: ForumTab?, label: String) -> some View {
        let active = selectedTab?.tabId == tab?.tabId
        return Button {
            selectTab(tab)
        } label: {
            Text(label)
                .font(.footnote.weight(active ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                // The active pill puts white text on the accent: the brand hue is
                // only 3.0–3.8:1, the darker fill is 5.5:1 or better for every accent.
                .background(active ? OolongTheme.accentDeep : OolongTheme.card, in: Capsule())
                .foregroundStyle(active ? .white : OolongTheme.secondaryText)
        }
        .buttonStyle(.plain)
    }

    private func selectTab(_ tab: ForumTab?) {
        guard tab?.tabId != selectedTab?.tabId else { return }
        selectedTab = tab
        Task { await reload() }
    }

    /// Follows or unfollows the forum this list shows, then keeps the header in step.
    private func toggleFollow() async {
        guard let forum, forum.id != 0 else { return }
        guard !followBusy else { return }
        followBusy = true
        defer { followBusy = false }
        do {
            if following {
                try await FormAPI.shared.unlikeForum(forumId: forum.id, forumName: forum.name)
            } else {
                try await FormAPI.shared.likeForum(forumId: forum.id, forumName: forum.name, hasHead: true)
            }
            following.toggle()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// The forum's rules, from c/f/forum/forumRuleDetail.
    private func loadRule() async {
        guard let id = forum?.id, id != 0 else { return }
        sheet = .rule
        ruleText = nil
        ruleError = nil
        do {
            ruleText = try await ProtobufAPI.shared.forumRule(forumId: id)
        } catch {
            ruleError = error.localizedDescription
        }
    }

    /// One thread row, kept out of `body` so the list stays cheap for the compiler to
    /// type-check: the row (link + like/comment actions) is the biggest single
    /// expression in this view, and the compiler gives up on the whole body when it
    /// has to solve it inline with everything else.
    private func threadRow(_ thread: ThreadSummary) -> some View {
        NavigationLink {
            ThreadDetailView(thread: thread, forumName: forumName)
        } label: {
            ThreadRowView(
                thread: thread,
                onOpenImage: { index in
                    viewerRequest = ViewerRequest(
                        images: thread.previewImages,
                        startIndex: index,
                        threadId: thread.id,
                        forumId: thread.forumId,
                        loadReplies: settings.viewerLoadsReplyImages,
                        loadSubReplies: settings.viewerLoadsSubReplyImages
                    )
                },
                isLiked: rowActions.isLiked(thread),
                onAgree: {
                    Task {
                        if let message = await rowActions.agree(thread, account: account) {
                            errorMessage = message
                        }
                    }
                },
                onOpenThread: { rowActions.selectedThread = thread }
            )
        }
        .task {
            if thread.id == threads.last?.id { await loadMore() }
        }
    }

    private func reload() async {
        guard !isLoading else { return }
        page = 0
        threads = []
        hasMore = true
        await loadMore(refresh: true)
    }

    private func loadMore(refresh: Bool = false) async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let next = page + 1
            let result: ForumPage
            if let tab = selectedTab, let forum {
                result = try await ProtobufAPI.shared.generalTabList(
                    forumId: forum.id,
                    forumName: forumName,
                    tabId: tab.tabId,
                    tabName: tab.tabName,
                    tabType: tab.tabType,
                    page: next,
                    shownThreads: threads.count
                )
            } else {
                result = try await OolongAPI.shared.forumPage(
                    forumName: forumName,
                    page: next,
                    sortType: sortType,
                    loadType: next == 1 ? 1 : 3,
                    refresh: refresh && next == 1
                )
            }
            if let detail = result.forum, detail.id != 0 {
                forum = detail
                following = detail.isLike
            }
            if !result.tabs.isEmpty { tabs = result.tabs }
            let fresh = result.threads.filter { thread in
                !threads.contains { $0.id == thread.id }
            }
            threads.append(contentsOf: fresh)
            page = next
            hasMore = result.page.hasMore && !fresh.isEmpty
        } catch {
            errorMessage = error.localizedDescription
            hasMore = false
        }
    }
}

/// The forum's own header: avatar, name, member and thread counts, the level the account is at.
struct ForumHeaderView: View {
    let forum: ForumDetail
    var isFollowing: Bool = false
    var busy: Bool = false
    var onToggleFollow: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                AvatarView(url: forum.avatarURL, name: forum.name, size: 56, ring: true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(forum.name).font(.title3.weight(.semibold))
                    if !forum.slogan.isEmpty {
                        Text(forum.slogan)
                            .font(.caption)
                            .foregroundStyle(OolongTheme.secondaryText)
                            .lineLimit(2)
                    }
                }
                Spacer()
                if let onToggleFollow {
                    Button(action: onToggleFollow) {
                        if busy {
                            ProgressView().controlSize(.small)
                        } else {
                            Text(isFollowing ? "已关注" : "关注")
                                .font(.caption.weight(.semibold))
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(isFollowing ? OolongTheme.secondaryText : OolongTheme.accentText)
                    .disabled(busy)
                }
            }
            // Plain text on its own row, the way the author's version and upstream
            // both show it. The icon labels that sat inside the name column rendered
            // icon-only and scattered down the header on device, and blew the row's
            // height up with them, leaving a big empty gap before the threads.
            // At accessibility text sizes the row stacks vertically instead of
            // truncating or crowding on one line.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { statsTexts }
                    .font(.caption2)
                    .foregroundStyle(OolongTheme.secondaryText)
            } else {
                HStack(spacing: 16) { statsTexts }
                    .font(.caption2)
                    .foregroundStyle(OolongTheme.secondaryText)
            }
        }
    }

    @ViewBuilder
    private var statsTexts: some View {
        Text("关注 \(forum.memberNum.abbreviated)")
        Text("帖子 \(forum.postNum.abbreviated)")
        if forum.userLevel > 0 {
            Text("等级 \(forum.userLevel)")
        }
    }
}

/// One thread in the list: title, preview, author, counts.
struct ThreadRowView: View {
    let thread: ThreadSummary
    var onOpenImage: ((Int) -> Void)?
    /// Whether the thread shows as liked: the server's hasAgree, flipped by a tap
    /// on this row's like button since the list last loaded.
    var isLiked: Bool = false
    var onAgree: (() -> Void)?
    var onOpenThread: (() -> Void)?

    /// The like count as shown: the server's number, moved by one when this row's
    /// like button flipped the state away from what the server said.
    private var shownAgreeNum: Int {
        thread.agreeNum + (isLiked && !thread.hasAgree ? 1 : 0) - (!isLiked && thread.hasAgree ? 1 : 0)
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The row's counts, without the spacer and the views label: at accessibility
    /// text sizes the row stacks them vertically instead of truncating or
    /// crowding them on one line.
    @ViewBuilder
    private var statsContent: some View {
        if thread.video != nil {
            Label(thread.video?.durationText.isEmpty == false ? (thread.video?.durationText ?? "视频") : "视频", systemImage: "play.rectangle")
                .font(.caption2)
                .foregroundStyle(OolongTheme.accentText)
                .padding(.vertical, 6)
        }
        Button(action: { onOpenThread?() }) {
            StatLabel(systemName: "bubble.right", text: thread.replyNum.abbreviated)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        Button(action: { onAgree?() }) {
            Label(shownAgreeNum.abbreviated, systemImage: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                .font(.caption2)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isLiked ? OolongTheme.accentText : OolongTheme.secondaryText)
    }

    private var viewsLabel: some View {
        StatLabel(systemName: "eye", text: thread.viewNum.abbreviated)
            .padding(.vertical, 6)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let author = thread.author {
                    AvatarView(url: author.portraitURL, name: author.displayName, size: 24, ring: true)
                    Text(author.displayName)
                        .font(.caption.weight(.semibold))
                    Text(thread.createdDate.relativeDescription)
                        .font(.caption2)
                        .foregroundStyle(OolongTheme.secondaryText)
                } else {
                    Text(thread.createdDate.relativeDescription)
                        .font(.caption2)
                        .foregroundStyle(OolongTheme.secondaryText)
                }
                Spacer()
                if thread.isTop { TagBadge(text: "置顶") }
                if thread.isGood { TagBadge(text: "精品", tint: .orange) }
            }

            Text(thread.title.isEmpty ? "（无标题）" : thread.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)

            if !thread.previewText.isEmpty {
                Text(thread.previewText)
                    .font(.footnote)
                    .foregroundStyle(OolongTheme.secondaryText)
                    .lineLimit(3)
            }

            PreviewImageGrid(images: thread.previewImages, onOpen: onOpenImage)

            // Real buttons, not labels: the like button likes the thread from the
            // list, the comment button opens it. Both are padded to a tappable
            // height with room above, so a tap aimed here cannot land on the
            // picture grid right above it and open the viewer instead.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    statsContent
                    viewsLabel
                }
                .padding(.top, 2)
            } else {
                HStack(spacing: 18) {
                    statsContent
                    Spacer()
                    viewsLabel
                }
                .padding(.top, 2)
            }
        }
        .padding(.vertical, OolongTheme.rowPadding)
    }
}
