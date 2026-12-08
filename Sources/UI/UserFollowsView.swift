import SwiftUI

/// A user's follows （关注） and followers （粉丝）, switched at the top; each
/// row opens that user's profile. Upstream: UserFollowsPage.
/// c/u/follow/followList for follows, c/u/fans/page for fans.
struct UserFollowsView: View {
    @ObservedObject private var settings = SettingsStore.shared
    @ObservedObject private var router = Router.shared
    @Environment(\.heroNamespace) private var heroNamespace
    let uid: Int64
    @State private var showingFans: Bool

    @State private var follows: [ListedUser] = []
    @State private var fans: [ListedUser] = []
    @State private var followsPage = 0
    @State private var fansPage = 0
    @State private var followsHasMore = true
    @State private var fansHasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var didLoad = false

    init(uid: Int64, initialFans: Bool) {
        self.uid = uid
        self.showingFans = initialFans
    }

    private var shown: [ListedUser] { showingFans ? fans : follows }
    private var shownHasMore: Bool { showingFans ? fansHasMore : followsHasMore }

    var body: some View {
        VStack(spacing: 0) {
            segmentControl
            List {
                if let errorMessage {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                        .transition(.opacity)
                }
                if shown.isEmpty && !isLoading && errorMessage == nil {
                    EmptyHint(
                        title: showingFans ? "还没有粉丝" : "还没有关注的人",
                        systemImage: showingFans ? "person.2" : "person.badge.plus",
                        detail: showingFans ? "有人关注你就会出现在这里" : "去用户主页点一下关注就会出现在这里"
                    )
                    .listRowSeparator(.hidden)
                    .transition(.opacity)
                }
                ForEach(shown, id: \.id) { user in
                    NavigationLink {
                        UserProfileView(uid: user.id)
                    } label: {
                        HStack(spacing: 12) {
                            AvatarView(url: user.portraitURL, name: user.displayName, size: 40, ring: true)
                                .modifier(PageHeroAvatar(userId: user.id, namespace: heroNamespace, isSource: true, heroUid: router.heroProfileUid))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(user.displayName)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                if !user.intro.isEmpty {
                                    Text(user.intro)
                                        .font(.caption)
                                        .foregroundStyle(OolongTheme.secondaryText)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            if showingFans && user.followed {
                                TagBadge(text: "已关注")
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .task {
                        if user.id == shown.last?.id { await loadMore() }
                    }
                }
                if isLoading { LoadingRow() }
            }
            .listStyle(.plain)
            .animation(OolongMotion.settle, value: showingFans)
            .refreshable { await reload() }
        }
        .navigationTitle(showingFans ? "粉丝" : "关注")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard !didLoad else { return }
            didLoad = true
            await loadMore()
        }
        .onChange(of: showingFans) { _ in
            errorMessage = nil
            if shown.isEmpty { Task { await loadMore() } }
        }

        .modifier(PushDepthReporter())
    }

    // MARK: - Segmented control

    private var segmentControl: some View {
        HStack(spacing: 4) {
            segmentButton(title: "关注", active: !showingFans) { withAnimation(OolongMotion.snap) { showingFans = false } }
            segmentButton(title: "粉丝", active: showingFans) { withAnimation(OolongMotion.snap) { showingFans = true } }
        }
        .padding(4)
        .background(OolongTheme.inset, in: Capsule())
        .animation(OolongMotion.snap, value: showingFans)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func segmentButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(active ? .semibold : .regular))
                .foregroundStyle(active ? OolongTheme.emphasis : OolongTheme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(active ? OolongTheme.emphasisSoft : Color.clear, in: Capsule())
        }
        .buttonStyle(PressButtonStyle(scale: 0.95))
    }

    // MARK: - Loading

    private func reload() async {
        guard !isLoading else { return }
        if showingFans {
            fansPage = 0
            fansHasMore = true
            withAnimation(OolongMotion.fadeOut) { fans = [] }
        } else {
            followsPage = 0
            followsHasMore = true
            withAnimation(OolongMotion.fadeOut) { follows = [] }
        }
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, shownHasMore else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            if showingFans {
                let next = fansPage + 1
                let result = try await FormAPI.shared.fans(uid: uid, page: next)
                let fresh = result.users.filter { user in !fans.contains { $0.id == user.id } }
                withAnimation(OolongMotion.settle) { fans.append(contentsOf: fresh) }
                fansHasMore = result.hasMore && !fresh.isEmpty
                fansPage = next
            } else {
                let next = followsPage + 1
                let result = try await FormAPI.shared.follows(uid: uid, page: next)
                let fresh = result.users.filter { user in !follows.contains { $0.id == user.id } }
                withAnimation(OolongMotion.settle) { follows.append(contentsOf: fresh) }
                followsHasMore = result.hasMore && !fresh.isEmpty
                followsPage = next
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
