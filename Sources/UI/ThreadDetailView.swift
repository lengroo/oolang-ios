import SwiftUI

/// One thread: its posts, the few replies under each, and what can be done to them — agreeing,
/// storing, reporting, deleting, replying. c/f/pb/page, c/f/pb/floor, c/c/agree/opAgree,
/// c/c/post/addstore, c/c/bawu/delpost.
struct ThreadDetailView: View {
    let thread: ThreadSummary
    let forumName: String

    @EnvironmentObject private var account: AccountModel
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @ObservedObject private var settings = SettingsStore.shared
    @State private var posts: [PostModel] = []
    @State private var threadInfo: ThreadSummary?
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var toast: String?
    @State private var sortType = 0
    @State private var sortApplied = false
    @State private var onlyAuthor = false
    @State private var expanded: [Int64: [SubPostModel]] = [:]
    @State private var loadingFloor: Int64?
    /// One sheet at a time: the composer, the login page, the report page, the
    /// moderation panel. A single .sheet(item:) instead of four booleans, so two
    /// presentations can never collide and the current one is always visible.
    private enum Sheet: Identifiable {
        case composer(replyTo: PostModel?)
        case login
        case report(URL)
        case moderation

        var id: String {
            switch self {
            case .composer: return "composer"
            case .login: return "login"
            case .report: return "report"
            case .moderation: return "moderation"
            }
        }
    }
    @State private var sheet: Sheet?
    @State private var agreedPosts: Set<Int64> = []
    @State private var stored = false
    @State private var confirmDelete: PostModel?
    @State private var viewerRequest: ViewerRequest?
    @State private var playingVideo: TiebaVideo?
    @State private var isFollowing = false
    /// The follow check failed, so the button cannot know which way it goes yet.
    @State private var followError = false
    @State private var showJump = false
    @State private var jumpText = ""
    @State private var following = false

    init(thread: ThreadSummary, forumName: String) {
        self.thread = thread
        self.forumName = forumName
    }

    private var current: ThreadSummary { threadInfo ?? thread }
    private var forumId: Int64 { current.forumId }
    private var isOwnThread: Bool { current.author?.id == account.session?.uidValue }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header

                if let poll = current.poll {
                    PollView(
                        poll: poll,
                        threadId: current.id,
                        forumId: forumId,
                        onNeedLogin: { sheet = .login },
                        onVoted: { await reload() }
                    )
                }

