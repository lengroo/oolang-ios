import SwiftUI

/// One thread: its posts, the few replies under each, and a way to add one. c/f/pb/page and
/// c/f/pb/floor, paged the way ThreadRemoteDataSource.kt pages them.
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
    @State private var sortType = 0
    @State private var onlyAuthor = false
    @State private var expanded: [Int64: [SubPostModel]] = [:]
    @State private var loadingFloor: Int64?
    @State private var showComposer = false
    @State private var replyTarget: PostModel?
    @State private var showLogin = false

    private var current: ThreadSummary { threadInfo ?? thread }
    private var forumId: Int64 {
        let id = current.forumId
        return id
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header

                if let errorMessage {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                        .padding(.vertical, 8)
                }

                ForEach(posts) { post in
                    PostCell(
                        post: post,
                        expandedSubPosts: expanded[post.id],
                        isLoadingFloor: loadingFloor == post.id,
                        onExpand: { Task { await expandFloor(post) } },
                        onReply: {
                            guard account.isSignedIn else { showLogin = true; return }
                            replyTarget = post
                            showComposer = true
                        }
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
            ReplyComposer(
                threadId: current.id,
                forumId: forumId,
                forumName: forumName,
                replyTo: replyTarget
            )
            .environmentObject(account)
        }
        .sheet(isPresented: $showLogin) {
            LoginView().environmentObject(account)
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
}

/// One post: who, what floor, the text and pictures, the replies shown under it.
struct PostCell: View {
    let post: PostModel
    let expandedSubPosts: [SubPostModel]?
    let isLoadingFloor: Bool
    let onExpand: () -> Void
    let onReply: () -> Void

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
                Button(action: onReply) {
                    Image(systemName: "arrowshape.turn.up.left").font(.footnote)
                }
                .buttonStyle(.borderless)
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
