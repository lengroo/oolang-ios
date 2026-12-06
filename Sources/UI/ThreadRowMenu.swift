import SwiftUI

/// The long-press menu of a thread row, the way upstream's thread menu does it
/// (ThreadPeek.rememberThreadMenu + FeedMenu.shareMenuItems +
/// BlockMenu.blockMenuItems): 收藏 / 分享 / 复制链接, then the server's
/// dislike options — an option with a schema opens its page (upstream's
/// launchUrl; on iOS that is the report page), a plain one tells the server —
/// then 屏蔽 with its choices. One builder feeds both the ⋮ button's Menu and
/// the row's long-press .contextMenu, so the two never drift apart.
///
/// The 屏蔽 submenu has only two of upstream's three choices: the user item
/// is missing on purpose — the iOS block engine is keywords-only (see
/// BlockRules.swift), there is no user condition and no server call to add a
/// user to the blacklist, so blocking a user has nothing to wire to.
struct ThreadRowMenuContent: View {
    let thread: ThreadSummary
    var showDislike: Bool = true
    var onCollect: (() -> Void)? = nil
    var onUnstore: (() -> Void)? = nil
    var onCopyLink: (() -> Void)? = nil
    var onDislikeOption: ((DislikeOption) -> Void)? = nil
    var onDislikeFallback: (() -> Void)? = nil
    var onBlockForum: (() -> Void)? = nil
    var onAskKeywords: (() -> Void)? = nil

    var body: some View {
        if let onCollect {
            Button { onCollect() } label: {
                Label("收藏", systemImage: "bookmark")
            }
        } else if let onUnstore {
            Button { onUnstore() } label: {
                Label("取消收藏", systemImage: "bookmark.slash")
            }
        }
        ShareLink(item: URL(string: "https://tieba.baidu.com/p/\(thread.id)")!) {
            Label("分享", systemImage: "square.and.arrow.up")
        }
        if let onCopyLink {
            Button { onCopyLink() } label: {
                Label("复制链接", systemImage: "link")
            }
        }
        if showDislike, onDislikeOption != nil || onDislikeFallback != nil {
            Divider()
            if !thread.dislikeOptions.isEmpty {
                ForEach(thread.dislikeOptions, id: \.id) { option in
                    if !option.schema.isEmpty, let url = URL(string: option.schema) {
                        Button { UIApplication.shared.open(url) } label: {
                            Label(option.reason, systemImage: "flag")
                        }
                    } else {
                        Button { onDislikeOption?(option) } label: {
                            Label(option.reason, systemImage: "eye.slash")
                        }
                    }
                }
            } else if let onDislikeFallback {
                Button { onDislikeFallback() } label: {
                    Label("不感兴趣", systemImage: "eye.slash")
                }
            }
        }
        if onBlockForum != nil || onAskKeywords != nil {
            Divider()
            Menu {
                if let onBlockForum, !thread.forumName.isEmpty {
                    Button { onBlockForum() } label: {
                        Label("「\(thread.forumName)吧」", systemImage: "bubble.left.and.bubble.right")
                    }
                }
                if let onAskKeywords {
                    Button { onAskKeywords() } label: {
                        Label("关键词…", systemImage: "textformat")
                    }
                }
            } label: {
                Label("屏蔽", systemImage: "nosign")
            }
        }
    }
}

/// Adds a keyword rule from a thread's title, the way upstream's keyword
/// sheet picks words out of the thread: the title is prefilled, the user
/// trims it to the words to block, and 添加 stores it in BlockRuleStore.
struct KeywordBlockSheet: View {
    let initialText: String
    var onAdded: ((String) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var blockRules = BlockRuleStore.shared
    @State private var keywordText: String

    init(initialText: String, onAdded: ((String) -> Void)? = nil) {
        self.initialText = initialText
        self.onAdded = onAdded
        self._keywordText = State(initialValue: initialText)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("输入关键词", text: $keywordText)
                } footer: {
                    Text("屏蔽标题或预览里含有这个词的帖子，在设置 → 屏蔽里管理规则。")
                }
            }
            .navigationTitle("关键词…")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加") {
                        let keyword = keywordText.trimmingCharacters(in: .whitespacesAndNewlines)
                        blockRules.add(keyword: keyword)
                        onAdded?(keyword)
                        dismiss()
                    }
                    .disabled(keywordText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
