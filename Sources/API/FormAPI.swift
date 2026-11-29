import Foundation

/// Every form-stack endpoint the Android app uses, ported one method at a time from the
/// corresponding RemoteDataSource: the same parameters, the same sign/sig choice, the same
/// literal "null" values where upstream sends them.
final class FormAPI {
    static let shared = FormAPI()

    private let client: TiebaClient
    private let params: CommonParams

    init(client: TiebaClient = .shared) {
        self.client = client
        self.params = client.params
    }

    private var uid: String { params.session?.uid ?? "" }

    private func requireSession() throws -> Session {
        guard let session = params.session else { throw TiebaClientError.notLoggedIn }
        return session
    }

    // MARK: - 签到 c/c/forum/sign, c/c/forum/msign, c/f/forum/getforumlist

    /// Signs in to one forum. sig is on, as upstream sends it.
    func signForum(forumId: Int64, forumName: String, tbs: String? = nil) async throws -> SignResult {
        var business: [(String, String)] = [
            ("fid", String(forumId)),
            ("kw", forumName),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        let data = try await client.postForm(.form, path: "c/c/forum/sign", params: business, includeTbs: tbs == nil, withSig: true)
        return SignResult(json: data)
    }

    /// One-click sign-in for up to 50 forums; authsid is always the literal "null".
    func multiSign(forumIds: [Int64], tbs: String? = nil) async throws -> MultiSignResult {
        let session = try requireSession()
        guard forumIds.count <= 50 else { throw TiebaClientError.unreadable("一次最多 50 个吧") }
        var business: [(String, String)] = [
            ("user_id", session.uid),
            ("forum_ids", forumIds.map { String($0) }.joined(separator: ",")),
            ("authsid", "null"),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        let data = try await client.postForm(.form, path: "c/c/forum/msign", params: business, includeTbs: tbs == nil, withSig: true)
        return MultiSignResult(json: data)
    }

    /// The limits of one-click sign-in for the account.
    func signForumList() async throws -> SignForumListResult {
        let session = try requireSession()
        let data = try await client.postForm(.form, path: "c/f/forum/getforumlist", params: [("user_id", session.uid)])
        return SignForumListResult(json: data)
    }

    // MARK: - 关注吧 c/c/forum/like, c/c/forum/unfavolike, c/f/forum/forumGuide

    /// Follows a forum. Sent with sig; st_type and authsid are the literal "null".
    func likeForum(forumId: Int64, forumName: String, hasHead: Bool, tbs: String? = nil) async throws {
        let session = try requireSession()
        var business: [(String, String)] = [
            ("kw", forumName),
            ("fid", String(forumId)),
            ("forum_name", forumName),
            ("pagefrom", "FRS"),
            ("st_type", "null"),
            ("user_name", session.userName),
            ("user_id", session.uid),
            ("has_head", hasHead ? "1" : "0"),
            ("authsid", "null"),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        _ = try await client.postForm(.form, path: "c/c/forum/like", params: business, includeTbs: tbs == nil, withSig: true)
    }

    /// Unfollows a forum. Unlike following, this goes without sig.
    func unlikeForum(forumId: Int64, forumName: String, tbs: String? = nil) async throws {
        var business: [(String, String)] = [
            ("fid", String(forumId)),
            ("kw", forumName),
            ("favo_type", "1"),
            ("st_type", "from_frs"),
            ("authsid", "null"),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        _ = try await client.postForm(.form, path: "c/c/forum/unfavolike", params: business, includeTbs: tbs == nil)
    }

    /// A page (from 1) of the forums the account follows.
    func followedForums(page: Int, pageSize: Int = 50) async throws -> FollowedForumsResult {
        let business: [(String, String)] = [
            ("page_no", String(page)),
            ("res_num", String(pageSize)),
            ("sort_type", "3"),
            ("call_from", "3"),
            ("top_forum_num", "0"),
        ]
        let data = try await client.postForm(.form, path: "c/f/forum/forumGuide", params: business, includeTbs: true)
        return FollowedForumsResult(json: data)
    }

    // MARK: - 顶/踩 c/c/agree/opAgree

    /// What an agree applies to; the object type the server expects differs per kind.
    enum AgreeTarget {
        /// The thread itself, identified by its first floor.
        case thread(threadId: Int64, firstPostId: Int64)
        case post(threadId: Int64, postId: Int64)
        case subPost(threadId: Int64, subPostId: Int64)

        var threadId: Int64 {
            switch self {
            case .thread(let id, _), .post(let id, _), .subPost(let id, _): return id
            }
        }

        var objectType: String {
            switch self {
            case .thread: return "3"
            case .post: return "1"
            case .subPost: return "2"
            }
        }

        var objectId: Int64 {
            switch self {
            case .thread(_, let firstPostId): return firstPostId
            case .post(_, let postId): return postId
            case .subPost(_, let subPostId): return subPostId
            }
        }
    }

    /// Agrees, disagrees, or takes it back. Always sent with sig and tbs.
    func opAgree(target: AgreeTarget, forumId: Int64?, undo: Bool = false, disagree: Bool = false) async throws -> AgreeResult {
        var business: [(String, String)] = [
            ("thread_id", String(target.threadId)),
            ("post_id", String(target.objectId)),
            ("op_type", undo ? "1" : "0"),
            ("obj_type", target.objectType),
            ("agree_type", disagree ? "5" : "2"),
        ]
        if let forumId { business.append(("forum_id", String(forumId))) }
        let data = try await client.postForm(.form, path: "c/c/agree/opAgree", params: business, includeTbs: true, withSig: true)
        return AgreeResult(json: data)
    }

    // MARK: - 收藏 c/c/post/addstore, c/c/post/rmstore, c/f/post/threadstore

    /// Adds the thread to the store, marked read up to postId.
    func addStore(threadId: Int64, postId: Int64) async throws {
        let json = "[{\"pid\":\"" + String(postId) + "\",\"status\":1,\"tid\":\"" + String(threadId) + "\"}]"
        _ = try await client.postForm(.form, path: "c/c/post/addstore", params: [("data", json)])
    }

    /// Removes the thread from the store; without a forum the store page sends fid as "null".
    func removeStore(threadId: Int64, forumId: Int64?, tbs: String? = nil) async throws {
        let session = try requireSession()
        var business: [(String, String)] = [
            ("tid", String(threadId)),
            ("fid", forumId.map { String($0) } ?? "null"),
            ("user_id", session.uid),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        _ = try await client.postForm(.form, path: "c/c/post/rmstore", params: business, includeTbs: tbs == nil)
    }

    /// A page of the account's stored threads.
    func threadStore(page: Int) async throws -> ThreadStoreResult {
        let session = try requireSession()
        let business: [(String, String)] = [
            ("user_id", session.uid),
            ("pn", String(page)),
            ("rn", "20"),
        ]
        let data = try await client.postForm(.form, path: "c/f/post/threadstore", params: business)
        return ThreadStoreResult(json: data)
    }

    // MARK: - 关注用户 c/c/user/follow, c/c/user/unfollow

    func followUser(portrait: String, tbs: String? = nil) async throws {
        var business: [(String, String)] = [
            ("portrait", portrait),
            ("authsid", "null"),
            ("from_type", "2"),
            ("in_live", "0"),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        _ = try await client.postForm(.form, path: "c/c/user/follow", params: business, includeTbs: tbs == nil, withSig: true)
    }

    func unfollowUser(portrait: String, tbs: String? = nil) async throws {
        var business: [(String, String)] = [
            ("portrait", portrait),
            ("authsid", "null"),
            ("from_type", "2"),
            ("in_live", "0"),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        _ = try await client.postForm(.form, path: "c/c/user/unfollow", params: business, includeTbs: tbs == nil)
    }

    // MARK: - 黑名单 c/u/user/getUserBlackInfo, c/c/user/setUserBlack

    func blackInfo(targetUid: Int64) async throws -> BlackInfo {
        let data = try await client.postForm(.form, path: "c/u/user/getUserBlackInfo", params: [("black_uid", String(targetUid))])
        return BlackInfo(json: data)
    }

    func setBlack(targetUid: Int64, follow: Bool, interact: Bool, chat: Bool) async throws {
        func flag(_ barred: Bool) -> Int { barred ? 1 : 0 }
        let perms = "{\"follow\":" + String(flag(follow)) + ",\"interact\":" + String(flag(interact)) + ",\"chat\":" + String(flag(chat)) + "}"
        let business: [(String, String)] = [
            ("black_uid", String(targetUid)),
            ("perm_list", perms),
        ]
        _ = try await client.postForm(.form, path: "c/c/user/setUserBlack", params: business, includeTbs: true)
    }

    // MARK: - 改资料 c/c/profile/modify

    func modifyProfile(nickName: String, sex: Int, intro: String, birthdayShown: Bool, birthdayTime: Int64) async throws {
        let business: [(String, String)] = [
            ("birthday_show_status", birthdayShown ? "1" : "0"),
            ("birthday_time", String(birthdayTime)),
            ("intro", intro),
            ("sex", String(sex)),
            ("nick_name", nickName),
            ("need_keep_nickname_flag", "0"),
        ]
        _ = try await client.postForm(.form, path: "c/c/profile/modify", params: business)
    }

    // MARK: - 吧务 c/c/bawu/delpost, c/c/bawu/delthread, c/f/ueg/checkjubao

    func deletePost(threadId: Int64, postId: Int64, forumId: Int64, tbs: String? = nil) async throws {
        var business: [(String, String)] = [
            ("tid", String(threadId)),
            ("pid", String(postId)),
            ("fid", String(forumId)),
            ("is_floor", "1"),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        _ = try await client.postForm(.form, path: "c/c/bawu/delpost", params: business, includeTbs: tbs == nil)
    }

    func deleteThread(threadId: Int64, forumId: Int64, tbs: String? = nil) async throws {
        var business: [(String, String)] = [
            ("tid", String(threadId)),
            ("fid", String(forumId)),
        ]
        if let tbs { business.append(("tbs", tbs)) }
        _ = try await client.postForm(.form, path: "c/c/bawu/delthread", params: business, includeTbs: tbs == nil)
    }

    /// Asks whether the post may be reported, and with which reasons.
    func checkReport(postId: Int64) async throws -> ReportCheckResult {
        let data = try await client.postForm(.form, path: "c/f/ueg/checkjubao", params: [("post_id", String(postId))])
        return ReportCheckResult(json: data)
    }

    // MARK: - 消息 c/s/msg, c/u/feed/replyme, c/u/feed/atme

    /// Unread counts; the request carries no parameters of its own.
    func reminder() async throws -> ReminderResult {
        let data = try await client.postForm(.messageForm, path: "c/s/msg", params: [])
        return ReminderResult(json: data)
    }

    func replyMe(page: Int) async throws -> FeedResult {
        try await feed(path: "c/u/feed/replyme", page: page)
    }

    func atMe(page: Int) async throws -> FeedResult {
        try await feed(path: "c/u/feed/atme", page: page)
    }

    private func feed(path: String, page: Int) async throws -> FeedResult {
        let device = params.deviceIdentity
        let business: [(String, String)] = [
            ("pn", String(page)),
            ("uid", uid),
            ("time", "0"),
            ("tid", "0"),
            ("is_first", "0"),
            ("call_from", ""),
            ("scr_dip", String(device.screenDensity)),
            ("scr_h", String(device.screenHeight)),
            ("scr_w", String(device.screenWidth)),
        ]
        let data = try await client.postForm(.messageForm, path: path, params: business)
        return FeedResult(json: data)
    }

    // MARK: - 网页栈的签名查询

    /// Signed query of a data request an in-app web page sends.
    func signedWebQuery(_ extra: [(String, String)], subapp: String = "client_fe") -> [(String, String)] {
        let all = params.form(.web, includeTbs: true) + extra + [("subapp_type", subapp)]
        return FormSignature.signedParams(all, withSig: false)
    }
}
