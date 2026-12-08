import Foundation
import UIKit

/// Saves a thread for offline reading, the way upstream's OfflineSaveWorker
/// does: page by page, 400ms apart, each page's pictures right after it, four
/// at a time. It runs in the foreground — there is no background-task
/// registration for this yet, so the app has to stay open while it saves.
enum OfflineSaver {
    /// How long the saver waits between pages, so a long thread does not
    /// hammer the server.
    private static let pageDelay: UInt64 = 400_000_000

    /// Saves (or re-saves) the thread. Calls onProgress after each page with
    /// the pages saved so far and the total known. Throws on failure; the
    /// record is left failed, with what was already saved kept.
    static func save(
        thread: ThreadSummary,
        onlyAuthor: Bool,
        onProgress: @escaping @MainActor (Int, Int) -> Void
    ) async throws {
        let store = OfflineStore.shared
        let existing = store.record(for: thread.id)
        // A save that stopped halfway resumes where it left off, unless pictures
        // went missing — their signed URLs expire, so that restarts from page 1 —
        // or the 只看楼主 choice changed, which is a different set of pages.
        var startPage = existing?.pages ?? 0
        if existing?.onlyAuthor != onlyAuthor || (existing?.missingPictures ?? 0) > 0 {
            startPage = 0
        }
        let fresh = startPage == 0
        var page = startPage
        // At least one fetch, even when resuming: the thread may have grown or
        // shrunk since the last save, and only a fresh page says how many
        // pages it has now. When nothing changed that fetch comes back empty
        // and the save ends where it left off.
        var totalPages = max(existing?.totalPages ?? 1, startPage + 1)
        var postCount = fresh ? 0 : (existing?.posts ?? 0)
        var pictureCount = fresh ? 0 : (existing?.pictures ?? 0)
        var missingCount = 0
        var byteCount = fresh ? 0 : (existing?.bytes ?? 0)
        var record = OfflineRecord(
            threadId: thread.id,
            title: thread.title,
            forumId: thread.forumId,
            forumName: thread.forumName,
            authorName: thread.author?.displayName ?? "",
            onlyAuthor: onlyAuthor,
            pages: startPage,
            totalPages: totalPages,
            posts: postCount,
            pictures: pictureCount,
            missingPictures: 0,
            bytes: byteCount,
            savedAt: existing?.savedAt ?? Date(),
            updatedAt: Date(),
            state: .saving
        )
        store.upsert(record)

        do {
            while page < totalPages {
                try Task.checkCancellation()
                page += 1
                let (bytes, decoded) = try await OolongAPI.shared.threadPageBytes(
                    threadId: thread.id,
                    forumId: thread.forumId,
                    page: page,
                    seeLz: onlyAuthor,
                    sortType: 0
                )
                if page == 1, decoded.posts.isEmpty {
                    // A live thread always has at least its first post on page 1,
                    // so an empty first page means the thread is gone. What was
                    // saved stays readable.
                    if existing != nil {
                        record = updated(record, pages: page - 1, totalPages: totalPages, posts: postCount, pictures: pictureCount, missing: missingCount, bytes: byteCount, state: .gone)
                        store.upsert(record)
                        return
                    }
                    throw OfflineSaveError.threadGone
                }
                if page > 1, decoded.posts.isEmpty {
                    // The thread shrank since the last save: this page is past
                    // its end now, so the save ends here. A stale file for this
                    // page, if one is on disk, is past the record's page count
                    // and never read again.
                    totalPages = page - 1
                    page -= 1
                    break
                }
                totalPages = max(1, decoded.page.totalPage)
                if let file = OfflineStore.pageFile(threadId: thread.id, page: page) {
                    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try bytes.write(to: file)
                    byteCount += Int64(bytes.count)
                }
                postCount += decoded.posts.count
                let (saved, missing, size) = await savePictures(of: decoded.posts, thread: thread)
                pictureCount += saved
                missingCount += missing
                byteCount += size
                record = updated(record, pages: page, totalPages: totalPages, posts: postCount, pictures: pictureCount, missing: missingCount, bytes: byteCount, state: .saving)
                store.upsert(record)
                await onProgress(page, totalPages)
                if page < totalPages {
                    try await Task.sleep(nanoseconds: pageDelay)
                }
            }
        } catch {
            record = updated(record, pages: max(0, page - 1), totalPages: totalPages, posts: postCount, pictures: pictureCount, missing: missingCount, bytes: byteCount, state: .failed)
            store.upsert(record)
            throw error
        }
        record = updated(record, pages: page, totalPages: totalPages, posts: postCount, pictures: pictureCount, missing: missingCount, bytes: byteCount, state: .saved)
        store.upsert(record)
    }

