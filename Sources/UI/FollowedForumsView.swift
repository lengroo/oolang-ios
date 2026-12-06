import SwiftUI

/// 关注的吧, from c/f/forum/forumGuide, with one-click sign-in from c/c/forum/msign.
struct FollowedForumsView: View {
    @ObservedObject private var settings = SettingsStore.shared
    @EnvironmentObject private var account: AccountModel
    @State private var forums: [ForumSummary] = []
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var signing = false
    @State private var signMessage: String?

    var body: some View {
        List {
            if let errorMessage {
                ErrorBanner(message: errorMessage) { Task { await reload() } }
                    .transition(.opacity)
            }
            if let signMessage {
                Text(signMessage)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(OolongTheme.emphasis)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(OolongTheme.emphasisSoft, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
                    .transition(.opacity)
                    .contentTransition(.opacity)
            }

            if forums.isEmpty && !isLoading && errorMessage == nil {
                EmptyHint(
                    title: "还没有关注的吧",
                    systemImage: "star",
                    detail: "去吧里点一下关注就会出现在这里"
                )
                .listRowSeparator(.hidden)
                .transition(.opacity)
            }
            ForEach(forums) { forum in
                NavigationLink {
                    ForumThreadListView(forumName: forum.name)
                } label: {
                    HStack(spacing: 12) {
                        AvatarView(url: forum.avatarURL, name: forum.name, size: 40, ring: true)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(forum.name).font(.subheadline.weight(.semibold))
                                if forum.level > 0 {
                                    TagBadge(text: "Lv.\(forum.level)", tint: OolongTheme.secondaryText)
                                }
                            }
                            HStack(spacing: 8) {
                                if forum.isSigned {
                                    TagBadge(text: "已签")
                                } else {
                                    Text("未签")
                                        .font(.caption2)
                                        .foregroundStyle(OolongTheme.secondaryText)
                                }
                                if forum.memberNum > 0 {
                                    Text("\(forum.memberNum.abbreviated) 人")
                                        .font(.caption2)
                                        .foregroundStyle(OolongTheme.secondaryText)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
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
                .animation(OolongMotion.fadeIn, value: signing)
                .disabled(signing || forums.isEmpty)
            }
        }
        .refreshable { await reload() }
        .task { await reload() }

        .modifier(PushDepthReporter())
    }

    private func reload() async {
        guard !isLoading else { return }
        page = 0
        hasMore = true
        withAnimation(OolongMotion.fadeOut) { forums = [] }
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let next = page + 1
            let result = try await FormAPI.shared.followedForums(page: next)
            let fresh = result.forums.filter { forum in !forums.contains { $0.id == forum.id } }
            withAnimation(OolongMotion.settle) { forums.append(contentsOf: fresh) }
            hasMore = result.hasMore && !fresh.isEmpty
            page = next
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func signAll() async {
        signing = true
        withAnimation(OolongMotion.fadeIn) { signMessage = "正在签到…" }
        defer { signing = false }
        do {
            let report = try await SignAll.run()
            withAnimation(OolongMotion.settle) { signMessage = report.summary }
            await reload()
        } catch {
            withAnimation(OolongMotion.fadeOut) { signMessage = nil }
            errorMessage = error.localizedDescription
        }
    }
}
