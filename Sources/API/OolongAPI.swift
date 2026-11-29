import Foundation

/// The endpoints the iOS port uses, mirroring ForumRemoteDataSource.kt, ThreadRemoteDataSource.kt,
/// PostRemoteDataSource.kt and AccountRemoteDataSource.kt in the Android app: the same paths, the
/// same message fields, the same values.
final class OolongAPI {
    static let shared = OolongAPI()

    let client: TiebaClient
    private let params: CommonParams
    private var pageRequests = 0
    private var threadListRequests = 0

    init(client: TiebaClient = TiebaClient()) {
        self.client = client
        self.params = client.params
    }

    // MARK: - Forum page

    /// c/f/frs/page?cmd=301001&format=protobuf — a forum's threads.
    ///
    /// @param sortType 0 reply time, 1 newest, 2 hottest
    /// @param loadType 1 for the first page, 2 for a refresh, 3 for loading more — the client's own
    ///   numbering, as it sends it
    func forumPage(forumName: String, page: Int, sortType: Int = 0, loadType: Int = 1) async throws -> ForumPage {
        pageRequests += 1
        let encodedName = KwEncoder.encode(forumName)
        let device = params.deviceIdentity
        var request = ProtoWriter()
        var data = ProtoWriter()
        // FrsPageRequestData, field numbers as the 22.10 client writes them.
        data.string(1, encodedName)
        data.int32(2, 90)
        data.int32(3, 30)
        data.int32(8, 1)
        data.int32(11, Int32(device.screenWidth))
        data.int32(12, Int32(device.screenHeight))
        data.double(13, device.screenDensity)
        data.int32(14, 2)
        data.int32(15, Int32(page))
        data.string(16, TiebaConstants.frsStType)
        data.int32(17, 0)
        data.int32(18, 0)
        data.int32(19, 0)
        data.int32(23, 0)
        data.int32(27, 0)
        data.message(39, params.commonRequest(.proto))
        data.string(40, "")
        data.int32(44, 0)
        data.string(45, "")
        data.int32(47, Int32(sortType))
        data.int64(48, 0)
        data.int32(49, Int32(loadType))
        data.message(50, params.appPos())
        data.message(51, adParam(loadCount: 0, refreshCount: 1))
        data.string(52, "2")
        data.string(53, "-2")
        data.int32(55, 0)
        data.int32(56, Int32(TiebaConstants.frsCallFrom))
        data.int64(58, 0)
        data.int32(59, 1)
        data.string(60, "")
        data.string(61, "")
        data.string(62, params.frsAdExtParams(preThreads: 0, requestType: page > 1 ? 1 : 0))
        data.int32(63, 0)
        data.message(64, params.appTransmitData())
        data.string(65, "")
        data.int32(66, 0)
        data.string(67, params.frsBearSid())
        data.double(68, 0)
        data.int32(69, Int32(pageRequests))
        data.int64(70, 0)
        data.string(72, "")
        data.int32(73, 0) // is_newfrs: 0 keeps the classic thread_list, which the list decodes
        data.string(74, "")
        data.string(75, "")
        data.string(76, TiebaConstants.frsLogParam)
        data.string(78, "")
        data.int64(80, 0)
        data.string(82, "")
        data.int32(84, 0)
        data.string(86, "")
        data.int32(87, 0)
        data.int32(88, 0)
        data.int32(89, 0)
        data.int32(90, 0)
        data.int32(91, 0)
        data.int32(92, page <= 1 ? 1 : 0)
        request.message(1, data.data)

        let bytes = try await client.postProtobuf(.proto, path: "c/f/frs/page?cmd=301001&format=protobuf", message: request.data, fields: params.stokenField())
        return PbDecode.forumPage(bytes)
    }

    private func adParam(loadCount: Int32, refreshCount: Int32) -> [UInt8] {
        var w = ProtoWriter()
        w.int32(1, loadCount)
        w.int32(2, refreshCount)
        w.string(3, "")
        return w.data
    }

