import SwiftUI

/// 关注的吧, from c/f/forum/forumGuide, with one-click sign-in from c/c/forum/msign.
struct FollowedForumsView: View {
    @EnvironmentObject private var account: AccountModel
    @State private var forums: [ForumSummary] = []
    @State private var page = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var signing = false
    @State private var signMessage: String?

    var body: some View {
        List {
            if let errorMessage {
                ErrorBanner(message: errorMessage) { Task { await reload() } }
            }
            if let signMessage {
                Text(signMessage).font(.footnote).foregroundStyle(OolongTheme.accent)
            }

            ForEach(forums) { forum in
                NavigationLink {
                    ForumThreadListView(forumName: forum.name)
                } label: {
                    HStack(spacing: 10) {
                        AvatarView(url: forum.avatarURL, name: forum.name, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(forum.name).font(.subheadline.weight(.medium))
                            Text("关注 \(forum.memberNum.abbreviated) · 帖 \(forum.postNum.abbreviated)")
                                .font(.caption2)
                                .foregroundStyle(OolongTheme.secondaryText)
                        }
                    }
                }
                .task {
                    if forum.id == forums.last?.id { await loadMore() }
                }
            }

            if isLoading { LoadingRow() }
        }
        .navigationTitle("关注的吧")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await signAll() }
                } label: {
                    if signing { ProgressView() } else { Text("一键签到") }
                }
                .disabled(signing || forums.isEmpty)
            }
        }
        .refreshable { await reload() }
        .task { await reload() }
    }

    private func reload() async {
        page = 0
        forums = []
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let next = page + 1
            let result = try await FormAPI.shared.followedForums(page: next)
            let fresh = result.forums.filter { forum in !forums.contains { $0.id == forum.id } }
            forums.append(contentsOf: fresh)
            page = next
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func signAll() async {
        signing = true
        defer { signing = false }
        do {
            let ids = forums.prefix(50).map { $0.id }
            let result = try await FormAPI.shared.multiSign(forumIds: Array(ids))
            signMessage = "签到 \(result.signedCount) 个吧"
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
