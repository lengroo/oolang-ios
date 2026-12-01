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
                        Text(toast).font(.footnote).foregroundStyle(OolongTheme.accent)
                    }
                }

                if tab == .topics {
                    if topics.isEmpty && isLoading { LoadingRow() }
                    if topics.isEmpty && !isLoading && errorMessage == nil {
                        EmptyHint(title: "还没有话题", systemImage: "bubble.left.and.bubble.right", detail: "下拉刷新试试")
                    }
                    ForEach(topics) { topic in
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
                } else {
                    if threads.isEmpty && isLoading { LoadingRow() }
                    if threads.isEmpty && !isLoading && errorMessage == nil && page > 0 {
                        EmptyHint(title: "这里还没有内容", systemImage: "tray", detail: "下拉刷新试试")
                    }
                    ForEach(threads) { thread in
                        NavigationLink {
                            ThreadDetailView(thread: thread, forumName: thread.forumName)
                        } label: {
                            ExploreRow(
                                thread: thread,
                                onOpenImage: { index in
                                    viewerRequest = ViewerRequest(
                                        images: thread.previewImages,
                                        startIndex: index,
                                        loadMore: replyImagesLoader(for: thread)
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
                    if !threads.isEmpty && !isLoading && hasMore {
                        Button("加载更多") { Task { await loadMore() } }
                            .frame(maxWidth: .infinity)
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
                PhotoViewer(images: request.images, startIndex: request.startIndex, loadMore: request.loadMore)
            }
        }
    }

    /// The replies' pictures for the viewer to append after the opening post's pictures, or
    /// nil when the setting is off. Kept out of the row so the compiler does not have to
    /// type-check the closure inside the list body.
    private func replyImagesLoader(for thread: ThreadSummary) -> (() async -> [RichContent])? {
        guard settings.viewerLoadsReplyImages else { return nil }
        return { [thread] in
            let page = try? await OolongAPI.shared.threadPage(
                threadId: thread.id, forumId: thread.forumId, page: 1
            )
            return page?.posts.flatMap { $0.images } ?? []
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
                guard account.isSignedIn else { rowActions.showLogin = true; return }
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
    private func showToast(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                if !thread.forumName.isEmpty {
                    ForumChip(name: thread.forumName)
                }
                if let author = thread.author {
                    AvatarView(url: author.portraitURL, name: author.displayName, size: 22)
                    Text(author.displayName)
                        .font(.caption.weight(.medium))
                }
                Text(thread.createdDate.relativeDescription)
                    .font(.caption2)
                    .foregroundStyle(OolongTheme.secondaryText)
                Spacer()
            }
            Text(thread.title.isEmpty ? "（无标题）" : thread.title)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            if !thread.previewText.isEmpty {
                Text(thread.previewText)
                    .font(.caption)
                    .foregroundStyle(OolongTheme.secondaryText)
                    .lineLimit(3)
            }
            PreviewImageGrid(images: thread.previewImages, onOpen: onOpenImage)
            // Real buttons, not labels: the like button likes the thread from the
            // list, the comment button opens it. Both are padded to a tappable
            // height with room above, so a tap aimed here cannot land on the
            // picture grid right above it and open the viewer instead.
            HStack(spacing: 16) {
                Button(action: { onOpenThread?() }) {
                    Label(thread.replyNum.abbreviated, systemImage: "bubble.right")
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button(action: { onAgree?() }) {
                    Label(shownAgreeNum.abbreviated, systemImage: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(isLiked ? OolongTheme.accent : OolongTheme.secondaryText)
                Spacer()
                Label(thread.viewNum.abbreviated, systemImage: "eye")
                    .padding(.vertical, 6)
            }
            .font(.caption2)
            .foregroundStyle(OolongTheme.secondaryText)
            .padding(.top, 2)
        }
        .padding(.vertical, 3)
    }
}
