import SwiftUI

/// One thread: its posts, the few replies under each, and what can be done to them — agreeing,
/// storing, reporting, deleting, replying. c/f/pb/page, c/f/pb/floor, c/c/agree/opAgree,
/// c/c/post/addstore, c/c/bawu/delpost.
struct ThreadDetailView: View {
    let thread: ThreadSummary
    let forumName: String

    @EnvironmentObject private var account: AccountModel
    @State private var posts: [PostModel] = []
    @State private var threadInfo: ThreadSummary?
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var toast: String?
    @State private var sortType = 0
    @State private var onlyAuthor = false
    @State private var expanded: [Int64: [SubPostModel]] = [:]
    @State private var loadingFloor: Int64?
    @State private var showComposer = false
    @State private var replyTarget: PostModel?
    @State private var showLogin = false
    @State private var agreedPosts: Set<Int64> = []
    @State private var stored = false
    @State private var confirmDelete: PostModel?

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

                if let errorMessage {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                        .padding(.vertical, 8)
                }
                if let toast {
                    Text(toast)
                        .font(.footnote)
                        .foregroundStyle(OolongTheme.accent)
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
                            guard account.isSignedIn else { showLogin = true; return }
                            replyTarget = post
                            showComposer = true
                        },
                        onAgree: { Task { await agree(post) } },
                        onDelete: { confirmDelete = post }
                    )
                    .task {
                        if post.id == posts.last?.id { await loadMore() }
                    }
                }

                if hasMore {
                    if isLoading {
                        LoadingRow()
                    } else {
                        Button("加载更多楼层") { Task { await loadMore() } }
                            .frame(maxWidth: .infinity)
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
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
            ToolbarItem(placement: .bottomBar) {
                Button {
                    guard account.isSignedIn else { showLogin = true; return }
                    replyTarget = nil
                    showComposer = true
                } label: {
                    Label("回复", systemImage: "square.and.pencil")
                }
            }
        }
        .refreshable { await reload() }
        .task { await reload() }
        .onChange(of: sortType) { _ in Task { await reload() } }
        .onChange(of: onlyAuthor) { _ in Task { await reload() } }
        .sheet(isPresented: $showComposer) {
            ReplyComposer(threadId: current.id, forumId: forumId, forumName: forumName, replyTo: replyTarget)
                .environmentObject(account)
        }
        .sheet(isPresented: $showLogin) {
            WebLoginView().environmentObject(account)
        }
        .confirmationDialog("删除这条回复？", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } })) {
            Button("删除", role: .destructive) {
                if let post = confirmDelete { Task { await delete(post) } }
            }
            Button("取消", role: .cancel) { confirmDelete = nil }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(current.title.isEmpty ? "（无标题）" : current.title)
                .font(.title3.weight(.semibold))
            HStack(spacing: 10) {
                if let author = current.author {
                    AvatarView(url: author.portraitURL, name: author.displayName, size: 22)
                    Text(author.displayName).font(.caption)
                }
                Text(current.createdDate.relativeDescription).font(.caption2).foregroundStyle(OolongTheme.secondaryText)
                Spacer()
                Text("\(current.replyNum) 回复").font(.caption2).foregroundStyle(OolongTheme.secondaryText)
            }
        }
        .padding(OolongTheme.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(OolongTheme.card)
    }

    private func reload() async {
        page = 0
        posts = []
        hasMore = true
        await loadMore()
    }

    private func loadMore() async {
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
                sortType: sortType
            )
            if let thread = result.thread, thread.id != 0 { threadInfo = thread }
            let fresh = result.posts.filter { post in !posts.contains { $0.id == post.id } }
            posts.append(contentsOf: fresh)
            page = next
            hasMore = result.page.hasMore && !fresh.isEmpty
        } catch {
            errorMessage = error.localizedDescription
            hasMore = false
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
        guard account.isSignedIn else { showLogin = true; return }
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
        guard account.isSignedIn else { showLogin = true; return }
        do {
            if stored {
                try await FormAPI.shared.removeStore(threadId: current.id, forumId: forumId)
            } else {
                try await FormAPI.shared.addStore(threadId: current.id, postId: posts.first?.id ?? 0)
            }
            stored.toggle()
            toast = stored ? "已收藏" : "已取消收藏"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func report() async {
        do {
            let check = try await FormAPI.shared.checkReport(postId: posts.first?.id ?? 0)
            toast = check.canReport ? "已提交举报入口" : "这个帖子不能举报"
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

    private var subPosts: [SubPostModel] { expandedSubPosts ?? post.subPosts }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AvatarView(url: post.author?.portraitURL, name: post.author?.displayName ?? "?", size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(post.author?.displayName ?? "匿名")
                        .font(.footnote.weight(.medium))
                    Text("\(post.createdDate.relativeDescription)  \(post.floorLabel)")
                        .font(.caption2)
                        .foregroundStyle(OolongTheme.secondaryText)
                }
                Spacer()
                Button(action: onAgree) {
                    Label(String(post.subPostNumber > 0 ? "" : ""), systemImage: isAgreed ? "hand.thumbsup.fill" : "hand.thumbsup")
                        .labelStyle(.iconOnly)
                        .font(.footnote)
                        .foregroundStyle(isAgreed ? OolongTheme.accent : OolongTheme.secondaryText)
                }
                .buttonStyle(.borderless)
                Button(action: onReply) {
                    Image(systemName: "arrowshape.turn.up.left").font(.footnote)
                }
                .buttonStyle(.borderless)
                if canDelete {
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash").font(.footnote)
                    }
                    .buttonStyle(.borderless)
                }
            }

            Text(post.text)
                .font(.callout)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(post.images) { image in
                ContentImageView(content: image, maxWidth: 260)
            }

            if !subPosts.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(subPosts) { sub in
                        HStack(alignment: .top, spacing: 6) {
                            Text(sub.author?.displayName ?? "匿名")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(OolongTheme.secondaryText)
                            Text(sub.text).font(.caption).lineLimit(4)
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
                        .foregroundStyle(OolongTheme.accent)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(OolongTheme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(OolongTheme.padding)
        .overlay(alignment: .bottom) {
            Rectangle().fill(OolongTheme.separator).frame(height: 0.5)
        }
    }
}
