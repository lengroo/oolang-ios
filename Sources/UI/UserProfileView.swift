import SwiftUI

/// A user's page: who they are, what they posted, and following them — c/u/user/profile and
/// c/u/feed/userpost.
struct UserProfileView: View {
    @ObservedObject private var settings = SettingsStore.shared
    let uid: Int64

    @EnvironmentObject private var account: AccountModel
    @State private var profile: UserProfile?
    @State private var posts: [UserPostItem] = []
    @State private var page = 0
    @State private var threads = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showLogin = false
    @State private var isFollowing = false
    @State private var isBlocked = false
    @State private var blocking = false
    @State private var likedForums: [ForumSummary] = []
    @State private var likedForumsError = false

    init(uid: Int64) {
        self.uid = uid
    }

    private var isSelf: Bool { account.session?.uidValue == uid }

    var body: some View {
        List {
            if let profile, let user = profile.user {
                Section {
                    HStack(spacing: 14) {
                        AvatarView(url: user.portraitURL, name: user.displayName, size: 72, ring: true)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(user.displayName).font(.title3.weight(.semibold))
                            // The username rides along in the name itself when 同时显示用户名和昵称
                            // is on ("昵称（用户名）"), so the extra line would repeat it.
                            if !user.name.isEmpty, !user.nameShow.isEmpty, user.name != user.nameShow, !SettingsStore.shared.showBothUsernameAndNickname {
                                Text("@\(user.name)").font(.caption).foregroundStyle(OolongTheme.secondaryText)
                            }
                            HStack(spacing: 8) {
                                if user.level > 0 {
                                    TagBadge(text: "Lv.\(user.level)", tint: OolongTheme.secondaryText)
                                }
                                if profile.isFriend {
                                    TagBadge(text: "已关注")
                                } else {
                                    Text("未关注")
                                        .font(.caption2)
                                        .foregroundStyle(OolongTheme.secondaryText)
                                }
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                .transition(OolongMotion.swap)

                if !isSelf {
                    Section {
                        Button {
                            guard account.isSignedIn else { showLogin = true; return }
                            Task { await toggleFollow(user) }
                        } label: {
                            Label(isFollowing || profile.isFriend ? "取消关注" : "关注", systemImage: "person.badge.plus")
                                .contentTransition(.opacity)
                        }
                        .buttonStyle(.bordered)
                        .tint(OolongTheme.accentText)
                        .animation(OolongMotion.snap, value: isFollowing)
                        Button {
                            guard account.isSignedIn else { showLogin = true; return }
                            Task { await toggleBlock() }
                        } label: {
                            Label(isBlocked ? "解除屏蔽" : "屏蔽这个人", systemImage: isBlocked ? "hand.raised.slash" : "hand.raised")
                                .contentTransition(.opacity)
                        }
                        .buttonStyle(.bordered)
                        .animation(OolongMotion.snap, value: isBlocked)
                        .tint(isBlocked ? OolongTheme.accentText : OolongTheme.secondaryText)
                        .disabled(blocking)
                    }
                }

                if likedForums.isEmpty && likedForumsError {
                    Section("关注的吧") {
                        Button("加载失败，点按重试") { Task { await reload() } }
                            .foregroundStyle(OolongTheme.accentText)
                    }
                }
                if !likedForums.isEmpty {
                    Section("关注的吧") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(likedForums) { forum in
                                    NavigationLink {
                                        ForumThreadListView(forumName: forum.name)
                                    } label: {
                                        VStack(spacing: 5) {
                                            AvatarView(url: forum.avatarURL, name: forum.name, size: 48, ring: true)
                                            Text(forum.name)
                                                .font(.caption2.weight(.medium))
                                                .lineLimit(1)
                                                .frame(width: 56)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .listRowInsets(EdgeInsets(top: 4, leading: OolongTheme.padding, bottom: 4, trailing: OolongTheme.padding))
                    }
                    .transition(.opacity)
                }
            }

            if let errorMessage {
                Section {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .transition(.opacity)
                }
            }

            Section {
                Picker("内容", selection: $threads) {
                    Text("主题").tag(true)
                    Text("回复").tag(false)
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 8, leading: OolongTheme.padding, bottom: 8, trailing: OolongTheme.padding))

                if posts.isEmpty && isLoading {
                    LoadingRow()
                } else if posts.isEmpty && errorMessage == nil {
                    EmptyHint(
                        title: "还没有发过帖子",
                        systemImage: "person.crop.circle",
                        detail: nil
                    )
                    .listRowSeparator(.hidden)
                    .transition(.opacity)
                }
                ForEach(posts) { item in
                    NavigationLink {
                        ThreadDetailView(
                            thread: ThreadSummary(
                                id: item.threadId, title: item.title, replyNum: item.replyNum,
                                viewNum: 0, agreeNum: item.agreeNum, commentNum: 0,
                                createTime: item.createTime, isTop: false, isGood: false,
                                author: profile?.user, abstracts: [], forumId: item.forumId,
                                forumName: item.forumName
                            ),
                            forumName: item.forumName
                        )
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.title.isEmpty ? "（无标题）" : item.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(2)
                            Text(item.text)
                                .font(.footnote)
                                .foregroundStyle(OolongTheme.secondaryText)
                                .lineLimit(2)
                            HStack(spacing: 8) {
                                ForumChip(name: item.forumName)
                                Text(item.createdDate.relativeDescription)
                                Spacer()
                                StatLabel(systemName: "bubble.right", text: String(item.replyNum))
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .task {
                        if item.id == posts.last?.id { await loadMore() }
                    }
                }

                if !posts.isEmpty && !isLoading {
                    LoadMoreButton { Task { await loadMore() } }
                }
            }
        }
        .navigationTitle(profile?.user?.displayName ?? "用户")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reload() }
        .task { await reload() }
        .onChange(of: threads) { _ in Task { await reload() } }
        .sheet(isPresented: $showLogin) { WebLoginView().environmentObject(account) }

        .modifier(PushDepthReporter())
    }

    private func reload() async {
        guard !isLoading else { return }
        page = 0
        withAnimation(OolongMotion.fadeOut) { posts = [] }
        isLoading = false
        do {
            let freshProfile = try await ProtobufAPI.shared.userProfile(uid: uid)
            withAnimation(OolongMotion.settle) { profile = freshProfile }
            isFollowing = profile?.isFriend ?? false
            do {
                let freshForums = try await ProtobufAPI.shared.likedForums(uid: uid, page: 1)
                withAnimation(OolongMotion.settle) { likedForums = freshForums }
                likedForumsError = false
            } catch {
                // The list keeps its last good value; the section below offers a retry
                // instead of silently showing nothing.
                likedForumsError = true
            }
            await loadBlockState()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let next = page + 1
            let result = try await ProtobufAPI.shared.userPosts(uid: uid, page: next, threads: threads)
            let fresh = result.items.filter { item in !posts.contains { $0.id == item.id } }
            withAnimation(OolongMotion.settle) { posts.append(contentsOf: fresh) }
            page = next
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Whether this account blocks the person, from c/u/user/getUserBlackInfo.
    private func loadBlockState() async {
        guard account.isSignedIn, uid != 0 else { return }
        guard let info = try? await FormAPI.shared.blackInfo(targetUid: uid) else { return }
        isBlocked = info.follow || info.interact || info.chat
    }

    private func toggleBlock() async {
        guard uid != 0 else { return }
        blocking = true
        defer { blocking = false }
        do {
            let barred = !isBlocked
            try await FormAPI.shared.setBlack(targetUid: uid, follow: barred, interact: barred, chat: barred)
            isBlocked = barred
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func toggleFollow(_ user: TiebaUser) async {
        do {
            if isFollowing {
                try await FormAPI.shared.unfollowUser(portrait: user.portrait)
            } else {
                try await FormAPI.shared.followUser(portrait: user.portrait)
            }
            isFollowing.toggle()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
