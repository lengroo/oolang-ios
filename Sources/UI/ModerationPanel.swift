import SwiftUI

/// The moderator panel: what a 吧主 or 小吧主 can do to a thread — delete the thread, delete one
/// floor, or look at the reports against it. The Android app keeps these under 吧务; the same three
/// calls are behind them.
struct ModerationPanel: View {
    @ObservedObject private var settings = SettingsStore.shared
    let forumName: String
    let forumId: Int64
    let threadId: Int64
    let posts: [PostModel]
    let onChanged: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var account: AccountModel

    @State private var busy = false
    @State private var notice: String?
    @State private var confirmDeleteThread = false
    @State private var deleteTarget: PostModel?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("吧", value: forumName)
                    LabeledContent("吧号", value: String(forumId))
                    LabeledContent("主题", value: String(threadId))
                    LabeledContent("楼层", value: "\(posts.count) 层")
                } header: {
                    Text("当前帖子")
                }

                Section {
                    Button(role: .destructive) {
                        confirmDeleteThread = true
                    } label: {
                        Label("删除整个主题", systemImage: "trash")
                    }
                    .disabled(busy || !account.isSignedIn)
                } header: {
                    Text("主题")
                } footer: {
                    Text("删除后主题从吧里消失，操作不可撤销。只有吧务账号能删。")
                }

                Section {
                    if posts.isEmpty {
                        Text("还没有楼层的回复，先把帖子刷新一下。")
                            .font(.footnote)
                            .foregroundStyle(OolongTheme.secondaryText)
                    }
                    ForEach(posts.prefix(50)) { post in
                        Button(role: .destructive) {
                            deleteTarget = post
                        } label: {
                            HStack(spacing: 10) {
                                AvatarView(url: post.author?.portraitURL, name: post.author?.displayName ?? "?", size: 28, ring: true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(post.floor) 楼 · \(post.author?.displayName ?? "匿名")")
                                        .font(.subheadline)
                                    Text(post.text)
                                        .font(.caption)
                                        .foregroundStyle(OolongTheme.secondaryText)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "trash")
                            }
                        }
                        .disabled(busy || !account.isSignedIn)
                    }
                } header: {
                    Text("楼层")
                } footer: {
                    Text("删掉一层楼会连带它的楼中楼一起消失。")
                }

                if let notice {
                    Section {
                        Text(notice)
                            .font(.footnote)
                            .foregroundStyle(OolongTheme.emphasis)
                    }
                    .transition(.opacity)
                }
            }
            .animation(OolongMotion.fadeIn, value: notice)
            .animation(OolongMotion.fadeIn, value: busy)
            .navigationTitle("吧务")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                if busy {
                    ToolbarItem(placement: .topBarTrailing) {
                        ProgressView()
                    }
                }
            }
            .confirmationDialog("删除整个主题？", isPresented: $confirmDeleteThread) {
                Button("删除主题", role: .destructive) {
                    Task { await deleteThread() }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("主题和它的所有楼层都会消失。")
            }
            .confirmationDialog(
                deleteTarget.map { "删除 \($0.floor) 楼？" } ?? "",
                isPresented: Binding(get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } })
            ) {
                Button("删除这层", role: .destructive) {
                    if let post = deleteTarget {
                        Task { await deletePost(post) }
                    }
                }
                Button("取消", role: .cancel) { deleteTarget = nil }
            }
        }
    }

    private func deleteThread() async {
        guard let tbs = account.session?.tbs else {
            withAnimation(OolongMotion.fadeIn) { notice = "登录状态缺少 tbs，重新登录一次再试" }
            return
        }
        busy = true
        defer { busy = false }
        do {
            try await FormAPI.shared.deleteThread(threadId: threadId, forumId: forumId, tbs: tbs)
            withAnimation(OolongMotion.fadeIn) { notice = "主题已删除" }
            await onChanged()
        } catch {
            withAnimation(OolongMotion.fadeIn) { notice = error.localizedDescription }
        }
    }

    private func deletePost(_ post: PostModel) async {
        guard let tbs = account.session?.tbs else {
            withAnimation(OolongMotion.fadeIn) { notice = "登录状态缺少 tbs，重新登录一次再试" }
            return
        }
        busy = true
        defer { busy = false }
        deleteTarget = nil
        do {
            try await FormAPI.shared.deletePost(
                threadId: threadId,
                postId: post.id,
                forumId: forumId,
                tbs: tbs
            )
            withAnimation(OolongMotion.fadeIn) { notice = "\(post.floor) 楼已删除" }
            await onChanged()
        } catch {
            withAnimation(OolongMotion.fadeIn) { notice = error.localizedDescription }
        }
    }
}
