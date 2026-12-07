import Foundation

/// Reads a saved thread back: its stored pages, merged into one list of floors.
/// The pages were saved in 正序, so sorting and 只看楼主 are redone here on
/// the client — the server did them when the pages were saved. 热门 sort is
/// the server's own ranking and cannot be redone offline, so it falls back
/// to 正序.
enum ArchivedThread {
    /// One page (from 1) of the saved thread, cut back into pages of 15 the way
    /// the detail view pages, or nil when nothing is saved for it.
    static func page(threadId: Int64, page: Int, sortType: Int, onlyAuthor: Bool) -> ThreadPage? {
        guard let record = OfflineStore.shared.record(for: threadId), record.pages > 0 else { return nil }
        var posts: [PostModel] = []
        var seen: Set<Int64> = []
        var thread: ThreadSummary?
        var forum: ForumSummary?
        for number in 1...record.pages {
            guard let file = OfflineStore.pageFile(threadId: threadId, page: number),
                  let data = try? Data(contentsOf: file) else { continue }
            let decoded = PbDecode.threadPage([UInt8](data))
            if thread == nil { thread = decoded.thread }
            if forum == nil { forum = decoded.forum }
            for post in decoded.posts where seen.insert(post.id).inserted {
                posts.append(post)
            }
        }
        guard !posts.isEmpty else { return nil }
        if onlyAuthor, let authorId = thread?.author?.id {
            posts = posts.filter { $0.author?.id == authorId }
        }
        // The floors are numbered, so the order is the floor order either way.
        posts.sort { sortType == 1 ? $0.floor > $1.floor : $0.floor < $1.floor }
        let perPage = 15
        let totalPages = max(1, (posts.count + perPage - 1) / perPage)
        let start = (page - 1) * perPage
        guard start < posts.count else { return nil }
        let slice = Array(posts[start..<min(start + perPage, posts.count)])
        return ThreadPage(
            thread: thread,
            forum: forum,
            posts: slice,
            page: PageInfo(currentPage: page, totalPage: totalPages, hasMore: page < totalPages, totalCount: posts.count)
        )
    }
}
