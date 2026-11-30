import SwiftUI

/// One hot topic: what it is, the threads in it, and the forums it is talked about in —
/// c/f/hottopic/topicDetail, the page the Android app opens from a topic.
struct TopicDetailView: View {
    let topic: HotTopic

    @State private var detail: HotTopic?
    @State private var threads: [ThreadSummary] = []
    @State private var forums: [ForumSummary] = []
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @EnvironmentObject private var account: AccountModel
    /// The like and open actions for this list's rows.
    @StateObject private var rowActions = ThreadRowActions()

    private var shown: HotTopic { detail ?? topic }

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    PhotoImage(url: shown.pictureURL)
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(shown.name).font(.headline)
                        if !shown.description.isEmpty {
                            Text(shown.description)
                                .font(.caption)
                                .foregroundStyle(OolongTheme.secondaryText)
                                .lineLimit(3)
                        }
                        if shown.discussCount > 0 {
                            Text("\(shown.discussCount.abbreviated) 讨论")
                                .font(.caption2)
                                .foregroundStyle(OolongTheme.secondaryText)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            if let errorMessage {
                Section {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

            if !forums.isEmpty {
                Section("相关吧") {
                    ForEach(forums) { forum in
                        NavigationLink {
                            ForumThreadListView(forumName: forum.name)
                        } label: {
                            HStack(spacing: 10) {
                                AvatarView(url: forum.avatarURL, name: forum.name, size: 34)
                                Text(forum.name).font(.subheadline.weight(.medium))
                                Spacer()
                                if forum.memberNum > 0 {
                                    Text("\(forum.memberNum.abbreviated) 人")
                                        .font(.caption2)
                                        .foregroundStyle(OolongTheme.secondaryText)
                                }
                            }
                        }
                    }
                }
            }

            Section {
                if threads.isEmpty && isLoading {
                    LoadingRow()
                } else if threads.isEmpty && errorMessage == nil {
                    EmptyHint(
                        title: "这个话题下还没有帖子",
                        systemImage: "text.bubble",
                        detail: nil
                    )
                    .listRowSeparator(.hidden)
                }
                ForEach(threads) { thread in
                    NavigationLink {
                        ThreadDetailView(thread: thread, forumName: thread.forumName)
                    } label: {
                        ThreadRowView(
                            thread: thread,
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
                if hasMore && !threads.isEmpty && !isLoading {
                    Button("加载更多") { Task { await loadMore() } }
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle(topic.name)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reload() }
        .task { await reload() }
        .navigationDestination(isPresented: rowActions.isThreadPresented) {
            if let thread = rowActions.selectedThread {
                ThreadDetailView(thread: thread, forumName: thread.forumName)
            }
        }
        .sheet(isPresented: $rowActions.showLogin) { WebLoginView().environmentObject(account) }
    }

    private func reload() async {
        guard !isLoading else { return }
        page = 0
        hasMore = true
        threads = []
        forums = []
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let next = page + 1
            let result = try await FormAPI.shared.topicDetail(
                topicId: topic.id,
                name: topic.name,
                page: next,
                lastThreadId: threads.last?.id ?? 0
            )
            if let fresh = result.topic { detail = fresh }
            let newThreads = result.threads.filter { thread in !threads.contains { $0.id == thread.id } }
            threads.append(contentsOf: newThreads)
            for forum in result.forums where !forums.contains(where: { $0.id == forum.id }) {
                forums.append(forum)
            }
            hasMore = result.hasMore && !newThreads.isEmpty
            page = next
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
