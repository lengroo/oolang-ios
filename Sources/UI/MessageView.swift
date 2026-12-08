import SwiftUI

/// 回复 / @提到 / 赞, from c/u/feed/replyme, atme and agreeme. The tab row is a
/// capsule, the date sits under the name, and every row opens its thread.
struct MessageView: View {
    enum Mode: String, CaseIterable {
        case replyMe = "回复"
        case atMe = "提到"
        case agreeMe = "赞"
    }

    var mode: Mode = .replyMe

    @State private var selected: Mode = .replyMe
    @State private var feeds: [FeedResult.Item] = []
    @State private var agrees: [AgreeMeItem] = []
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    /// A pull-to-refresh is running: the refresh control already spins, so
    /// the skeleton stays off and the old list is not swapped for placeholders.
    @State private var isPullRefreshing = false
    @State private var errorMessage: String?
    @State private var selectedThread: ThreadSummary?
    @State private var path = NavigationPath()

    // Observes the theme: the accent tokens read SettingsStore, and this tab
    // is the one that did not observe it, so it kept the old accent after a
    // theme switch until something else re-rendered it.
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var router = Router.shared

    init(mode: Mode = .replyMe) {
        self.mode = mode
    }

    /// The likes, grouped by thread and day the way upstream aggregates them: one
    /// row per thread per day, with the people who liked it that day.
    private var groupedAgrees: [[AgreeMeItem]] {
        var groups: [[AgreeMeItem]] = []
        var indexByKey: [String: Int] = [:]
        let calendar = Calendar.current
        for item in agrees {
            let day = calendar.startOfDay(for: item.createdDate)
            let key = "\(item.thread?.id ?? 0)-\(day.timeIntervalSince1970)"
            if let index = indexByKey[key] {
                groups[index].append(item)
            } else {
                indexByKey[key] = groups.count
                groups.append([item])
            }
        }
        return groups
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    HStack {
                        Spacer()
                        CapsuleTabRow(tabs: Mode.allCases, label: { $0.rawValue }, selection: $selected)
                        Spacer()
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: OolongTheme.padding, bottom: 8, trailing: OolongTheme.padding))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                if let errorMessage, feeds.isEmpty && agrees.isEmpty {
                    Section {
                        ErrorBanner(message: errorMessage) { Task { await reload() } }
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }

                if isLoading && feeds.isEmpty && agrees.isEmpty && !isPullRefreshing {
                    ForEach(0..<5, id: \.self) { _ in
                        MessageSkeletonRow(overlapAvatars: selected == .agreeMe, showsContentText: selected != .agreeMe)
                    }
                }

                if selected == .agreeMe {
                    if agrees.isEmpty && !isLoading {
                        EmptyHint(
                            title: "还没有人赞过你",
                            systemImage: "hand.thumbsup",
                            detail: "发点有意思的帖子试试"
                        )
                        .listRowSeparator(.hidden)
                    }
                    ForEach(Array(groupedAgrees.enumerated()), id: \.offset) { index, group in
                        agreeGroupRow(group)
                            .listRowSeparator(index == groupedAgrees.count - 1 ? .hidden : .visible)
                            .task {
                                if index == groupedAgrees.count - 1 { await loadMore() }
                            }
                    }
                } else {
                    if feeds.isEmpty && !isLoading {
                        EmptyHint(
                            title: selected == .replyMe ? "暂时没有新回复" : "暂时没有提到你的",
                            systemImage: "bubble.left.and.bubble.right",
                            detail: nil
                        )
                        .listRowSeparator(.hidden)
                    }
                    ForEach(Array(feeds.enumerated()), id: \.element.id) { index, item in
                        feedRow(item)
                            .listRowSeparator(index == feeds.count - 1 ? .hidden : .visible)
                            .task {
                                if item.id == feeds.last?.id { await loadMore() }
                            }
                    }
                }

                // The end of the list: a spinner while the next page loads, an
                // error with a retry when a page failed, "没有更多了" when it is
                // done. While more pages are still coming and nothing is loading,
                // the row stays out of the way — the last row's .task loads them.
                if !feeds.isEmpty || !agrees.isEmpty {
                    if isLoading {
                        LoadMoreFooter(isLoading: true)
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    } else if let errorMessage {
                        LoadMoreFooter(errorMessage: errorMessage, retry: { Task { await loadMore() } })
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    } else if !hasMore {
                        LoadMoreFooter()
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(OolongTheme.background)
            .onAppear { selected = mode }
            .task { await reload() }
            // The floating bar only shows on a tab page: report how deep
            // this tab's stack is, so RootView can slide the bar away.
            .onChange(of: path) { _ in router.tabDepths[2] = path.count }
            .onAppear { router.tabDepths[2] = path.count }
            .onChange(of: selected) { _ in Task { await reload() } }
            .refreshable {
                isPullRefreshing = true
                await reload()
                isPullRefreshing = false
            }
            .navigationDestination(isPresented: Binding(get: { selectedThread != nil }, set: { if !$0 { selectedThread = nil } })) {
                if let thread = selectedThread {
                    ThreadDetailView(thread: thread, forumName: thread.forumName)
                }
            }
            .animation(OolongMotion.page, value: selectedThread != nil)
        }
        // Pages slide on upstream's page spring (Motion.page: damping 1, 0.35s),
        // not the system's ease — the push and the pop both follow it.
        .animation(OolongMotion.page, value: path)
        .appFontSize()
    }

    // MARK: - Rows

    /// One reply or mention: the avatar and name with the date underneath, the
    /// body in primary text, and the thread title in a quote card. The whole row
    /// opens the thread. The feed sends no user id, only the name and portrait,
    /// so the avatar cannot open the profile — that tap does not exist here.
    private func feedRow(_ item: FeedResult.Item) -> some View {
        Button {
            selectedThread = placeholderThread(for: item)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    AvatarView(url: TiebaUser.portraitURL(item.portrait), name: item.userName, size: 36, ring: true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.userName)
                            .font(.system(size: 14, weight: .medium))
                            .lineLimit(1)
                        Text(Date(timeIntervalSince1970: TimeInterval(item.time)).relativeDescription)
                            .font(.system(size: 12))
                            .foregroundStyle(OolongTheme.secondaryText)
                    }
                    Spacer()
                }
                Text(item.content)
                    .font(.system(size: 15))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !item.threadTitle.isEmpty {
                    Text(item.threadTitle)
                        .font(.system(size: 14))
                        .foregroundStyle(OolongTheme.secondaryText)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(OolongTheme.inset, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
                }
            }
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
    }

