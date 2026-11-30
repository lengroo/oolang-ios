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
    @State private var tab: Tab = .recommend
    @State private var threads: [ThreadSummary] = []
    @State private var topics: [HotTopic] = []
    @State private var page = 0
    @State private var pageTag = ""
    @State private var lastRequestUnix: Int64 = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showLogin = false
    @State private var viewerImages: [RichContent] = []
    @State private var showViewer = false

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

                if tab == .topics {
                    ForEach(topics) { topic in
                        HStack(spacing: 10) {
                            PhotoImage(url: topic.pictureURL)
                                .frame(width: 48, height: 48)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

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
                } else {
                    if threads.isEmpty && isLoading { LoadingRow() }
                    ForEach(threads) { thread in
                        NavigationLink {
                            ThreadDetailView(thread: thread, forumName: thread.forumName)
                        } label: {
                            ExploreRow(thread: thread) { _ in
                                viewerImages = thread.previewImages
                                showViewer = true
                            }
                        }
                        .task {
                            if thread.id == threads.last?.id { await loadMore() }
                        }
                    }
                    if !threads.isEmpty && !isLoading {
                        Button("加载更多") { Task { await loadMore() } }
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle("发现")
            .refreshable { await reload() }
            .task { if settings.feedAutoRefresh { await reload() } }
            .onChange(of: tab) { _ in Task { await reload() } }
            .sheet(isPresented: $showLogin) { WebLoginView().environmentObject(account) }
            .fullScreenCover(isPresented: $showViewer) {
                PhotoViewer(images: viewerImages)
            }
        }
    }

    private func reload() async {
        guard !isLoading else { return }
        page = 0
        threads = []
        topics = []
        pageTag = ""
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            switch tab {
            case .recommend:
                let result = try await ProtobufAPI.shared.personalized(refresh: page == 0, page: page + 1)
                let fresh = result.threads.filter { thread in !threads.contains { $0.id == thread.id } }
                threads.append(contentsOf: fresh)
                page += 1
            case .following:
                guard account.isSignedIn else { showLogin = true; return }
                let result = try await ProtobufAPI.shared.userLike(pageTag: pageTag, lastRequestUnix: lastRequestUnix)
                let fresh = result.threads.filter { thread in !threads.contains { $0.id == thread.id } }
                threads.append(contentsOf: fresh)
                pageTag = result.pageTag
                lastRequestUnix = Int64(Date().timeIntervalSince1970)
                page += 1
            case .hot:
                let result = try await ProtobufAPI.shared.hotThreads(tabCode: "all")
                let fresh = result.threads.filter { thread in !threads.contains { $0.id == thread.id } }
                threads.append(contentsOf: fresh)
                page += 1
            case .topics:
                topics = try await ProtobufAPI.shared.topics()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// A row of the explore feeds: forum name, title, preview, counts.
struct ExploreRow: View {
    let thread: ThreadSummary
    var onOpenImage: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                if !thread.forumName.isEmpty {
                    Text(thread.forumName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(OolongTheme.accent)
                }
                if let author = thread.author {
                    Text(author.displayName)
                        .font(.caption2)
                        .foregroundStyle(OolongTheme.secondaryText)
                }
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
            if let image = thread.previewImages.first {
                ContentImageView(
                    content: image,
                    siblings: thread.previewImages,
                    maxWidth: 180,
                    onOpen: onOpenImage
                )
            }
            HStack(spacing: 10) {
                Text(thread.createdDate.relativeDescription)
                Label(thread.replyNum.abbreviated, systemImage: "bubble.right")
                Label(thread.agreeNum.abbreviated, systemImage: "hand.thumbsup")
            }
            .font(.caption2)
            .foregroundStyle(OolongTheme.secondaryText)
        }
        .padding(.vertical, 3)
    }
}
