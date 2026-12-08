import Foundation

/// Searching Tieba for forums, users and posts.
///
/// These are the same pages the search web view loads, asked for as JSON: they answer with `no`
/// and `error` rather than `error_code`, and `fuzzyMatch` comes as a list or as an object keyed
/// by position, so both shapes are read.
final class SearchAPI {
    static let shared = SearchAPI()

    private let base = "https://tieba.baidu.com"

    /// The search page that would have asked for these results; it carries the word itself.
    private func referer(for keyword: String) -> String {
        let word = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        return "\(base)/mo/q/hybrid/search?keyword=\(word)"
    }

    // MARK: - Forums

    func forums(keyword: String) async throws -> [SearchedForum] {
        let word = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        let data = try await get(path: "/mo/q/search/forum?word=\(word)", referer: referer(for: keyword))
        let object = JSONBody.object(data)
        guard JSONBody.int(object["no"]) == 0 else {
            throw TiebaServerError(code: Int32(JSONBody.int(object["no"])), message: JSONBody.string(object["error"]))
        }
        let payload = object["data"] as? [String: Any] ?? [:]
        var forums: [SearchedForum] = []
        if let exact = payload["exactMatch"] as? [String: Any], let forum = parseForum(exact) {
            forums.append(forum)
        }
        for item in matches(payload["fuzzyMatch"]) {
            if let forum = parseForum(item), !forums.contains(where: { $0.id == forum.id }) {
                forums.append(forum)
            }
        }
        return forums
    }

    private func parseForum(_ item: [String: Any]) -> SearchedForum? {
        let id = JSONBody.int64(item["forum_id"])
        let name = JSONBody.string(item["forum_name"])
        guard id != 0 || !name.isEmpty else { return nil }
        return SearchedForum(
            id: id,
            name: name,
            nameShow: JSONBody.string(item["forum_name_show"]),
            avatar: JSONBody.string(item["avatar"]),
            slogan: JSONBody.string(item["slogan"]),
            intro: JSONBody.string(item["intro"]),
            postNum: JSONBody.string(item["post_num"]),
            concernNum: JSONBody.string(item["concern_num"])
        )
    }

    // MARK: - Users

    func users(keyword: String) async throws -> [SearchedUser] {
        let word = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        let data = try await get(path: "/mo/q/search/user?word=\(word)", referer: referer(for: keyword))
        let object = JSONBody.object(data)
        guard JSONBody.int(object["no"]) == 0 else {
            throw TiebaServerError(code: Int32(JSONBody.int(object["no"])), message: JSONBody.string(object["error"]))
        }
        let payload = object["data"] as? [String: Any] ?? [:]
        var users: [SearchedUser] = []
        // Here the exact match arrives as a list, not as one object.
        for item in matches(payload["exactMatch"]) + matches(payload["fuzzyMatch"]) {
            if let user = parseUser(item), !users.contains(where: { $0.id == user.id }) {
                users.append(user)
            }
        }
        return users
    }

    private func parseUser(_ item: [String: Any]) -> SearchedUser? {
        let id = JSONBody.int64(item["id"])
        let name = JSONBody.string(item["name"])
        let show = JSONBody.string(item["show_nickname"])
        guard id != 0 || !show.isEmpty else { return nil }
        return SearchedUser(
            id: id,
            name: name,
            nameShow: show,
            portrait: JSONBody.string(item["portrait"]),
            intro: JSONBody.string(item["intro"])
        )
    }

    // MARK: - Posts

    func threads(keyword: String, page: Int, sort: Int = 5) async throws -> SearchThreadPage {
        let word = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        let path = "/mo/q/search/thread?word=\(word)&pn=\(page)&st=\(sort)&tt=1&ct=1&is_use_zonghe=1&cv=99.9.101"
        let data = try await get(path: path, referer: referer(for: keyword))
        let object = JSONBody.object(data)
        guard JSONBody.int(object["no"]) == 0 else {
            throw TiebaServerError(code: Int32(JSONBody.int(object["no"])), message: JSONBody.string(object["error"]))
        }
        let payload = object["data"] as? [String: Any] ?? [:]
        let list = JSONBody.array(payload["post_list"])
        let threads = list.compactMap(parseThread)
        return SearchThreadPage(
            threads: threads,
            hasMore: JSONBody.int(payload["has_more"]) == 1,
            page: page
        )
    }

