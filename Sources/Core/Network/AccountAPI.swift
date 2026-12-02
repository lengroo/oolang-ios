import Foundation

/// Logging in and keeping the session current, as AccountRemoteDataSource.kt does it: the login
/// itself is the Baidu passport web page, and these calls take over from the cookies it leaves.
final class AccountAPI {
    static let shared = AccountAPI()

    private let client: TiebaClient
    private let params: CommonParams

    init(client: TiebaClient = .shared) {
        self.client = client
        self.params = client.params
    }

    /// c/s/login — which account the BDUSS belongs to, and its tbs.
    ///
    /// The business parameters replace any common one of the same name, and BDUSS is left out of
    /// the common set: the credential goes in bdusstoken.
    func login(bduss: String, stoken: String, firstLogin: Bool) async throws -> LoginResult {
        let business: [(String, String)] = [
            ("bdusstoken", bduss + "|"),
            ("stoken", stoken),
            ("first_login", firstLogin ? "1" : "0"),
            ("channel_id", ""),
            ("channel_uid", ""),
            ("send_tb", "0"),
        ]
        let data = try await client.postForm(.form, path: "c/s/login", params: business, omitCommon: ["BDUSS"])
        return LoginResult(json: data)
    }

    /// c/s/initNickname — names a brand new account.
    func initNickname(bduss: String, stoken: String) async throws {
        let business: [(String, String)] = [("BDUSS", bduss), ("stoken", stoken)]
        _ = try await client.postForm(.form, path: "c/s/initNickname", params: business)
    }

    /// c/s/sync — registers the installation and returns the ids the server assigns it.
    func sync() async throws -> SyncResult {
        let device = params.deviceIdentity
        let store = IdentityStore.shared
        let business: [(String, String)] = [
            ("_client_id", store.clientId ?? ""),
            ("push_system_switch", "0"),
            ("last_push_system_switch", "0"),
            ("last_push_system_switch_time", "0"),
            ("running_abi", "64"),
            ("support_abi", "64"),
            ("install_app_time", String(store.firstInstallTime)),
            ("_os_version", device.osVersion),
            ("brand", device.brand),
            ("model", device.model),
            ("board", "iPhone"),
            ("incremental", ""),
            ("_phone_screen", "\(device.screenWidth),\(device.screenHeight)"),
            ("scr_w", String(device.screenWidth)),
            ("scr_h", String(device.screenHeight)),
            ("scr_dip", String(device.screenDensity)),
            ("_msg_status", "1"),
            ("_active", "0"),
            ("_pic_quality", "0"),
            ("package", "com.baidu.tieba"),
            ("versioncode", "369754368"),
            ("signmd5", "225172691"),
            ("md5", "F86F4C238491AB3BEBFA33AC42C1582B"),
        ]
        let data = try await client.postForm(.form, path: "c/s/sync", params: business)
        let result = SyncResult(json: data)
        if let clientId = result.clientId, !clientId.isEmpty { store.clientId = clientId }
        if let sampleId = result.sampleId, !sampleId.isEmpty { store.sampleId = sampleId }
        return result
    }

    /// c/u/user/getuserinfo?cmd=303024&format=protobuf — the account behind the session.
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

    /// The whole sign-in: take the cookies the passport page left, log in, sync, and store it.
    func completeLogin(bduss: String, stoken: String, baiduId: String?, cookie: String) async throws -> Session {
        let result = try await login(bduss: bduss, stoken: stoken, firstLogin: false)
        if let baiduId, !baiduId.isEmpty { IdentityStore.shared.baiduId = baiduId }
        var session = Session(
            bduss: bduss,
            stoken: stoken,
            zid: nil,
            uid: result.uid,
            userName: result.name,
            portrait: result.portrait,
            tbs: result.tbs,
            cookie: cookie,
            baiduId: baiduId
        )
        SessionStore.shared.save(session)
        _ = try? await sync()
        if let fresh = try? await userInfo(uid: session.uidValue) {
            session.userName = fresh.name
            session.portrait = fresh.portrait
            SessionStore.shared.save(session)
        }
        return session
    }
}

/// What c/s/login answered.
struct LoginResult {
    let uid: String
    let name: String
    let portrait: String
    let tbs: String

    init(json data: Data) {
        let object = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        let user = object["user"] as? [String: Any] ?? [:]
        uid = (user["id"] as? String) ?? ""
        name = (user["name"] as? String) ?? ""
        portrait = (user["portrait"] as? String) ?? ""
        let anti = object["anti"] as? [String: Any] ?? [:]
        tbs = (anti["tbs"] as? String) ?? ""
    }
}

/// What c/s/sync answered: the ids the server assigned to this installation.
struct SyncResult {
    let clientId: String?
    let sampleId: String?

    init(json data: Data) {
        let object = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        let client = object["client"] as? [String: Any] ?? [:]
        let wl = object["wl_config"] as? [String: Any] ?? [:]
        clientId = client["client_id"] as? String
        sampleId = wl["sample_id"] as? String
    }
}
