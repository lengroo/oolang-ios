import SwiftUI

/// 我的收藏, from c/f/post/threadstore.
struct ThreadStoreView: View {
    @EnvironmentObject private var account: AccountModel
    @State private var threads: [ThreadSummary] = []
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    /// The like and open actions for this list's rows.
    @StateObject private var rowActions = ThreadRowActions()

    var body: some View {
        List {
            if let errorMessage {
                ErrorBanner(message: errorMessage) { Task { await reload() } }
            }
            if threads.isEmpty && isLoading {
                LoadingRow()
            } else if threads.isEmpty && errorMessage == nil {
                EmptyHint(
                    title: "还没有收藏",
                    systemImage: "bookmark",
                    detail: "在帖子的菜单里可以收藏"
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
        .navigationTitle("我的收藏")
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
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let next = page + 1
            let result = try await FormAPI.shared.threadStore(page: next)
            let fresh = result.threads.filter { thread in !threads.contains { $0.id == thread.id } }
            threads.append(contentsOf: fresh)
            // The store page carries no has-more flag: an empty page is the end.
            hasMore = !fresh.isEmpty
            page = next
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
