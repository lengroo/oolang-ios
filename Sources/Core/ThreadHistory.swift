import Foundation

/// One thread the user opened, remembered the way the Android app's ThreadHistory does —
/// the thread, the forum it is in, who wrote it, and when it was last opened.
/// Stored in UserDefaults as JSON, newest first, at most 50 entries.
struct ThreadHistoryEntry: Codable, Identifiable, Hashable {
    let threadId: Int64
    let title: String
    let forumId: Int64
    let forumName: String
    let authorId: Int64
    let authorName: String
    let authorPortrait: String
    let createTime: Int
    let visitedAt: Date

    var id: Int64 { threadId }

    /// Enough of the thread to open it again from the history list.
    var threadSummary: ThreadSummary {
        ThreadSummary(
            id: threadId, title: title, replyNum: 0, viewNum: 0, agreeNum: 0, commentNum: 0,
            createTime: createTime, isTop: false, isGood: false,
            author: authorId == 0 ? nil : TiebaUser(id: authorId, name: authorName, nameShow: authorName, portrait: authorPortrait, level: 0),
            abstracts: [], forumId: forumId, forumName: forumName
        )
    }
}

/// The browsing history of threads, on this device only.
enum ThreadHistory {
    private static let key = "history.threads"
    private static let limit = 50

    static func load() -> [ThreadHistoryEntry] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let entries = try? JSONDecoder().decode([ThreadHistoryEntry].self, from: data) else { return [] }
        return entries
    }

    /// Remembers a visit, moving the thread to the top when it was already there.
    static func record(thread: ThreadSummary, forumName: String) {
        guard thread.id != 0, !thread.title.isEmpty else { return }
        guard SettingsStore.shared.recordThreadHistory else { return }
        // Incognito mode (the mask switch) records nothing while it is on.
        guard !SettingsStore.shared.incognito else { return }
        var entries = load().filter { $0.threadId != thread.id }
        let author = thread.author
        entries.insert(ThreadHistoryEntry(
            threadId: thread.id,
            title: thread.title,
            forumId: thread.forumId,
            forumName: forumName.isEmpty ? thread.forumName : forumName,
            authorId: author?.id ?? 0,
            authorName: author?.displayName ?? "",
            authorPortrait: author?.portrait ?? "",
            createTime: thread.createTime,
            visitedAt: Date()
        ), at: 0)
        save(Array(entries.prefix(limit)))
    }

    static func remove(_ entry: ThreadHistoryEntry) {
        save(load().filter { $0.threadId != entry.threadId })
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    private static func save(_ entries: [ThreadHistoryEntry]) {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