    // MARK: - Thread page

    /// c/f/pb/page?cmd=302001&format=protobuf — a thread's posts.
    ///
    /// @param sortType 0 oldest first, 1 newest first, 2 hottest first
    func threadPage(
        threadId: Int64,
        forumId: Int64,
        page: Int,
        seeLz: Bool = false,
        sortType: Int = 0,
        lastPostId: Int64 = 0,
        onlyAuthor: Bool = false
    ) async throws -> ThreadPage {
        let device = params.deviceIdentity
        var request = ProtoWriter()
        var data = ProtoWriter()
        data.int32(1, 0)
        data.int32(2, 0)
        data.int32(3, 0)
        data.int64(4, threadId)
        data.int32(5, seeLz ? 1 : 0)
        data.int32(6, Int32(sortType))
        data.int64(7, 0)
        data.int32(8, 1)
        data.int32(9, 4)
        data.int32(10, 0)
        data.int32(13, 15)
        data.int32(14, Int32(device.screenWidth))
        data.int32(15, Int32(device.screenHeight))
        data.double(16, device.screenDensity)
        data.int32(17, 2)
        data.int32(18, Int32(page))
        data.int32(20, 0)
        data.int32(21, 0)
        data.int32(23, 0)
        data.message(25, params.commonRequest(.proto))
        data.int32(33, 0)
        data.int32(34, 0)
        data.int32(35, 0)
        data.string(50, "")
        data.string(51, "")
        data.string(52, onlyAuthor ? "1" : "10")
        data.message(53, params.appPos())
        data.int32(54, 0)
        data.int64(56, forumId)
        data.int32(57, 0)
        var ad = ProtoWriter()
        ad.int32(1, 0)
        ad.int32(2, 1)
        ad.int32(4, 1)
        data.message(58, ad.data)
        data.int32(65, 0)
        data.int32(71, 0)
        data.int64(73, 0)
        data.int32(74, 1)
        data.int32(75, 2)
        data.int32(76, 0)
        data.int32(78, 0)
        data.int32(80, 0)
        data.int64(81, lastPostId)
        data.int32(82, 0)
        request.message(1, data.data)

        let bytes = try await client.postProtobuf(.proto, path: "c/f/pb/page?cmd=302001&format=protobuf", message: request.data, fields: params.stokenField())
        return PbDecode.threadPage(bytes)
    }

    /// c/f/pb/floor?cmd=302002&format=protobuf — the replies inside one post.
    func floorPage(
        threadId: Int64,
        postId: Int64,
        forumId: Int64,
        page: Int,
        subPostId: Int64 = 0,
        byTime: Bool = false,
        previewIds: [Int64] = []
    ) async throws -> (posts: [SubPostModel], page: PageInfo) {
        let device = params.deviceIdentity
        var request = ProtoWriter()
        var data = ProtoWriter()
        data.int64(1, threadId)
        data.int64(2, postId)
        data.int64(3, subPostId)
        data.int32(4, Int32(page))
        data.int32(5, Int32(device.screenWidth))
        data.int32(6, Int32(device.screenHeight))
        data.double(7, device.screenDensity)
        data.string(8, "")
        data.message(9, params.commonRequest(.proto))
        data.int32(10, 0)
        data.int64(11, forumId)
        data.int32(15, 0)
        data.int32(19, byTime ? 0 : 2)
        data.string(20, byTime ? "" : previewIds.map { String($0) }.joined(separator: ","))
        request.message(1, data.data)

        let bytes = try await client.postProtobuf(.proto, path: "c/f/pb/floor?cmd=302002&format=protobuf", message: request.data, fields: params.stokenField())
        return PbDecode.floorPage(bytes)
    }

    // MARK: - Posting

