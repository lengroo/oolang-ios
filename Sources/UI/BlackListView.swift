import SwiftUI

/// The users the account barred, from c/u/user/userBlackPage.
/// Each row can lift the bar, which clears all three of follow, interact and chat.
struct BlackListView: View {
    @State private var users: [BlackedUser] = []
    @State private var page = 0
    @State private var hasMore = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var unblocking: Int64?

    var body: some View {
        List {
            if let errorMessage {
                Section {
                    ErrorBanner(message: errorMessage) { Task { await reload() } }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .transition(.opacity)
                }
            }
            if users.isEmpty && isLoading {
                LoadingRow()
            } else if users.isEmpty && errorMessage == nil {
                EmptyHint(
                    title: "没有拉黑的人",
                    systemImage: "person.slash",
                    detail: "在别人的主页点「屏蔽这个人」，就会出现在这里"
                )
                .listRowSeparator(.hidden)
                .transition(.opacity)
            }
            ForEach(users) { user in
                HStack(spacing: 12) {
                    AvatarView(url: user.portrait.isEmpty ? nil : URL(string: user.portrait), name: user.name, size: 44, ring: true)
                    Text(user.name).font(.subheadline.weight(.semibold))
                    Spacer()
                    if unblocking == user.id {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("取消拉黑") { Task { await unblock(user) } }
                            .font(.footnote.weight(.medium))
                            .buttonStyle(.bordered)
                            .tint(OolongTheme.secondaryText)
                    }
                }
                .padding(.vertical, 2)
            }
            if hasMore && !isLoading {
                LoadMoreButton { Task { await loadMore() } }
            }
        }
        .navigationTitle("拉黑的用户")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reload() }
        .task { await reload() }

        .modifier(PushDepthReporter())
    }

    private func reload() async {
        page = 0
        withAnimation(OolongMotion.fadeOut) { users = [] }
        hasMore = false
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let next = page + 1
            let result = try await FormAPI.shared.blackList(page: next)
            let fresh = result.users.filter { user in !users.contains { $0.id == user.id } }
            withAnimation(OolongMotion.settle) { users.append(contentsOf: fresh) }
            hasMore = result.hasMore && !fresh.isEmpty
            page = next
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func unblock(_ user: BlackedUser) async {
        unblocking = user.id
        defer { unblocking = nil }
        do {
            try await FormAPI.shared.setBlack(targetUid: user.id, follow: false, interact: false, chat: false)
            withAnimation(OolongMotion.dismiss) { users.removeAll { $0.id == user.id } }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
