import SwiftUI

/// The threads and replies the user liked, latest first.
struct LikedView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case threads = "帖子"
        case replies = "回复"

        var id: String { rawValue }
    }

    @State private var mode: Mode = .threads
    @State private var threads: [ThreadSummary] = []
    @State private var replies: [LikedReply] = []
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @EnvironmentObject private var account: AccountModel
    /// The like and open actions for this list's rows.
    @StateObject private var rowActions = ThreadRowActions()

    var body: some View {
        List {
            Picker("类型", selection: $mode) {
                ForEach(Mode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .listRowSeparator(.hidden)
            .onChange(of: mode) { _ in
                Task { await reload() }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(OolongTheme.secondaryText)
                }
            }

            if mode == .threads {
                if threads.isEmpty && isLoading {
                    LoadingRow()
                } else if threads.isEmpty && errorMessage == nil {
                    EmptyHint(
                        title: "还没有赞过的帖子",
                        systemImage: "heart",
                        detail: "给帖子点赞之后，它会出现在这里"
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
                }
            } else {
                if replies.isEmpty && isLoading {
                    LoadingRow()
                } else if replies.isEmpty && errorMessage == nil {
                    EmptyHint(
                        title: "还没有赞过的回复",
                        systemImage: "heart",
                        detail: "给回复点赞之后，它会出现在这里"
                    )
                    .listRowSeparator(.hidden)
                }
                ForEach(replies) { reply in
                    NavigationLink {
                        ThreadDetailView(thread: reply.thread, forumName: reply.thread.forumName)
                    } label: {
                        likedReplyRow(reply)
                    }
                }
            }

            if hasMore && !isLoading && (mode == .threads ? !threads.isEmpty : !replies.isEmpty) {
                Section {
                    Button {
                        Task { await loadMore() }
                    } label: {
                        HStack {
                            Spacer()
                            Text("加载更多")
                                .font(.footnote)
                            Spacer()
                        }
                    }
                }
            }
        }
        .navigationTitle("赞过的")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await reload()
        }
        .task {
            await loadMore()
        }
        .navigationDestination(isPresented: rowActions.isThreadPresented) {
            if let thread = rowActions.selectedThread {
                ThreadDetailView(thread: thread, forumName: thread.forumName)
            }
        }
        .sheet(isPresented: $rowActions.showLogin) { WebLoginView().environmentObject(account) }
    }

    /// One reply the user liked, under the thread it was made in.
    private func likedReplyRow(_ reply: LikedReply) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                AvatarView(url: TiebaUser.portraitURL(reply.authorPortrait), name: reply.authorName, size: 18)
                Text(reply.authorName)
                    .font(.caption)
                    .foregroundStyle(OolongTheme.secondaryText)
                Spacer()
                Text(reply.createdDate, style: .relative)
                    .font(.caption)
                    .foregroundStyle(OolongTheme.secondaryText)
            }
            if !reply.content.isEmpty {
                Text(reply.content)
                    .font(.subheadline)
                    .lineLimit(3)
            }
            Text(reply.thread.title)
                .font(.footnote)
                .foregroundStyle(OolongTheme.secondaryText)
                .lineLimit(1)
        }
    }

    private func reload() async {
        page = 0
        threads = []
        replies = []
        hasMore = true
        errorMessage = nil
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let next = page + 1
            let result = try await FormAPI.shared.likes(replies: mode == .replies, page: next)
            if mode == .threads {
                threads.append(contentsOf: result.threads.filter { thread in
                    !threads.contains { $0.id == thread.id }
                })
            } else {
                replies.append(contentsOf: result.replies.filter { reply in
                    !replies.contains { $0.id == reply.id }
                })
            }
            page = next
            hasMore = result.hasMore
        } catch {
            errorMessage = error.localizedDescription
            hasMore = false
        }
    }
}
