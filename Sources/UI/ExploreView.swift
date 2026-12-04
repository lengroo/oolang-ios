import SwiftUI

/// 发现: the recommended feed (c/f/excellent/personalized), the threads of the users one follows
/// (c/f/concern/userlike), the hot list (c/f/forum/hotThreadList) and the hot topics
/// (c/f/recommend/topicList).
struct ExploreView: View {
    enum Tab: String, CaseIterable {
        case recommend = "推荐"
        case following = "关注"
        case hot = "热榜"
        case topics = "话题"
    }

    @EnvironmentObject private var account: AccountModel
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var router = Router.shared
    @State private var tab: Tab = .recommend
    @State private var threads: [ThreadSummary] = []
    @State private var topics: [HotTopic] = []
    @State private var page = 0
    @State private var pageTag = ""
    @State private var lastRequestUnix: Int64 = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var viewerRequest: ViewerRequest?
    @State private var toast: String?
    @State private var dislikedThreadIds: Set<Int64> = []
    @State private var dislikedForumIds: Set<Int64> = []
    @State private var hasMore = true
    /// The like and open actions for this list's rows.
    @StateObject private var rowActions = ThreadRowActions()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("分区", selection: $tab) {
                        ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 8, leading: OolongTheme.padding, bottom: 8, trailing: OolongTheme.padding))
                }

                if let errorMessage {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                }

                if let toast {
                    Section {
                        Text(toast)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(OolongTheme.accentText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(OolongTheme.accentSoft, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: OolongTheme.padding, bottom: 4, trailing: OolongTheme.padding))
                    .listRowBackground(Color.clear)
                }

                // Signed out on the 关注 tab: an inline note with a 登录 button,
                // the way the home screen handles the same state. Tapping the tab
                // used to throw a full login sheet up unasked.
                if tab == .following && !account.isSignedIn {
                    Section {
                        EmptyHint(
                            title: "登录后查看关注的吧",
                            systemImage: "person.crop.circle",
                            detail: "关注的人发的新帖会出现在这里"
                        )
                        Button("登录") { rowActions.showLogin = true }
                            .buttonStyle(.borderedProminent)
                            .tint(OolongTheme.accentDeep)
                            .frame(maxWidth: .infinity)
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: OolongTheme.padding, bottom: 4, trailing: OolongTheme.padding))
                    .listRowBackground(Color.clear)
                } else if tab == .topics {
                    if topics.isEmpty && isLoading { LoadingRow() }
                    if topics.isEmpty && !isLoading && errorMessage == nil {
                        EmptyHint(title: "还没有话题", systemImage: "bubble.left.and.bubble.right", detail: "下拉刷新试试")
                    }
                    ForEach(topics) { topic in
                        topicRow(topic)
                    }
                } else {
                    if threads.isEmpty && isLoading { LoadingRow() }
                    if threads.isEmpty && !isLoading && errorMessage == nil && page > 0 {
                        EmptyHint(title: "这里还没有内容", systemImage: "tray", detail: "下拉刷新试试")
                    }
                    ForEach(threads) { thread in
                        threadRow(thread)
                    }
                    if !threads.isEmpty && !isLoading && hasMore {
                        LoadMoreButton { Task { await loadMore() } }
                    }
                }
            }
            .navigationTitle("发现")
            .refreshable { await reload() }
            // The first open always loads: the refresh setting only decides whether
            // coming back to this tab reloads it, never whether it loads at all.
            // Before this, turning "打开时刷新信息流" off left the recommend page
            // blank until another tab was opened and switched back from.
            .task { if threads.isEmpty && topics.isEmpty { await reload() } }
            .onChange(of: tab) { _ in Task { await reload() } }
            // Signing in while sitting on the 关注 tab loads it: the load is
            // skipped while signed out, so nothing would appear otherwise.
            .onChange(of: account.isSignedIn) { signedIn in
                if signedIn && tab == .following { Task { await reload() } }
            }
            .onChange(of: router.selectedTab) { value in
                if value == 1, !threads.isEmpty, settings.feedAutoRefresh {
                    Task { await reload() }
                }
            }
            .sheet(isPresented: $rowActions.showLogin) { WebLoginView().environmentObject(account) }
            .navigationDestination(isPresented: rowActions.isThreadPresented) {
                if let thread = rowActions.selectedThread {
                    ThreadDetailView(thread: thread, forumName: thread.forumName)
                }
            }
            .fullScreenCover(item: $viewerRequest) { request in
                PhotoViewer(images: request.images, startIndex: request.startIndex, threadId: request.threadId, forumId: request.forumId, loadReplies: request.loadReplies, loadSubReplies: request.loadSubReplies)
            }
        }
    }

    /// One thread row, kept out of `body` so the list stays cheap for the compiler to
    /// type-check: the row (link + like/comment actions + dislike menu) is the biggest
    /// single expression in this view, and the compiler gives up on the whole body
    /// when it has to solve it inline with everything else.
    private func threadRow(_ thread: ThreadSummary) -> some View {
        NavigationLink {
            ThreadDetailView(thread: thread, forumName: thread.forumName)
        } label: {
            ExploreRow(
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
        .contextMenu {
            if tab == .recommend {
                if !thread.dislikeOptions.isEmpty {
                    ForEach(thread.dislikeOptions, id: \.id) { option in
                        Button(option.reason) { Task { await dislike(thread, reasonId: option.id, extra: option.extra) } }
                    }
                } else {
                    Button("不感兴趣") { Task { await dislike(thread, reasonId: 1, extra: "") } }
                    Button("屏蔽这个吧") { Task { await dislike(thread, reasonId: 7, extra: "fid") } }
                }
            }
        }
    }

    /// One hot-topic row, kept out of `body` for the same reason as `threadRow`.
    private func topicRow(_ topic: HotTopic) -> some View {
        NavigationLink {
            TopicDetailView(topic: topic)
        } label: {
            HStack(spacing: 10) {
                PhotoImage(url: topic.pictureURL)
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(topic.name).font(.subheadline.weight(.medium))
                    if !topic.description.isEmpty {
                        Text(topic.description)
                            .font(.caption)
                            .foregroundStyle(OolongTheme.secondaryText)
                            .lineLimit(2)
                    }
                    Text("\(topic.discussCount.abbreviated) 讨论")
                        .font(.caption2)
                        .foregroundStyle(OolongTheme.secondaryText)
                }
            }
        }
    }

    private func reload() async {
        guard !isLoading else { return }
        page = 0
        hasMore = true
        threads = []
        topics = []
        pageTag = ""
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading else { return }
        // The topics tab has no pages; the thread tabs stop when the server says so.
        guard tab == .topics || hasMore else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            switch tab {
            case .recommend:
                let result = try await ProtobufAPI.shared.personalized(refresh: page == 0, page: page + 1)
                let fresh = result.threads.filter { thread in
                    !threads.contains { $0.id == thread.id }
                        && !dislikedThreadIds.contains(thread.id)
                        && !dislikedForumIds.contains(thread.forumId)
                }
                threads.append(contentsOf: fresh)
                hasMore = result.page.hasMore && !fresh.isEmpty
                page += 1
            case .following:
                guard account.isSignedIn else { return }
                let result = try await ProtobufAPI.shared.userLike(pageTag: pageTag, lastRequestUnix: lastRequestUnix)
                let fresh = result.threads.filter { thread in !threads.contains { $0.id == thread.id } }
                threads.append(contentsOf: fresh)
                hasMore = result.hasMore && !fresh.isEmpty
                pageTag = result.pageTag
                lastRequestUnix = Int64(Date().timeIntervalSince1970)
                page += 1
            case .hot:
                let result = try await ProtobufAPI.shared.hotThreads(tabCode: "all")
                let fresh = result.threads.filter { thread in !threads.contains { $0.id == thread.id } }
                threads.append(contentsOf: fresh)
                // The hot list is one list, not pages: asking again returns the same threads.
                hasMore = false
                page += 1
            case .topics:
                topics = try await ProtobufAPI.shared.topics()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Tells the server this thread is not wanted, and hides it here too — the thread itself
    /// for 不感兴趣, the whole forum for 屏蔽这个吧.
    private func dislike(_ thread: ThreadSummary, reasonId: Int, extra: String) async {
        guard account.isSignedIn else { rowActions.showLogin = true; return }
        let clickTime = Int64(Date().timeIntervalSince1970 * 1000)
        do {
            try await FormAPI.shared.submitDislike(
                threadId: thread.id, forumId: thread.forumId,
                reasonIds: [reasonId], extras: [extra], clickTime: clickTime
            )
            if reasonId == 7 {
                dislikedForumIds.insert(thread.forumId)
                threads.removeAll { $0.forumId == thread.forumId }
                showToast("已屏蔽这个吧")
            } else {
                dislikedThreadIds.insert(thread.id)
                threads.removeAll { $0.id == thread.id }
                showToast("已减少此类推荐")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Shows a short note above the list, then clears it, so it never sits there.
    /// Four seconds, not two: a two-second note can vanish before a VoiceOver user
    /// finishes hearing it. While VoiceOver is running the note stays until the
    /// next one or a navigation, so it can always be re-read.
    private func showToast(_ text: String) {
        toast = text
        guard !voiceOverEnabled else { return }
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if toast == text { toast = nil }
        }
    }
}

/// A row of the explore feeds: forum name, title, preview, counts.
struct ExploreRow: View {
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
                if !thread.forumName.isEmpty {
                    ForumChip(name: thread.forumName)
                }
                if let author = thread.author {
                    AvatarView(url: author.portraitURL, name: author.displayName, size: 24, ring: true)
                    Text(author.displayName)
                        .font(.caption.weight(.semibold))
                }
                Text(thread.createdDate.relativeDescription)
                    .font(.caption2)
                    .foregroundStyle(OolongTheme.secondaryText)
                Spacer()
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