    /// Deletes a saved thread: its record, its pages, its pictures.
    static func delete(threadId: Int64) {
        OfflineStore.shared.deleteRecord(threadId: threadId)
        OfflineStore.shared.deleteThreadFiles(threadId: threadId)
    }

    /// Downloads one page's pictures — the posts' pictures, the replies' pictures,
    /// the authors' portraits, and the video covers — four at a time. A picture
    /// already on disk is skipped. Returns how many were saved, how many failed,
    /// and how many bytes the new ones took.
    private static func savePictures(of posts: [PostModel], thread: ThreadSummary) async -> (saved: Int, missing: Int, bytes: Int64) {
        var urls: [URL] = []
        var seen: Set<String> = []
        func add(_ url: URL?) {
            guard let url, seen.insert(url.absoluteString).inserted else { return }
            urls.append(url)
        }
        if let portrait = thread.author?.portraitURL { add(portrait) }
        for post in posts {
            add(post.author?.portraitURL)
            for image in post.images { add(image.imageURL) }
            if let cover = post.video?.thumbnailURL { add(cover) }
            for sub in post.subPosts {
                add(sub.author?.portraitURL)
                for image in sub.images { add(image.imageURL) }
            }
        }
        var saved = 0
        var missing = 0
        var bytes: Int64 = 0
        await withTaskGroup(of: (Bool, Int64).self) { group in
            var running = 0
            var index = 0
            while index < urls.count || running > 0 {
                while running < 4, index < urls.count {
                    let url = urls[index]
                    index += 1
                    running += 1
                    group.addTask {
                        await download(url, threadId: thread.id)
                    }
                }
                if let (ok, size) = await group.next() {
                    running -= 1
                    if ok { saved += 1; bytes += size } else { missing += 1 }
                }
            }
        }
        return (saved, missing, bytes)
    }

    /// Downloads one picture into the thread's pictures folder, writing to a
    /// .part file first so a half download never poses as a picture.
    private static func download(_ url: URL, threadId: Int64) async -> (Bool, Int64) {
        let name = OfflineStore.pictureName(for: url)
        guard let file = OfflineStore.pictureFile(threadId: threadId, name: name) else { return (false, 0) }
        if FileManager.default.fileExists(atPath: file.path) {
            OfflineStore.shared.registerPicture(name: name, threadId: threadId)
            let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int64) ?? 0
            return (true, size)
        }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let part = file.appendingPathExtension("part")
            let (data, _) = try await URLSession.shared.data(from: url)
            guard UIImage(data: data) != nil else { return (false, 0) }
            try data.write(to: part)
            if FileManager.default.fileExists(atPath: file.path) {
                try? FileManager.default.removeItem(at: part)
            } else {
                try FileManager.default.moveItem(at: part, to: file)
            }
            OfflineStore.shared.registerPicture(name: name, threadId: threadId)
            return (true, Int64(data.count))
        } catch {
            return (false, 0)
        }
    }

    private static func updated(
        _ record: OfflineRecord,
        pages: Int,
        totalPages: Int,
        posts: Int,
        pictures: Int,
        missing: Int,
        bytes: Int64,
        state: OfflineState
    ) -> OfflineRecord {
        OfflineRecord(
            threadId: record.threadId,
            title: record.title,
            forumId: record.forumId,
            forumName: record.forumName,
            authorName: record.authorName,
            onlyAuthor: record.onlyAuthor,
            pages: pages,
            totalPages: totalPages,
            posts: posts,
            pictures: pictures,
            missingPictures: missing,
            bytes: bytes,
            savedAt: record.savedAt,
            updatedAt: Date(),
            state: state
        )
    }
}

/// Why a save stopped before anything was saved, or why a saved thread
/// cannot be read back.
enum OfflineSaveError: LocalizedError {
    case threadGone
    case archiveMissing

    var errorDescription: String? {
        switch self {
        case .threadGone: return "这个帖子已经删了"
        case .archiveMissing: return "离线内容找不到了"
        }
    }
}