    /// One thread's likes for one day: the people who liked it, overlapping
    /// avatars, "N人赞了你 · 时间", and the thread title as a quote card. A row
    /// whose thread is gone (deleted) shows at half opacity.
    private func agreeGroupRow(_ group: [AgreeMeItem]) -> some View {
        let first = group[0]
        let latest = group.max(by: { $0.time < $1.time }) ?? first
        let thread = first.thread
        return Button {
            if let thread { selectedThread = thread }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    HStack(spacing: -8) {
                        ForEach(Array(group.prefix(3)), id: \.id) { item in
                            AvatarView(url: item.agreeer?.portraitURL, name: item.agreeer?.displayName ?? "?", size: 28, ring: true)
                        }
                    }
                    Text("\(group.count)人赞了你 · \(latest.createdDate.relativeDescription)")
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                }
                if let thread, !thread.title.isEmpty {
                    Text(thread.title)
                        .font(.system(size: 14))
                        .foregroundStyle(OolongTheme.secondaryText)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(OolongTheme.inset, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
                }
            }
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
        .disabled(thread == nil)
        .opacity(thread == nil ? 0.55 : 1)
    }

    /// A stand-in for the thread the message names, enough to open the detail
    /// page: the detail loads the thread itself on arrival and replaces this.
    private func placeholderThread(for item: FeedResult.Item) -> ThreadSummary {
        ThreadSummary(
            id: item.threadId,
            title: item.threadTitle,
            replyNum: 0,
            viewNum: 0,
            agreeNum: 0,
            commentNum: 0,
            createTime: item.time,
            isTop: false,
            isGood: false,
            author: nil,
            abstracts: [],
            forumId: item.forumId,
            forumName: item.forumName
        )
    }

    private func reload() async {
        guard !isLoading else { return }
        page = 0
        hasMore = true
        feeds = []
        agrees = []
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let next = page + 1
            switch selected {
            case .replyMe:
                let result = try await FormAPI.shared.replyMe(page: next)
                let fresh = result.items.filter { item in !feeds.contains { $0.id == item.id } }
                feeds.append(contentsOf: fresh)
                hasMore = result.hasMore && !fresh.isEmpty
                page = next
            case .atMe:
                let result = try await FormAPI.shared.atMe(page: next)
                let fresh = result.items.filter { item in !feeds.contains { $0.id == item.id } }
                feeds.append(contentsOf: fresh)
                hasMore = result.hasMore && !fresh.isEmpty
                page = next
            case .agreeMe:
                // The cursor is a thread id, but an item can arrive without a thread (a deleted
                // one, for instance). Falling back to 0 would re-fetch from the start and duplicate
                // the list, so take the last item that actually has one, and drop any overlap.
                let last = agrees.reversed().compactMap { $0.thread?.id }.first ?? 0
                let result = try await ProtobufAPI.shared.agreeMe(after: last)
                let fresh = result.items.filter { item in !agrees.contains { $0.id == item.id } }
                agrees.append(contentsOf: fresh)
                hasMore = result.hasMore && !fresh.isEmpty
                page = next
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