                if let errorMessage {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                        .padding(.vertical, 8)
                }
                if let toast {
                    Text(toast)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(OolongTheme.accentText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(OolongTheme.accentSoft, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
                        .padding(.horizontal, OolongTheme.padding)
                        .padding(.vertical, 6)
                }

                ForEach(posts) { post in
                    PostCell(
                        post: post,
                        isAgreed: agreedPosts.contains(post.id),
                        expandedSubPosts: expanded[post.id],
                        isLoadingFloor: loadingFloor == post.id,
                        canDelete: post.author?.id == account.session?.uidValue || isOwnThread,
                        onExpand: { Task { await expandFloor(post) } },
                        onReply: {
                            guard account.isSignedIn else { sheet = .login; return }
                            sheet = .composer(replyTo: post)
                        },
                        onAgree: { Task { await agree(post) } },
                        onDelete: { confirmDelete = post },
                        onOpenImage: { index in
                            // The viewer pages through every picture the thread has
                            // loaded so far, not just this post's, as the thread's
                            // own picture page does.
                            let before = posts.prefix(while: { $0.id != post.id }).flatMap { $0.images }.count
                            viewerRequest = ViewerRequest(images: posts.flatMap { $0.images }, startIndex: before + index, threadId: current.id, forumId: forumId, loadReplies: settings.viewerLoadsReplyImages, loadSubReplies: settings.viewerLoadsSubReplyImages)
                        },
                        onOpenSubImage: { images, index in
                            viewerRequest = ViewerRequest(images: images, startIndex: index)
                        },
                        onOpenVideo: { video in
                            playingVideo = video
                        },
                        showMedia: !settings.hideMedia
                    )
                    .task {
                        if post.id == posts.last?.id { await loadMore() }
                    }
                }

                if posts.isEmpty && !isLoading && errorMessage == nil {
                    EmptyHint(
                        title: "这里还没有楼层",
                        systemImage: "text.bubble",
                        detail: "下拉可以刷新"
                    )
                    .listRowSeparator(.hidden)
                }

                if hasMore {
                    if isLoading {
                        LoadingRow()
                    } else {
                        LoadMoreButton(label: "加载更多楼层") { Task { await loadMore() } }
                            .padding(.horizontal, OolongTheme.padding)
                            .padding(.vertical, 16)
                    }
                } else if !posts.isEmpty {
                    Text("没有更多了").font(.caption).foregroundStyle(OolongTheme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                }
            }
        }
        .background(OolongTheme.background)
        .navigationTitle(current.title.isEmpty ? forumName : current.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Toggle("只看楼主", isOn: $onlyAuthor)
                    Button {
                        jumpText = String(page + 1)
                        showJump = true
                    } label: {
                        Label("跳到第 \(page + 1) 页", systemImage: "arrow.up.arrow.down.circle")
                    }
                    Picker("排序", selection: $sortType) {
                        Text("正序").tag(0)
                        Text("倒序").tag(1)
                        Text("热门").tag(2)
                    }
                    Divider()
                    Button {
                        Task { await toggleStore() }
                    } label: {
                        Label(stored ? "取消收藏" : "收藏", systemImage: stored ? "bookmark.fill" : "bookmark")
                    }
                    Button {
                        Task { await report() }
                    } label: {
                        Label("举报", systemImage: "flag")
                    }
                    if isOwnThread {
                        Button(role: .destructive) {
                            Task { await deleteThread() }
                        } label: {
                            Label("删除主题", systemImage: "trash")
                        }
                    }
                    Divider()
                    Button {
                        if followError {
                            Task { await loadFollowState() }
                        } else {
                            Task { await toggleFollow() }
                        }
                    } label: {
                        Label(
                            followError ? "关注状态未知，点按重试" : (isFollowing ? "取消关注本吧" : "关注本吧"),
                            systemImage: followError ? "exclamationmark.circle" : (isFollowing ? "heart.slash" : "heart")
                        )
                    }
                    .disabled(following || !account.isSignedIn)
                    Divider()
                    Button {
                        sheet = .moderation
                    } label: {
                        Label("吧务管理", systemImage: "shield.lefthalf.filled")
                    }
                    ShareLink(item: URL(string: "https://tieba.baidu.com/p/\(thread.id)")!) {
                        Label("分享", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        UIPasteboard.general.string = "https://tieba.baidu.com/p/\(thread.id)"
                    } label: {
                        Label("复制链接", systemImage: "link")
                    }
                    Button {
                        if let url = URL(string: "https://tieba.baidu.com/p/\(thread.id)") {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label("在浏览器打开", systemImage: "safari")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("更多操作")
            }

            if !settings.hideReply {
                ToolbarItem(placement: .bottomBar) {
                    Button {
                        guard account.isSignedIn else { sheet = .login; return }
                        sheet = .composer(replyTo: nil)
                    } label: {
                        Label("回复", systemImage: "square.and.pencil")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(OolongTheme.accentDeep)
                }
            }
        }
        .refreshable { await reload() }
        .task {
            if !sortApplied {
                sortType = settings.defaultSortType
                sortApplied = true
            }
            await reload()
            await loadFollowState()
        }
        .onChange(of: sortType) { _ in Task { await reload() } }
        .onChange(of: onlyAuthor) { _ in Task { await reload() } }
        .alert("跳到第几页", isPresented: $showJump) {
            TextField("页码", text: $jumpText)
                .keyboardType(.numberPad)
            Button("跳转") {
                Task { await jumpToPage(Int(jumpText) ?? 1) }
            }
            Button("取消", role: .cancel) {}
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .composer(let replyTo):
                ReplyComposer(threadId: current.id, forumId: forumId, forumName: forumName, replyTo: replyTo)
                    .environmentObject(account)
            case .login:
                WebLoginView().environmentObject(account)
            case .report(let url):
                NavigationStack {
                    TiebaWebView(url: url)
                        .navigationTitle("举报")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("关闭") { self.sheet = nil }
                            }
                        }
                }
            case .moderation:
                ModerationPanel(
                    forumName: current.forumName,
                    forumId: current.forumId,
                    threadId: current.id,
                    posts: posts
                ) {
                    await reload()
                }
                .environmentObject(account)
            }
        }
        .fullScreenCover(item: $viewerRequest) { request in
            PhotoViewer(images: request.images, startIndex: request.startIndex, threadId: request.threadId, forumId: request.forumId, loadReplies: request.loadReplies, loadSubReplies: request.loadSubReplies)
        }
        .fullScreenCover(item: $playingVideo) { video in
            VideoViewer(video: video, title: current.title)
        }
        .confirmationDialog("删除这条回复？", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } })) {
            Button("删除", role: .destructive) {
                if let post = confirmDelete { Task { await delete(post) } }
            }
            Button("取消", role: .cancel) { confirmDelete = nil }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !current.forumName.isEmpty {
                ForumChip(name: current.forumName)
            }
            Text(current.title.isEmpty ? "（无标题）" : current.title)
                .font(.title3.weight(.semibold))
            HStack(spacing: 8) {
                if let author = current.author {
                    AvatarView(url: author.portraitURL, name: author.displayName, size: 32, ring: true)
                    Text(author.displayName)
                        .font(.subheadline.weight(.medium))
                    if author.level > 0 {
                        TagBadge(text: "Lv.\(author.level)", tint: OolongTheme.secondaryText)
                    }
                }
                Text(current.createdDate.relativeDescription)
                    .font(.caption2)
                    .foregroundStyle(OolongTheme.secondaryText)
                Spacer()
            }
            HStack(spacing: 14) {
                StatLabel(systemName: "eye", text: current.viewNum.abbreviated)
                StatLabel(systemName: "bubble.right", text: current.replyNum.abbreviated)
                StatLabel(systemName: "hand.thumbsup", text: current.agreeNum.abbreviated)
            }
        }
        .padding(OolongTheme.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(OolongTheme.card)
        .overlay(alignment: .bottom) {
            Rectangle().fill(OolongTheme.separator).frame(height: 0.5)
        }
    }

    /// Walks the pages up to the one asked for, so a long thread can be skipped into.
    private func jumpToPage(_ target: Int) async {
        let goal = max(1, target)
        guard goal != page + 1 else { return }
        posts = []
        expanded = [:]
        page = 0
        hasMore = true
        while page < goal - 1 && hasMore {
            await loadMore()
        }
        await loadMore(refresh: true)
    }

    private func reload() async {
        guard !isLoading else { return }
        page = 0
        posts = []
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
            let result = try await OolongAPI.shared.threadPage(
                threadId: current.id,
                forumId: forumId,
                page: next,
                seeLz: onlyAuthor,
                sortType: sortType,
                refresh: refresh && next == 1
            )
            if let thread = result.thread, thread.id != 0 { threadInfo = thread }
            let fresh = result.posts.filter { post in !posts.contains { $0.id == post.id } }
            posts.append(contentsOf: fresh)
            // The server says which floors this account already liked, so the mark survives a
            // relaunch instead of starting blank every time.
            for post in fresh where post.hasAgree {
                agreedPosts.insert(post.id)
            }
            page = next
            if next == 1 { ThreadHistory.record(thread: current, forumName: forumName) }
            hasMore = result.page.hasMore && !fresh.isEmpty
        } catch {
            errorMessage = error.localizedDescription
            hasMore = false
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

    /// Whether the account follows the forum this thread is in.
    private func loadFollowState() async {
        guard current.forumId != 0 else { return }
        followError = false
        guard let detail = try? await ProtobufAPI.shared.forumDetail(forumId: current.forumId) else {
            // A failed check must not pose as "not following": the button offers a retry
            // instead of flipping the forum to followed by mistake.
            followError = true
            return
        }
        isFollowing = detail.isLike
    }

    private func toggleFollow() async {
        guard current.forumId != 0 else { return }
        following = true
        defer { following = false }
        do {
            if isFollowing {
                try await FormAPI.shared.unlikeForum(
                    forumId: current.forumId,
                    forumName: current.forumName
                )
            } else {
                try await FormAPI.shared.likeForum(
                    forumId: current.forumId,
                    forumName: current.forumName,
                    hasHead: true
                )
            }
            isFollowing.toggle()
            showToast(isFollowing ? "已关注本吧" : "已取消关注")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func expandFloor(_ post: PostModel) async {
        guard loadingFloor == nil else { return }
        loadingFloor = post.id
        defer { loadingFloor = nil }
        do {
            let result = try await OolongAPI.shared.floorPage(
                threadId: current.id,
                postId: post.id,
                forumId: forumId,
                page: 1,
                byTime: true,
                previewIds: post.subPosts.map { $0.id }
            )
            expanded[post.id] = result.posts
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func agree(_ post: PostModel) async {
        guard account.isSignedIn else { sheet = .login; return }
        let agreed = agreedPosts.contains(post.id)
        do {
            _ = try await FormAPI.shared.opAgree(
                target: .post(threadId: current.id, postId: post.id),
                forumId: forumId,
                undo: agreed
            )
            if agreed { agreedPosts.remove(post.id) } else { agreedPosts.insert(post.id) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func toggleStore() async {
        guard account.isSignedIn else { sheet = .login; return }
        do {
            if stored {
                try await FormAPI.shared.removeStore(threadId: current.id, forumId: forumId)
            } else {
                try await FormAPI.shared.addStore(threadId: current.id, postId: posts.first?.id ?? 0)
            }
            stored.toggle()
            showToast(stored ? "已收藏" : "已取消收藏")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Opens the report page for the thread's first post, the way the Android app does:
    /// checkjubao hands back the page's address, and the page itself takes the report.
    private func report() async {
        do {
            let check = try await FormAPI.shared.reportUrl(postId: posts.first?.id ?? 0)
            if let raw = check.url, let url = URL(string: raw) {
                sheet = .report(url)
            } else {
                showToast(check.canReport ? "服务器没有给出举报页面" : "这个帖子不能举报")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(_ post: PostModel) async {
        do {
            try await FormAPI.shared.deletePost(threadId: current.id, postId: post.id, forumId: forumId)
            posts.removeAll { $0.id == post.id }
            toast = "已删除"
        } catch {
            errorMessage = error.localizedDescription
        }
        confirmDelete = nil
    }

    private func deleteThread() async {
        do {
            try await FormAPI.shared.deleteThread(threadId: current.id, forumId: forumId)
            toast = "已删除主题"
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// One post: who, what floor, the text and pictures, the replies shown under it, and its actions.
struct PostCell: View {
    let post: PostModel
    let isAgreed: Bool
    let expandedSubPosts: [SubPostModel]?
    let isLoadingFloor: Bool
    let canDelete: Bool
    let onExpand: () -> Void
    let onReply: () -> Void
    let onAgree: () -> Void
    let onDelete: () -> Void
    let onOpenImage: (Int) -> Void
    let onOpenSubImage: ([RichContent], Int) -> Void
    let onOpenVideo: (TiebaVideo) -> Void
    let showMedia: Bool

    /// Floors show a few replies; "楼中楼默认折叠" hides even those until the cell is expanded.
    private var subPosts: [SubPostModel] {
        if let expandedSubPosts { return expandedSubPosts }
        return SettingsStore.shared.subPostsCollapsed ? [] : post.subPosts
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AvatarView(url: post.author?.portraitURL, name: post.author?.displayName ?? "?", size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(post.author?.displayName ?? "匿名")
                        .font(.footnote.weight(.medium))
                    HStack(spacing: 6) {
                        Text(post.createdDate.relativeDescription)
                            .font(.caption2)
                            .foregroundStyle(OolongTheme.secondaryText)
                        if post.floor > 0 {
                            TagBadge(text: post.floorLabel, tint: OolongTheme.secondaryText)
                        }
                    }
                }
                Spacer()
                Button(action: onAgree) {
                    Image(systemName: isAgreed ? "hand.thumbsup.fill" : "hand.thumbsup")
                        .font(.footnote)
                        .foregroundStyle(isAgreed ? OolongTheme.accentText : OolongTheme.secondaryText)
                        .frame(width: 32, height: 32)
                        .background(OolongTheme.card, in: Circle())
                        // The circle stays 32 pt, but the hit area is 44 pt: the
                        // 32 pt button was below the platform's default control size.
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("点赞")
                .accessibilityValue(isAgreed ? "已点赞" : "未点赞")
                Button(action: onReply) {
                    Image(systemName: "arrowshape.turn.up.left")
                        .font(.footnote)
                        .frame(width: 32, height: 32)
                        .background(OolongTheme.card, in: Circle())
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("回复这条帖子")
                if canDelete {
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash")
                            .font(.footnote)
                            .frame(width: 32, height: 32)
                            .background(OolongTheme.card, in: Circle())
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("删除这条回复")
                }
            }

            EmoticonText(contents: post.contents)
                .contextMenu {
                    Button {
                        UIPasteboard.general.string = post.text
                    } label: {
                        Label("复制文字", systemImage: "doc.on.doc")
                    }
                    Button {
                        UIPasteboard.general.string = "https://tieba.baidu.com/p/\(post.threadId)/p/\(post.id)"
                    } label: {
                        Label("复制楼层链接", systemImage: "link")
                    }
                }

            if !showMedia {
                if post.video != nil || !post.images.isEmpty {
                    Text("媒体已按设置隐藏")
                        .font(.caption2)
                        .foregroundStyle(OolongTheme.secondaryText)
                }
            } else {
                if let video = post.video, video.playURL != nil {
                    VideoCard(video: video, maxWidth: 260) {
                        onOpenVideo(video)
                    }
                }

                ForEach(post.images) { image in
                    ContentImageView(
                        content: image,
                        siblings: post.images,
                        maxWidth: 260,
                        onOpen: onOpenImage
                    )
                }
            }

            if !subPosts.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(subPosts) { sub in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .top, spacing: 6) {
                                Text(sub.author?.displayName ?? "匿名")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(OolongTheme.secondaryText)
                                EmoticonText(contents: sub.contents, font: .caption)
                                    .lineLimit(4)
                            }
                            // A reply that is only a picture used to show as the literal
                            // text "[图片]"; its pictures are thumbnails here instead,
                            // opening the same viewer as the post's own pictures.
                            if !sub.images.isEmpty {
                                HStack(spacing: 6) {
                                    ForEach(sub.images) { image in
                                        ContentImageView(
                                            content: image,
                                            siblings: sub.images,
                                            maxWidth: 96,
                                            onOpen: { index in onOpenSubImage(sub.images, index) }
                                        )
                                    }
                                }
                            }
                        }
                    }
                    if post.subPostNumber > subPosts.count {
                        Button {
                            onExpand()
                        } label: {
                            if isLoadingFloor {
                                ProgressView().controlSize(.mini)
                            } else {
                                Text("展开 \(post.subPostNumber) 条回复").font(.caption2)
                            }
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(OolongTheme.accentText)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(OolongTheme.card, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
            }
        }
        .padding(OolongTheme.padding)
        .overlay(alignment: .bottom) {
            Rectangle().fill(OolongTheme.separator).frame(height: 0.5)
        }
    }
}
