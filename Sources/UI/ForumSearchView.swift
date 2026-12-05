import SwiftUI

/// Searching inside one forum: mo/q/search/thread with the forum name and ct=2, the page the
/// Android app opens from a forum's search entry.
struct ForumSearchView: View {
    let forumName: String
    let forumId: Int64

    @State private var keyword = ""
    @State private var threads: [SearchedThread] = []
    @State private var page = 0
    @State private var hasMore = false
    @State private var isLoading = false
    @State private var searched = false
    @State private var errorMessage: String?
    @State private var onlyThreads = true

    var body: some View {
        List {
            if let errorMessage {
                ErrorBanner(message: errorMessage) { Task { await search(reset: true) } }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .transition(.opacity)
            }

            if !threads.isEmpty {
                Section {
                    Picker("范围", selection: $onlyThreads) {
                        Text("只看主题").tag(true)
                        Text("含回复").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: onlyThreads) { _ in
                        Task { await search(reset: true) }
                    }
                }
                .listRowInsets(EdgeInsets(top: 6, leading: OolongTheme.padding, bottom: 6, trailing: OolongTheme.padding))
            }

            if threads.isEmpty && isLoading {
                LoadingRow()
            } else if threads.isEmpty && searched && errorMessage == nil {
                EmptyHint(
                    title: "这个吧里没搜到",
                    systemImage: "magnifyingglass",
                    detail: "换个词试试"
                )
                .listRowSeparator(.hidden)
                .transition(.opacity)
            }

            ForEach(threads) { item in
                NavigationLink {
                    ThreadDetailView(thread: summary(of: item), forumName: forumName)
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.title.isEmpty ? "（无标题）" : item.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                        if !item.content.isEmpty {
                            Text(item.content)
                                .font(.footnote)
                                .foregroundStyle(OolongTheme.secondaryText)
                                .lineLimit(2)
                        }
                        HStack(spacing: 8) {
                            Text(item.authorName)
                            if item.replyNum > 0 { Text("\(item.replyNum) 回复") }
                            Spacer()
                            Text(item.timeText)
                        }
                        .font(.caption2)
                        .foregroundStyle(OolongTheme.secondaryText)
                    }
                    .padding(.vertical, 4)
                }
            }

            if hasMore {
                if isLoading {
                    LoadingRow()
                } else {
                    LoadMoreButton { Task { await search(reset: false) } }
                }
            }
        }
        .listStyle(.plain)
        .animation(OolongMotion.fadeIn, value: threads.isEmpty)
        .navigationTitle("在「\(forumName)」里搜")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $keyword, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜这个吧里的帖子")
        .onSubmit(of: .search) {
            Task { await search(reset: true) }
        }
    }

    private func summary(of item: SearchedThread) -> ThreadSummary {
        ThreadSummary(
            id: item.threadId,
            title: item.title,
            replyNum: item.replyNum,
            viewNum: 0,
            agreeNum: 0,
            commentNum: 0,
            createTime: item.time,
            isTop: false,
            isGood: false,
            author: TiebaUser(
                id: item.authorId,
                name: item.authorName,
                nameShow: item.authorName,
                portrait: item.authorPortrait,
                level: 0
            ),
            abstracts: [],
            forumId: forumId != 0 ? forumId : item.forumId,
            forumName: forumName
        )
    }

    private func search(reset: Bool) async {
        let word = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }
        if reset {
            page = 0
            withAnimation(OolongMotion.fadeOut) { threads = [] }
            hasMore = false
        }
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let next = page + 1
            let result = try await SearchAPI.shared.threadsInForum(
                keyword: word,
                forumName: forumName,
                forumId: forumId,
                page: next,
                sort: 1,
                onlyThreads: onlyThreads
            )
            let fresh = result.threads.filter { item in !threads.contains { $0.id == item.id } }
            withAnimation(OolongMotion.settle) { threads.append(contentsOf: fresh) }
            hasMore = result.hasMore && !fresh.isEmpty
            page = next
            searched = true
        } catch {
            errorMessage = error.localizedDescription
            searched = true
        }
    }
}
