import SwiftUI

/// The threads opened on this device, newest first — the iOS side of the Android app's
/// ThreadHistory. Tapping one opens it again; swiping deletes it.
struct ThreadHistoryView: View {
    @State private var entries: [ThreadHistoryEntry] = ThreadHistory.load()
    @State private var confirmClear = false

    var body: some View {
        List {
            if entries.isEmpty {
                EmptyHint(
                    title: "还没有浏览记录",
                    systemImage: "clock",
                    detail: "打开过的帖子会出现在这里"
                )
                .listRowSeparator(.hidden)
                .transition(.opacity)
            }
            ForEach(entries) { entry in
                NavigationLink {
                    ThreadDetailView(thread: entry.threadSummary, forumName: entry.forumName)
                } label: {
                    HStack(spacing: 12) {
                        AvatarView(url: TiebaUser.portraitURL(entry.authorPortrait), name: entry.authorName.isEmpty ? "?" : entry.authorName, size: 40, ring: true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                            HStack(spacing: 8) {
                                ForumChip(name: entry.forumName)
                                if !entry.authorName.isEmpty {
                                    Text(entry.authorName).font(.caption2)
                                }
                                Text(entry.visitedAt.relativeDescription).font(.caption2)
                            }
                            .foregroundStyle(OolongTheme.secondaryText)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .onDelete { offsets in
                for index in offsets { ThreadHistory.remove(entries[index]) }
                entries = ThreadHistory.load()
            }
        }
        .navigationTitle("最近浏览")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !entries.isEmpty {
                ToolbarItem(placement: .confirmationAction) {
                    Button("清空") { confirmClear = true }
                }
            }
        }
        .confirmationDialog("清空浏览记录？", isPresented: $confirmClear) {
            Button("清空", role: .destructive) {
                ThreadHistory.clear()
                withAnimation(OolongMotion.dismiss) { entries = [] }
            }
            Button("取消", role: .cancel) {}
        }

        .modifier(PushDepthReporter())
    }
}