    /// c/c/post/add?cmd=309731&format=protobuf — a reply, or a thread's first post.
    ///
    /// The business fields are the ones PostRepository.toRequest sends, and the multipart body
    /// carries the message task form parameters signed with sign only.
    func addPost(
        threadId: Int64,
        forumId: Int64,
        forumName: String,
        content: String,
        replyToPostId: Int64? = nil,
        replyToUserId: Int64? = nil,
        subPostId: Int64? = nil,
        posterName: String = "",
        tbs: String? = nil
    ) async throws -> AddPostResult {
        guard let session = params.session else { throw TiebaClientError.notLoggedIn }
        let postId = replyToPostId.map { String($0) }
        let subId = subPostId.map { String($0) }

        var data = ProtoWriter()
        data.message(1, params.commonRequest(.proto, includeTbs: true))
        data.string(3, "")
        data.string(4, tbs ?? session.tbs ?? "")
        data.string(6, "1")
        data.string(7, "0")
        data.string(8, "0")
        data.string(9, "0")
        data.string(10, "0")
        data.string(18, "1")
        data.string(19, content)
        if let replyToUserId, postId != nil { data.string(20, String(replyToUserId)) }
        data.string(26, String(forumId))
        data.string(28, postId == nil ? "" : "") // v_fid, left empty for a new thread
        data.string(30, forumName)
        data.string(31, "0")
        data.string(45, String(threadId))
        if let postId { data.string(46, postId) }
        data.string(47, "0")
        data.string(48, "0")
        if let postId { data.string(49, postId) }
        if let subId { data.string(50, subId) }
        data.string(51, "0")
        data.string(52, "0")
        data.string(53, "0")
        data.string(55, postId == nil && subId == nil ? "13" : (subId == nil ? "0" : ""))
        data.string(58, posterName)
        data.string(60, "0")
        data.int32(64, 0)
        data.int32(67, 0)
        data.string(16, "12")

        var request = ProtoWriter()
        request.message(1, data.data)

        let fields = FormSignature.signedParams(params.form(.proto), withSig: false)
        let bytes = try await client.postProtobuf(.proto, path: "c/c/post/add?cmd=309731&format=protobuf", message: request.data, fields: fields)
        return PbDecode.addPost(bytes)
    }

    // MARK: - Account

    /// c/u/user/getuserinfo?cmd=303024&format=protobuf — who the session belongs to.
    func userInfo(uid: Int64? = nil) async throws -> TiebaUser? {
        var request = ProtoWriter()
        var data = ProtoWriter()
        data.message(1, params.commonRequest(.proto))
        if let uid { data.int64(2, uid) }
        data.int32(3, Int32(params.deviceIdentity.screenWidth))
        request.message(1, data.data)
        let bytes = try await client.postProtobuf(.proto, path: "c/u/user/getuserinfo?cmd=303024&format=protobuf", message: request.data, fields: params.stokenField())
        return PbDecode.userInfo(bytes)
    }

    /// Signs in with a BDUSS copied out of a browser or another client, which is what a
    /// third-party client can do without the account's password.
    func signIn(bduss: String, stoken: String?) async throws -> TiebaUser {
        let trimmed = bduss.trimmingCharacters(in: .whitespacesAndNewlines)
        SessionStore.shared.save(Session(bduss: trimmed, stoken: stoken, zid: nil, uid: "", userName: "", portrait: "", tbs: nil))
        do {
            guard let user = try await userInfo() else {
                throw TiebaClientError.unreadable("没有返回用户信息")
            }
            let session = Session(
                bduss: trimmed,
                stoken: stoken,
                zid: nil,
                uid: String(user.id),
                userName: user.name,
                portrait: user.portrait,
                tbs: SessionStore.shared.session?.tbs
            )
            SessionStore.shared.save(session)
            return user
        } catch {
            SessionStore.shared.clear()
            throw error
        }
    }
}

/// The forum name goes into kw percent-encoded, as java.net.URLEncoder encodes it: everything but
/// the unreserved characters, with a space as "+".
enum KwEncoder {
    static func encode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: ".-*_")
        return (value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value)
            .replacingOccurrences(of: "%20", with: "+")
    }
}
