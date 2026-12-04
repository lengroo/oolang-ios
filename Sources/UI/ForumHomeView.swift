import SwiftUI

/// The forum tab: search a forum by name, jump back into the ones read lately, and see the forums
/// the account follows as a row of cards — the shape of Oolong's Android home, where the followed
/// forums sit at the top and everything else hangs below.
struct ForumHomeView: View {
    @EnvironmentObject private var account: AccountModel
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var router = Router.shared

    @State private var keyword = ""
    @State private var recents: [String] = ForumRecents.load()
    @State private var followed: [ForumSummary] = []
    @State private var loadingFollowed = false
    @State private var followedError: String?
    @State private var showLogin = false
    @State private var showAllFollowed = false
    @State private var signing = false
    @State private var signMessage: String?
    @State private var path: [String] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                searchSection
                followedSection
                recentsSection
                if !account.isSignedIn {
                    Section {
                        Button {
                            showLogin = true
                        } label: {
                            Label("登录后可以回复、点赞和关注", systemImage: "person.crop.circle")
                        }
                    } footer: {
                        Text("浏览吧和帖子不需要登录。")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("逛吧")
            .navigationDestination(for: String.self) { name in
                ForumThreadListView(forumName: name)
            }
            .sheet(isPresented: $showLogin) {
                WebLoginView().environmentObject(account)
            }
            .sheet(isPresented: $showAllFollowed) {
                NavigationStack {
                    FollowedForumsView()
                        .environmentObject(account)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("关闭") { showAllFollowed = false }
                            }
                        }
                }
            }
            .refreshable {
                await loadFollowed(force: true)
            }
            .task {
                if followed.isEmpty { await loadFollowed(force: false) }
            }
            .onChange(of: account.session?.uid) { _ in
                followed = []
                Task { await loadFollowed(force: true) }
            }
            .onChange(of: router.forumToOpen) { name in
                guard let name else { return }
                router.forumToOpen = nil
                open(name)
            }
        }
    }

    // MARK: - Sections

    private var searchSection: some View {
        Section {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(OolongTheme.secondaryText)
                TextField("输入吧名，例如「孙笑川」「原神」", text: $keyword)
                    .submitLabel(.go)
                    .onSubmit { open(keyword) }
                if !keyword.isEmpty {
                    Button {
                        open(keyword)
                    } label: {
                        Text("进入").font(.footnote.weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(OolongTheme.card)
    }

    @ViewBuilder
    private var followedSection: some View {
        if account.isSignedIn {
            Section {
                if loadingFollowed && followed.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("正在读取关注的吧…")
                            .font(.footnote)
                            .foregroundStyle(OolongTheme.secondaryText)
                    }
                    .padding(.vertical, 6)
                } else if let followedError {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(followedError)
                            .font(.footnote)
                            .foregroundStyle(OolongTheme.secondaryText)
                        Button("重试") { Task { await loadFollowed(force: true) } }
                            .font(.footnote)
                    }
                } else if followed.isEmpty {
                    Text("还没有关注的吧，进吧后点右上角的关注。")
                        .font(.footnote)
                        .foregroundStyle(OolongTheme.secondaryText)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(followed.prefix(20)) { forum in
                                FollowedForumCard(forum: forum) {
                                    open(forum.name)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                        .padding(.horizontal, 2)
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                }

                HStack(spacing: 10) {
                    Button {
                        Task { await signFollowed() }
                    } label: {
                        if signing {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text("签到中…")
                            }
                            .font(.footnote.weight(.semibold))
                        } else {
                            Label("一键签到", systemImage: "checkmark.seal")
                                .font(.footnote.weight(.semibold))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(OolongTheme.accentSoft, in: Capsule())
                    .foregroundStyle(OolongTheme.accentText)
                    .disabled(signing || followed.isEmpty)
                    .opacity(signing || followed.isEmpty ? 0.5 : 1)

                    Button {
                        showAllFollowed = true
                    } label: {
                        Label("全部关注", systemImage: "list.bullet")
                            .font(.footnote.weight(.medium))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(OolongTheme.card, in: Capsule())
                    .foregroundStyle(OolongTheme.secondaryText)
                }
                .buttonStyle(.plain)

                if let signMessage {
                    Text(signMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(OolongTheme.accentText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(OolongTheme.accentSoft, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
                }
            } header: {
                Text("关注的吧")
            } footer: {
                // The footer used to promise a long-press that does not exist
                // anywhere in the app; it now says what the button does.
                Text("点卡片直接进吧，点「全部关注」查看全部。")
            }
        }
    }

    @ViewBuilder
    private var recentsSection: some View {
        if !recents.isEmpty && settings.homePageShowHistoryForum {
            Section("最近逛过") {
                ForEach(recents, id: \.self) { name in
                    NavigationLink(value: name) {
                        HStack(spacing: 10) {
                            MenuIcon(systemName: "bubble.left.and.bubble.right")
                            Text(name).font(.subheadline)
                        }
                    }
                }
                .onDelete { offsets in
                    recents.remove(atOffsets: offsets)
                    ForumRecents.save(recents)
                }
            }
        }
    }

    // MARK: - Work

    private func open(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        recents.removeAll { $0 == trimmed }
        recents.insert(trimmed, at: 0)
        if recents.count > 12 { recents.removeLast(recents.count - 12) }
        ForumRecents.save(recents)
        keyword = ""
        path.append(trimmed)
    }

    private func loadFollowed(force: Bool) async {
        guard account.isSignedIn else {
            followed = []
            return
        }
        if loadingFollowed { return }
        loadingFollowed = true
        followedError = nil
        defer { loadingFollowed = false }
        do {
            var collected: [ForumSummary] = []
            var page = 1
            repeat {
                let result = try await FormAPI.shared.followedForums(page: page, pageSize: 50)
                collected.append(contentsOf: result.forums)
                page += 1
                if !result.hasMore || page > 4 { break }
            } while true
            followed = collected
            if collected.isEmpty {
                followedError = "服务器没有返回关注的吧"
            }
        } catch {
            if followed.isEmpty { followedError = error.localizedDescription }
        }
    }

    private func signFollowed() async {
        signing = true
        signMessage = "正在签到…"
        defer { signing = false }
        do {
            let report = try await SignAll.run { text in
                signMessage = text
            }
            signMessage = report.summary
            await loadFollowed(force: true)
        } catch {
            signMessage = error.localizedDescription
        }
    }
}

/// One followed forum as a card: its avatar, its name and how many people are in it.
struct FollowedForumCard: View {
    let forum: ForumSummary
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(spacing: 7) {
                AvatarView(url: forum.avatarURL, name: forum.name, size: 56, ring: true)

                Text(forum.name)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: 72)

                if forum.isSigned {
                    TagBadge(text: "已签")
                } else if forum.level > 0 {
                    TagBadge(text: "Lv.\(forum.level)", tint: OolongTheme.secondaryText)
                } else {
                    Text(shortCount(forum.memberNum))
                        .font(.caption2)
                        .foregroundStyle(OolongTheme.secondaryText)
                }
            }
            .frame(width: 80)
            .padding(.vertical, 10)
            .background(OolongTheme.card, in: RoundedRectangle(cornerRadius: OolongTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func shortCount(_ value: Int) -> String {
        switch value {
        case 0: return "—"
        case ..<10_000: return "\(value) 人"
        case ..<100_000_000:
            return String(format: "%.1f 万", Double(value) / 10_000)
        default:
            return String(format: "%.1f 亿", Double(value) / 100_000_000)
        }
    }
}

/// The forums read on this device, newest first.
enum ForumRecents {
    private static let key = "recents.forums"

    static func load() -> [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    static func save(_ names: [String]) {
        UserDefaults.standard.set(names, forKey: key)
    }
}
