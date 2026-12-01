import SwiftUI

/// 回复我的 / @我的 / 赞我的, from c/u/feed/replyme, atme and agreeme.
struct MessageView: View {
    enum Mode: String, CaseIterable {
        case replyMe = "回复我的"
        case atMe = "@我的"
        case agreeMe = "赞我的"
    }

    var mode: Mode = .replyMe

    @State private var selected: Mode = .replyMe
    @State private var feeds: [FeedResult.Item] = []
    @State private var agrees: [AgreeMeItem] = []
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?

    init(mode: Mode = .replyMe) {
        self.mode = mode
    }

    var body: some View {
        List {
            Section {
                Picker("类型", selection: $selected) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 8, leading: OolongTheme.padding, bottom: 8, trailing: OolongTheme.padding))
            }

            if let errorMessage {
                Section {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

            if isLoading && feeds.isEmpty && agrees.isEmpty {
                LoadingRow()
            }

            if selected == .agreeMe && agrees.isEmpty && !isLoading {
                EmptyHint(
                    title: "还没有人赞过你",
                    systemImage: "hand.thumbsup",
                    detail: "发点有意思的帖子试试"
                )
                .listRowSeparator(.hidden)
            }
            if selected == .agreeMe {
                ForEach(agrees) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            AvatarView(url: item.agreeer?.portraitURL, name: item.agreeer?.displayName ?? "?", size: 32, ring: true)
                            Text(item.agreeer?.displayName ?? "有人")
                                .font(.footnote.weight(.semibold))
                            Text("赞了你").font(.caption).foregroundStyle(OolongTheme.secondaryText)
                            Spacer()
                            Text(item.createdDate.relativeDescription)
                                .font(.caption2)
                                .foregroundStyle(OolongTheme.secondaryText)
                        }
                        if let thread = item.thread {
                            Text(thread.title)
                                .font(.subheadline)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(OolongTheme.card, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
                        }
                    }
                    .padding(.vertical, 4)
                }
            } else {
                if feeds.isEmpty && !isLoading {
                    EmptyHint(
                        title: "暂时没有新回复",
                        systemImage: "bubble.left.and.bubble.right",
                        detail: nil
                    )
                    .listRowSeparator(.hidden)
                }
                ForEach(feeds, id: \.id) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            AvatarView(url: TiebaUser.portraitURL(item.portrait), name: item.userName, size: 32, ring: true)
                            Text(item.userName).font(.footnote.weight(.semibold))
                            Spacer()
                            Text(Date(timeIntervalSince1970: TimeInterval(item.time)).relativeDescription)
                                .font(.caption2)
                                .foregroundStyle(OolongTheme.secondaryText)
                        }
                        Text(item.threadTitle).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(item.content)
                            .font(.footnote)
                            .foregroundStyle(OolongTheme.secondaryText)
                            .lineLimit(3)
                        if !item.forumName.isEmpty {
                            ForumChip(name: item.forumName)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            if hasMore && !isLoading && !(feeds.isEmpty && agrees.isEmpty) {
                LoadMoreButton { Task { await loadMore() } }
            }
        }
        .navigationTitle(mode.rawValue)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { selected = mode }
        .task { await reload() }
        .onChange(of: selected) { _ in Task { await reload() } }
        .refreshable { await reload() }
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
