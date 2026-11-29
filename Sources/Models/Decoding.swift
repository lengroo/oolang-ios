import Foundation

/// Decodes the protobuf responses Oolong's network module decodes with Wire. Field numbers come
/// straight from core/network/src/main/proto; unknown fields are skipped.
enum PbDecode {
    // MARK: - Users

    static func user(_ bytes: [UInt8]) -> TiebaUser? {
        var reader = ProtoReader(bytes)
        var id: Int64 = 0
        var name = ""
        var nameShow = ""
        var portrait = ""
        var level = 0
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (2, .varint): id = reader.readInt64()
            case (3, .lengthDelimited): name = reader.readString()
            case (4, .lengthDelimited): nameShow = reader.readString()
            case (5, .lengthDelimited): portrait = reader.readString()
            case (23, .varint): level = Int(reader.readInt32())
            default: reader.skip(tag.wire)
            }
        }
        if id == 0 && name.isEmpty { return nil }
        return TiebaUser(id: id, name: name, nameShow: nameShow, portrait: portrait, level: level)
    }

    // MARK: - Content

    static func contents(_ reader: inout ProtoReader, of tag: (field: Int, wire: WireType), field: Int) -> [RichContent] {
        guard tag.field == field, tag.wire == .lengthDelimited else { return [] }
        return [richContent(reader.readBytes())]
    }

    static func richContent(_ bytes: [UInt8]) -> RichContent {
        var reader = ProtoReader(bytes)
        var type = 0
        var text = ""
        var link = ""
        var src = ""
        var bigSrc = ""
        var width = 0
        var height = 0
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (1, .varint): type = Int(reader.readInt32())
            case (2, .lengthDelimited): text = reader.readString()
            case (3, .lengthDelimited): link = reader.readString()
            case (4, .lengthDelimited): src = reader.readString()
            case (6, .lengthDelimited): bigSrc = reader.readString()
            case (18, .varint): width = Int(reader.readUInt32())
            case (19, .varint): height = Int(reader.readUInt32())
            default: reader.skip(tag.wire)
            }
        }
        return RichContent(type: type, text: text, link: link, src: src, bigSrc: bigSrc, width: width, height: height)
    }

    /// tieba.Abstract, the thread list's preview runs.
    static func abstract(_ bytes: [UInt8]) -> RichContent {
        var reader = ProtoReader(bytes)
        var type = 0
        var text = ""
        var link = ""
        var src = ""
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (1, .varint): type = Int(reader.readInt32())
            case (2, .lengthDelimited): text = reader.readString()
            case (3, .lengthDelimited): link = reader.readString()
            case (4, .lengthDelimited): src = reader.readString()
            default: reader.skip(tag.wire)
            }
        }
        return RichContent(type: type, text: text, link: link, src: src, bigSrc: "", width: 0, height: 0)
    }

    /// tieba.VideoInfo: videoUrl 2, videoDuration 3, videoWidth 4, videoHeight 5,
    /// thumbnailUrl 6, thumbnailWidth 7, thumbnailHeight 8.
    static func video(_ bytes: [UInt8]) -> TiebaVideo {
        var reader = ProtoReader(bytes)
        var url = ""
        var duration = 0
        var width = 0
        var height = 0
        var thumbnail = ""
        var thumbnailWidth = 0
        var thumbnailHeight = 0
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (2, .lengthDelimited): url = reader.readString()
            case (3, .varint): duration = Int(reader.readUInt32())
            case (4, .varint): width = Int(reader.readUInt32())
            case (5, .varint): height = Int(reader.readUInt32())
            case (6, .lengthDelimited): thumbnail = reader.readString()
            case (7, .varint): thumbnailWidth = Int(reader.readUInt32())
            case (8, .varint): thumbnailHeight = Int(reader.readUInt32())
            default: reader.skip(tag.wire)
            }
        }
        return TiebaVideo(
            url: url, duration: duration, width: width, height: height,
            thumbnail: thumbnail, thumbnailWidth: thumbnailWidth, thumbnailHeight: thumbnailHeight
        )
    }

    // MARK: - Page

    static func page(_ bytes: [UInt8]) -> PageInfo {
        var reader = ProtoReader(bytes)
        var hasMore = false
        var currentPage = 0
        var totalPage = 0
        var totalCount = 0
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (3, .varint): currentPage = Int(reader.readInt32())
            case (4, .varint): totalCount = Int(reader.readInt32())
            case (5, .varint): totalPage = Int(reader.readInt32())
            case (6, .varint): hasMore = reader.readInt32() != 0
            default: reader.skip(tag.wire)
            }
        }
        return PageInfo(currentPage: currentPage, totalPage: totalPage, hasMore: hasMore, totalCount: totalCount)
    }

    // MARK: - Forums

    static func simpleForum(_ bytes: [UInt8]) -> ForumSummary {
        var reader = ProtoReader(bytes)
        var id: Int64 = 0
        var name = ""
        var avatar = ""
        var memberNum = 0
        var postNum = 0
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (1, .varint): id = reader.readInt64()
            case (2, .lengthDelimited): name = reader.readString()
            case (4, .lengthDelimited): avatar = reader.readString()
            case (12, .varint): memberNum = Int(reader.readInt32())
            case (13, .varint): postNum = Int(reader.readInt32())
            default: reader.skip(tag.wire)
            }
        }
        return ForumSummary(id: id, name: name, avatar: avatar, memberNum: memberNum, postNum: postNum)
    }

    static func forumDetail(_ bytes: [UInt8]) -> ForumDetail {
        var reader = ProtoReader(bytes)
        var id: Int64 = 0
        var name = ""
        var userLevel = 0
        var levelName = ""
        var memberNum = 0
        var postNum = 0
        var threadNum = 0
        var avatar = ""
        var slogan = ""
        var isLike = false
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (1, .varint): id = reader.readInt64()
            case (2, .lengthDelimited): name = reader.readString()
            case (6, .varint): isLike = reader.readInt32() != 0
            case (7, .varint): userLevel = Int(reader.readInt32())
            case (8, .lengthDelimited): levelName = reader.readString()
            case (9, .varint): memberNum = Int(reader.readInt32())
            case (10, .varint): threadNum = Int(reader.readInt32())
            case (11, .varint): postNum = Int(reader.readInt32())
            case (24, .lengthDelimited): avatar = reader.readString()
            case (25, .lengthDelimited): slogan = reader.readString()
            default: reader.skip(tag.wire)
            }
        }
        return ForumDetail(
            id: id, name: name, userLevel: userLevel, levelName: levelName,
            memberNum: memberNum, postNum: postNum, threadNum: threadNum,
            avatar: avatar, slogan: slogan, isLike: isLike
        )
    }

    // MARK: - Threads

    static func thread(_ bytes: [UInt8]) -> ThreadSummary {
        var reader = ProtoReader(bytes)
        var id: Int64 = 0
        var title = ""
        var replyNum = 0
        var viewNum = 0
        var agreeNum = 0
        var commentNum = 0
        var createTime = 0
        var isTop = false
        var isGood = false
        var author: TiebaUser?
        var abstracts: [RichContent] = []
        var forumId: Int64 = 0
        var forumName = ""
        var video: TiebaVideo?
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (1, .varint): id = reader.readInt64()
            case (3, .lengthDelimited): title = reader.readString()
            case (4, .varint): replyNum = Int(reader.readInt32())
            case (5, .varint): viewNum = Int(reader.readInt32())
            case (9, .varint): isTop = reader.readInt32() != 0
            case (10, .varint): isGood = reader.readInt32() != 0
            case (18, .lengthDelimited): author = user(reader.readBytes())
            case (20, .varint): commentNum = Int(reader.readInt32())
            case (21, .lengthDelimited): abstracts.append(abstract(reader.readBytes()))
            case (27, .varint): forumId = reader.readInt64()
            case (28, .lengthDelimited): forumName = reader.readString()
            case (45, .varint): createTime = Int(reader.readInt32())
            case (124, .varint): agreeNum = Int(reader.readInt32())
            case (79, .lengthDelimited): video = self.video(reader.readBytes())
            default: reader.skip(tag.wire)
            }
        }
        return ThreadSummary(
            id: id, title: title, replyNum: replyNum, viewNum: viewNum, agreeNum: agreeNum,
            commentNum: commentNum, createTime: createTime, isTop: isTop, isGood: isGood,
            author: author, abstracts: abstracts, forumId: forumId, forumName: forumName,
            video: video
        )
    }

    // MARK: - Posts

    static func subPost(_ bytes: [UInt8]) -> SubPostModel {
        var reader = ProtoReader(bytes)
        var id: UInt64 = 0
        var contents: [RichContent] = []
        var time = 0
        var floor = 0
        var author: TiebaUser?
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (1, .varint): id = reader.readUInt64()
            case (2, .lengthDelimited): contents.append(richContent(reader.readBytes()))
            case (3, .varint): time = Int(reader.readUInt32())
            case (6, .varint): floor = Int(reader.readUInt32())
            case (7, .lengthDelimited): author = user(reader.readBytes())
            default: reader.skip(tag.wire)
            }
        }
        return SubPostModel(id: Int64(bitPattern: id), floor: floor, time: time, contents: contents, author: author)
    }

    /// tieba.SubPost: the few replies shown under one post.
    static func subPosts(_ bytes: [UInt8]) -> [SubPostModel] {
        var reader = ProtoReader(bytes)
        var out: [SubPostModel] = []
        while let tag = reader.nextTag() {
            if tag.field == 2, tag.wire == .lengthDelimited {
                out.append(subPost(reader.readBytes()))
            } else {
                reader.skip(tag.wire)
            }
        }
        return out
    }

    static func post(_ bytes: [UInt8]) -> PostModel {
        var reader = ProtoReader(bytes)
        var id: UInt64 = 0
        var floor = 0
        var time = 0
        var contents: [RichContent] = []
        var subPostNumber = 0
        var subs: [SubPostModel] = []
        var author: TiebaUser?
        var threadId: Int64 = 0
        var video: TiebaVideo?
        while let tag = reader.nextTag() {
            switch (tag.field, tag.wire) {
            case (1, .varint): id = reader.readUInt64()
            case (3, .varint): floor = Int(reader.readUInt32())
            case (4, .varint): time = Int(reader.readUInt32())
            case (5, .lengthDelimited): contents.append(richContent(reader.readBytes()))
            case (13, .varint): subPostNumber = Int(reader.readUInt32())
            case (15, .lengthDelimited): subs = subPosts(reader.readBytes())
            case (23, .lengthDelimited): author = user(reader.readBytes())
            case (46, .varint): threadId = reader.readInt64()
            case (29, .lengthDelimited): video = self.video(reader.readBytes())
            default: reader.skip(tag.wire)
            }
        }
        return PostModel(
            id: Int64(bitPattern: id), floor: floor, time: time, contents: contents,
            author: author, subPostNumber: subPostNumber, subPosts: subs, threadId: threadId,
            video: video
        )
    }

    // MARK: - Responses

    /// FrsPageResponse: error = 1, data = 2 (user 1, forum 2, page 4, thread_list 7).
    static func forumPage(_ bytes: [UInt8]) -> ForumPage {
        var reader = ProtoReader(bytes)
        var forum: ForumDetail?
        var threads: [ThreadSummary] = []
        var page = PageInfo.first
        while let tag = reader.nextTag() {
            if tag.field == 2, tag.wire == .lengthDelimited {
                let data = reader.readBytes()
                var inner = ProtoReader(data)
                while let nested = inner.nextTag() {
                    switch (nested.field, nested.wire) {
                    case (2, .lengthDelimited): forum = forumDetail(inner.readBytes())
                    case (4, .lengthDelimited): page = self.page(inner.readBytes())
                    case (7, .lengthDelimited): threads.append(thread(inner.readBytes()))
                    default: inner.skip(nested.wire)
                    }
                }
            } else {
                reader.skip(tag.wire)
            }
        }
        return ForumPage(forum: forum, threads: threads, page: page)
    }

    /// ThreadListResponse: data 1 thread_list, and the same thread shape as frs/page.
    static func threadList(_ bytes: [UInt8]) -> (threads: [ThreadSummary], page: PageInfo) {
        var reader = ProtoReader(bytes)
        var threads: [ThreadSummary] = []
        while let tag = reader.nextTag() {
            if tag.field == 2, tag.wire == .lengthDelimited {
                var inner = ProtoReader(reader.readBytes())
                while let nested = inner.nextTag() {
                    if nested.field == 1, nested.wire == .lengthDelimited {
                        threads.append(thread(inner.readBytes()))
                    } else {
                        inner.skip(nested.wire)
                    }
                }
            } else {
                reader.skip(tag.wire)
            }
        }
        return (threads, .first)
    }

    /// PbPageResponse: data 3 page, 6 post_list, 8 thread, 2 forum.
    static func threadPage(_ bytes: [UInt8]) -> ThreadPage {
        var reader = ProtoReader(bytes)
        var thread: ThreadSummary?
        var forum: ForumSummary?
        var posts: [PostModel] = []
        var page = PageInfo.first
        while let tag = reader.nextTag() {
            if tag.field == 2, tag.wire == .lengthDelimited {
                var inner = ProtoReader(reader.readBytes())
                while let nested = inner.nextTag() {
                    switch (nested.field, nested.wire) {
                    case (2, .lengthDelimited): forum = simpleForum(inner.readBytes())
                    case (3, .lengthDelimited): page = self.page(inner.readBytes())
                    case (6, .lengthDelimited): posts.append(post(inner.readBytes()))
                    case (8, .lengthDelimited): thread = self.thread(inner.readBytes())
                    default: inner.skip(nested.wire)
                    }
                }
            } else {
                reader.skip(tag.wire)
            }
        }
        return ThreadPage(thread: thread, forum: forum, posts: posts, page: page)
    }

    /// PbFloorResponseData: page 1, subpost_list 4.
    static func floorPage(_ bytes: [UInt8]) -> (posts: [SubPostModel], page: PageInfo) {
        var reader = ProtoReader(bytes)
        var posts: [SubPostModel] = []
        var page = PageInfo.first
        while let tag = reader.nextTag() {
            if tag.field == 2, tag.wire == .lengthDelimited {
                var inner = ProtoReader(reader.readBytes())
                while let nested = inner.nextTag() {
                    switch (nested.field, nested.wire) {
                    case (1, .lengthDelimited): page = self.page(inner.readBytes())
                    case (4, .lengthDelimited): posts.append(subPost(inner.readBytes()))
                    default: inner.skip(nested.wire)
                    }
                }
            } else {
                reader.skip(tag.wire)
            }
        }
        return (posts, page)
    }

    /// AddPostResponseData: tid 2, pid 3, msg 5.
    static func addPost(_ bytes: [UInt8]) -> AddPostResult {
        var reader = ProtoReader(bytes)
        var tid: Int64 = 0
        var pid: Int64 = 0
        var message = ""
        while let tag = reader.nextTag() {
            if tag.field == 2, tag.wire == .lengthDelimited {
                var inner = ProtoReader(reader.readBytes())
                while let nested = inner.nextTag() {
                    switch (nested.field, nested.wire) {
                    case (2, .lengthDelimited): tid = Int64(inner.readString()) ?? 0
                    case (3, .lengthDelimited): pid = Int64(inner.readString()) ?? 0
                    case (5, .lengthDelimited): message = inner.readString()
                    default: inner.skip(nested.wire)
                    }
                }
            } else {
                reader.skip(tag.wire)
            }
        }
        return AddPostResult(postId: pid, threadId: tid, message: message)
    }

    /// GetUserInfoResponseData: user = 1.
    static func userInfo(_ bytes: [UInt8]) -> TiebaUser? {
        var reader = ProtoReader(bytes)
        var result: TiebaUser?
        while let tag = reader.nextTag() {
            if tag.field == 2, tag.wire == .lengthDelimited {
                var inner = ProtoReader(reader.readBytes())
                while let nested = inner.nextTag() {
                    if nested.field == 1, nested.wire == .lengthDelimited {
                        result = user(inner.readBytes())
                    } else {
                        inner.skip(nested.wire)
                    }
                }
            } else {
                reader.skip(tag.wire)
            }
        }
        return result
    }
}