    private func parseThread(_ item: [String: Any]) -> SearchedThread? {
        let threadId = JSONBody.int64(item["tid"])
        guard threadId != 0 else { return nil }
        let user = item["user"] as? [String: Any] ?? [:]
        let author = JSONBody.string(user["show_nickname"])
        let name = author.isEmpty ? JSONBody.string(user["user_name"]) : author
        // The response carries the thread's pictures in its media list, the
        // way upstream reads them; a result without them is text only.
        let pictures: [RichContent] = JSONBody.array(item["media"]).compactMap { raw in
            guard let entry = raw as? [String: Any], JSONBody.string(entry["type"]) == "pic" else { return nil }
            let url = [JSONBody.string(entry["big_pic"]), JSONBody.string(entry["small_pic"]), JSONBody.string(entry["water_pic"])].first { !$0.isEmpty } ?? ""
            guard !url.isEmpty else { return nil }
            return RichContent(type: 0, text: "", link: "", src: url, bigSrc: "", width: 0, height: 0)
        }
        return SearchedThread(
            threadId: threadId,
            postId: JSONBody.int64(item["pid"]),
            title: JSONBody.string(item["title"]),
            content: JSONBody.string(item["content"]),
            time: JSONBody.int(item["time"]),
            authorName: name,
            authorPortrait: JSONBody.string(user["portrait"]),
            authorId: JSONBody.int64(user["user_id"]),
            forumId: JSONBody.int64(item["forum_id"]),
            forumName: JSONBody.string(item["forum_name"]),
            replyNum: JSONBody.int(item["post_num"]),
            pictures: pictures
        )
    }

    /// A page of threads in one forum, which is what the forum's own search box asks for.
    ///
    /// @param sort 1 newest first, 2 most relevant
    /// @param onlyThreads leaves replies out of the results
    func threadsInForum(
        keyword: String,
        forumName: String,
        forumId: Int64,
        page: Int,
        sort: Int = 1,
        onlyThreads: Bool = true
    ) async throws -> SearchThreadPage {
        let word = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        let name = forumName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? forumName
        let filter = onlyThreads ? 1 : 2
        let path = "/mo/q/search/thread?word=\(word)&pn=\(page)&st=\(sort)&tt=\(filter)&rn=20&fname=\(name)&ct=2&cv=22.10.1.0"
        let referer = forumReferer(name: name, forumId: forumId)
        let data = try await get(path: path, referer: referer)
        let object = JSONBody.object(data)
        guard JSONBody.int(object["no"]) == 0 else {
            throw TiebaServerError(code: Int32(JSONBody.int(object["no"])), message: JSONBody.string(object["error"]))
        }
        let payload = object["data"] as? [String: Any] ?? [:]
        let threads = JSONBody.array(payload["post_list"]).compactMap(parseThread)
        return SearchThreadPage(
            threads: threads,
            hasMore: JSONBody.int(payload["has_more"]) == 1,
            page: page
        )
    }

    /// The referer the app's forum search page would carry.
    private func forumReferer(name: String, forumId: Int64) -> String {
        let cuid = DeviceIdentityFactory.make().cuid
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        return "\(base)/mo/q/hybrid-usergrow-search/searchGlobal?entryPage=frs&loadingSignal=1"
            + "&forumName=\(name)&forumId=\(forumId)&customfullscreen=1&nonavigationbar=1"
            + "&cuid=\(cuid)&cuid_galaxy2=\(cuid)&cuid_gid=&timestamp=\(stamp)"
            + "&_client_version=22.10.1.0&_client_type=2"
    }

    // MARK: - Transport

    /// The search pages only answer with data when the request looks like the app's web view,
    /// including the referer of the page that would have asked.
    private func get(path: String, referer custom: String? = nil) async throws -> Data {
        guard let url = URL(string: base + path) else {
            throw TiebaClientError.unreadable("搜索地址不对")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue(custom ?? "\(base)/mo/q/hybrid/search", forHTTPHeaderField: "Referer")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        request.setValue("com.baidu.tieba", forHTTPHeaderField: "X-Requested-With")
        request.setValue("same-origin", forHTTPHeaderField: "Sec-Fetch-Site")
        request.setValue("cors", forHTTPHeaderField: "Sec-Fetch-Mode")
        request.setValue("empty", forHTTPHeaderField: "Sec-Fetch-Dest")
        request.setValue("no-cache", forHTTPHeaderField: "Pragma")
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        if let session = SessionStore.shared.session {
            var cookies = ["BDUSS=\(session.bduss)"]
            if let stoken = session.stoken, !stoken.isEmpty { cookies.append("STOKEN=\(stoken)") }
            if let baiduId = session.baiduId, !baiduId.isEmpty { cookies.append("BAIDUID=\(baiduId)") }
            request.setValue(cookies.joined(separator: "; "), forHTTPHeaderField: "Cookie")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw TiebaClientError.badStatus(http.statusCode)
        }
        return data
    }

    /// `fuzzyMatch` arrives either as a list or as an object keyed by position.
    private func matches(_ value: Any?) -> [[String: Any]] {
        if let list = value as? [[String: Any]] { return list }
        if let dict = value as? [String: Any] {
            return dict.values.compactMap { $0 as? [String: Any] }
        }
        return []
    }
}
