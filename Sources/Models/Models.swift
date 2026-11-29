import Foundation

/// A user, from tieba.User.
struct TiebaUser: Identifiable, Hashable {
    let id: Int64
    let name: String
    let nameShow: String
    let portrait: String
    let level: Int

    var displayName: String { nameShow.isEmpty ? name : nameShow }

    static func portraitURL(_ portrait: String) -> URL? {
        if portrait.isEmpty { return nil }
        if portrait.hasPrefix("http") { return URL(string: portrait) }
        return URL(string: "https://himg.bdimg.com/sys/portrait/item/" + portrait)
    }

    var portraitURL: URL? { TiebaUser.portraitURL(portrait) }
}

/// One run of a rich text block, from tieba.PbContent.
struct RichContent: Identifiable, Hashable {
    let id = UUID()
    let type: Int
    let text: String
    let link: String
    let src: String
    let bigSrc: String
    let width: Int
    let height: Int

    /// Types the client renders as an image rather than text.
    var isImage: Bool { type == 3 && !src.isEmpty }
    var imageURL: URL? { let raw = bigSrc.isEmpty ? src : bigSrc; return URL(string: raw) }
}

/// A forum as a list shows it, from LoginForumInfo / SimpleForum.
struct ForumSummary: Identifiable, Hashable {
    let id: Int64
    let name: String
    let avatar: String
    let memberNum: Int
    let postNum: Int

    var avatarURL: URL? { avatar.isEmpty ? nil : URL(string: avatar) }
}

/// A forum's own header, from frsPage.ForumInfo.
struct ForumDetail: Identifiable, Hashable {
    let id: Int64
    let name: String
    let userLevel: Int
    let levelName: String
    let memberNum: Int
    let postNum: Int
    let threadNum: Int
    let avatar: String
    let slogan: String
    let isLike: Bool

    var avatarURL: URL? { avatar.isEmpty ? nil : URL(string: avatar) }
}

/// Which page a list is on, from tieba.Page.
struct PageInfo: Hashable {
    let currentPage: Int
    let totalPage: Int
    let hasMore: Bool
    let totalCount: Int

    static let first = PageInfo(currentPage: 1, totalPage: 1, hasMore: false, totalCount: 0)
}

/// One thread in a forum list, from tieba.ThreadInfo.
struct ThreadSummary: Identifiable, Hashable {
    let id: Int64
    let title: String
    let replyNum: Int
    let viewNum: Int
    let agreeNum: Int
    let commentNum: Int
    let createTime: Int
    let isTop: Bool
    let isGood: Bool
    let author: TiebaUser?
    let abstracts: [RichContent]
    let forumId: Int64
    let forumName: String

    var createdDate: Date { Date(timeIntervalSince1970: TimeInterval(createTime)) }
    /// The thread's preview text: the abstracts' text and pictures, in order.
    var previewText: String {
        abstracts.map { content in
            content.type == 3 ? "[图片]" : content.text
        }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }
    var previewImages: [RichContent] { abstracts.filter { $0.isImage } }
}

/// One reply in a thread, from tieba.Post.
struct PostModel: Identifiable, Hashable {
    let id: Int64
    let floor: Int
    let time: Int
    let contents: [RichContent]
    let author: TiebaUser?
    let subPostNumber: Int
    let subPosts: [SubPostModel]
    let threadId: Int64

    var text: String {
        contents.map { $0.type == 3 ? "" : $0.text }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }
    var images: [RichContent] { contents.filter { $0.isImage } }
    var createdDate: Date { Date(timeIntervalSince1970: TimeInterval(time)) }
    var floorLabel: String { floor > 0 ? "\(floor)楼" : "" }
}

/// One reply inside a post (楼中楼), from tieba.SubPostList.
struct SubPostModel: Identifiable, Hashable {
    let id: Int64
    let floor: Int
    let time: Int
    let contents: [RichContent]
    let author: TiebaUser?

    var text: String {
        contents.map { $0.type == 3 ? "[图片]" : $0.text }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }
    var createdDate: Date { Date(timeIntervalSince1970: TimeInterval(time)) }
}

/// A thread's page: the thread, its posts and where the list is.
struct ThreadPage {
    let thread: ThreadSummary?
    let forum: ForumSummary?
    let posts: [PostModel]
    let page: PageInfo
}

/// A forum's page: its header, the threads and where the list is.
struct ForumPage {
    let forum: ForumDetail?
    let threads: [ThreadSummary]
    let page: PageInfo
}

/// What came back from posting a reply.
struct AddPostResult {
    let postId: Int64
    let threadId: Int64
    let message: String
}
