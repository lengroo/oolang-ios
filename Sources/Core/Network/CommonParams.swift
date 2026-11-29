import Foundation

/// Builds the common parameters and headers every request carries, from the device identity and
/// the signed-in session. Ported from CommonParams.kt; the parameter names, their order and the
/// values are the ones the 22.10 client sends.
final class CommonParams {
    private let device: DeviceIdentity
    private let sessionStore: SessionStore
    private let processStartTime: Int64
    private let eventDay: String
    private let fallbackClientId: String

    init(device: DeviceIdentity = DeviceIdentityFactory.make(), sessionStore: SessionStore = .shared) {
        self.device = device
        self.sessionStore = sessionStore
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        self.processStartTime = now
        self.eventDay = CommonParams.makeEventDay(now)
        self.fallbackClientId = "wappc_\(now)_\(Int.random(in: 0..<1000))"
    }

    var session: Session? { sessionStore.session }
    var networkType: Int { device.networkType }
    var deviceIdentity: DeviceIdentity { device }

    func userAgent(_ profile: TiebaProfile) -> String {
        "\(device.webViewUserAgent) tieba/\(profile.version)"
    }

    /// Year, month and day in local time, concatenated without zero padding (2026111).
    private static func makeEventDay(_ time: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(time) / 1000)
        let calendar = Calendar.current
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        return "\(year)\(month)\(day)"
    }

    /// Headers of the stack the profile uses.
    func headers(_ profile: TiebaProfile) -> [(String, String)] {
        switch profile.stack {
        case .messageTask: return messageTaskHeaders(profile)
        case .classic: return classicHeaders(profile)
        case .webView: return webViewHeaders(profile)
        }
    }

    private func messageTaskHeaders(_ profile: TiebaProfile) -> [(String, String)] {
        let session = sessionStore.session
        var cookie: [String] = []
        if let zid = session?.zid { cookie.append("BAIDUZID=\(zid)") }
        cookie.append("DNARBBT=\(PrivacyEncoding.encode(device.model))")
        cookie.append("CUID=\(device.cuid)")
        cookie.append("ka=open")
        cookie.append("BAIDUCUID=\(PrivacyEncoding.encode(device.cuid))")
        cookie.append("need_cookie_decrypt=1")
        if let baiduId = device.install.baiduId { cookie.append("BAIDUID=\(baiduId)") }

        var headers: [(String, String)] = []
        headers.append(("Cookie", cookie.map { "\($0);" }.joined()))
        headers.append(("cuid", device.cuid))
        headers.append(("c3_aid", device.c3Aid))
        headers.append(("User-Agent", userAgent(profile)))
        headers.append(("Connection", "Keep-Alive"))
        headers.append(("cuid_gid", ""))
        headers.append(("Charset", "UTF-8"))
        headers.append(("cuid_galaxy2", device.cuid))
        headers.append(("Accept-Encoding", "gzip"))
        if let session { headers.append(("client_user_token", session.uid)) }
        if profile.kind == .protobuf { headers.append(("x_bd_data_type", "protobuf")) }
        return headers
    }

    /// Headers of the classic form stack, which sends neither client_type nor Charset.
    private func classicHeaders(_ profile: TiebaProfile) -> [(String, String)] {
        var headers: [(String, String)] = []
        headers.append(("User-Agent", userAgent(profile)))
        headers.append(("cookie", "ka=open;" + (device.install.baiduId.map { "BAIDUID=\($0)" } ?? "")))
        if let session = sessionStore.session { headers.append(("client_user_token", session.uid)) }
        headers.append(("cuid", device.cuid))
        headers.append(("cuid_galaxy2", device.cuid))
        headers.append(("c3_aid", device.c3Aid))
        headers.append(("cuid_gid", ""))
        return headers
    }

    /// Headers the in-app web pages add: the user agent and a cookie with the session and device
    /// identifiers, without any of the app API headers.
    private func webViewHeaders(_ profile: TiebaProfile) -> [(String, String)] {
        let session = sessionStore.session
        var cookie: [String] = []
        if let bduss = session?.bduss { cookie.append("BDUSS=\(bduss)") }
        if let stoken = session?.stoken { cookie.append("STOKEN=\(stoken)") }
        if let baiduId = device.install.baiduId { cookie.append("BAIDUID=\(baiduId)") }
        cookie.append("CUID=\(device.cuid)")
        if let zid = session?.zid { cookie.append("BAIDUZID=\(zid)") }
        cookie.append("BAIDUCUID=\(Data(device.cuid.utf8).base64EncodedString())")
        cookie.append("TBBRAND=\(device.model)")
        cookie.append("DNARBBT=")
        cookie.append("ka=open")
        cookie.append("need_cookie_decrypt=0")
        return [
            ("User-Agent", userAgent(profile)),
            ("cookie", cookie.joined(separator: ";")),
        ]
    }

    /// Common parameters of a form request. Unlike the protobuf common request, the session goes
    /// here rather than in a cookie, and there is no OS version, screen size or user agent.
    func form(_ profile: TiebaProfile, includeTbs: Bool = false) -> [(String, String)] {
        let session = sessionStore.session
        var params: [(String, String)] = []
        if profile.stack == .messageTask {
            params.append(("sdk_ver", profile.sdkVersion))
            params.append(("framework_ver", profile.frameworkVersion))
            params.append(("naws_game_ver", profile.swanGameVersion))
            params.append(("extra", ""))
            params.append(("device_score", String(device.deviceScore)))
            params.append(("personalized_rec_switch", "1"))
        }
        params.append(("_client_type", "2"))
        params.append(("_client_version", profile.version))
        params.append(("_client_id", device.install.clientId ?? fallbackClientId))
        params.append(("from", TiebaConstants.channel))
        params.append(("net_type", String(device.networkType)))
        params.append(("cuid", device.cuid))
        params.append(("cuid_galaxy2", device.cuid))
        params.append(("c3_aid", device.c3Aid))
        params.append(("cuid_gid", ""))
        params.append(("active_timestamp", String(device.install.activeTimestamp)))
        params.append(("first_install_time", String(device.install.firstInstallTime)))
        params.append(("last_update_time", String(device.install.lastUpdateTime)))
        params.append(("event_day", eventDay))
        params.append(("cmode", "1"))
        params.append(("is_teenager", "0"))
        params.append(("start_type", "1"))
        params.append(("start_scheme", ""))
        params.append(("os_version", device.osVersion))
        params.append(("iemi", PrivacyEncoding.encode(device.imei)))
        params.append(("cam", ""))
        params.append(("di_diordna", PrivacyEncoding.encode(device.androidId)))
        params.append(("ledom", PrivacyEncoding.encode(device.model)))
        params.append(("diao", device.oaid))
        params.append(("dnarb", PrivacyEncoding.encode(device.brand)))
        params.append(("need_decrypt", "1"))
        params.append(("need_cam_decrypt", "1"))
        params.append(("ad_context", ""))
        params.append(("timestamp", String(Int64(Date().timeIntervalSince1970 * 1000))))
        if let baiduId = device.install.baiduId { params.append(("baiduid", baiduId)) }
        if let sampleId = device.install.sampleId { params.append(("sample_id", sampleId)) }
        if let session {
            params.append(("BDUSS", session.bduss))
            if let stoken = session.stoken { params.append(("stoken", stoken)) }
            if let zid = session.zid { params.append(("z_id", zid)) }
            if includeTbs, let tbs = session.tbs { params.append(("tbs", tbs)) }
        }
        return params
    }

    /// The common field of a protobuf request, as CommonRequest.
    func commonRequest(_ profile: TiebaProfile, includeTbs: Bool = false) -> [UInt8] {
        let session = sessionStore.session
        let install = device.install
        var w = ProtoWriter()
        if let bduss = session?.bduss { w.string(10, bduss) }
        w.int32(1, 2)
        w.string(2, profile.version)
        w.int64(8, Int64(Date().timeIntervalSince1970 * 1000))
        w.int64(49, install.activeTimestamp)
        w.string(90, "")
        w.string(29, "")
        w.string(35, device.c3Aid)
        w.string(66, "")
        w.int32(55, 1)
        w.string(7, device.cuid)
        w.string(32, device.cuid)
        w.string(33, "")
        w.string(70, String(device.deviceScore))
        w.string(68, PrivacyEncoding.encode(device.androidId))
        w.string(74, device.oaid)
        w.string(76, PrivacyEncoding.encode(device.brand))
        w.string(53, eventDay)
        w.string(61, "")
        w.int64(50, install.firstInstallTime)
        w.string(43, profile.frameworkVersion)
        w.string(6, TiebaConstants.channel)
        w.string(64, PrivacyEncoding.encode(device.imei))
        w.int32(41, 0)
        w.int64(51, install.lastUpdateTime)
        w.string(73, PrivacyEncoding.encode(device.model))
        w.string(28, "3.0.0")
        w.string(44, profile.swanGameVersion)
        w.int32(82, 1)
        w.int32(81, 1)
        w.int32(12, Int32(device.networkType))
        w.string(75, PrivacyEncoding.encode(device.osVersion))
        w.string(88, profile.packageVersion)
        w.int32(63, 1)
        w.string(24, "1.0.3")
        w.int32(40, 0)
        if let sampleId = install.sampleId { w.string(36, sampleId) }
        w.double(39, device.screenDensity)
        w.int32(38, Int32(device.screenHeight))
        w.int32(37, Int32(device.screenWidth))
        w.string(42, profile.sdkVersion)
        w.string(56, "")
        w.int32(57, 1)
        if let stoken = session?.stoken { w.string(30, stoken) }
        w.string(87, TiebaConstants.supportedImages)
        if includeTbs, let tbs = session?.tbs { w.string(11, tbs) }
        w.string(62, userAgent(profile))
        if let zid = session?.zid { w.string(31, zid) }
        return w.data
    }

    /// The app_pos field of page requests: no location, connected to an access point.
    func appPos() -> [UInt8] {
        var w = ProtoWriter()
        w.string(1, TiebaConstants.macAddress)
        w.bool(2, true)
        w.string(3, "BD09LL")
        w.int64(6, 0)
        w.string(7, "")
        return w.data
    }

    /// The app_transmit_data of the forum page: the SIM's operator and the time zone.
    func appTransmitData() -> [UInt8] {
        var w = ProtoWriter()
        w.int32(6, Int32(device.carrier))
        w.string(4, "")
        w.string(15, device.timeZone)
        w.string(3, "")
        return w.data
    }

    /// The ad_ext_params of frs/page; the advert state the official client sends with no adverts.
    func frsAdExtParams(preThreads: Int, requestType: Int) -> String {
        "{\"pre_ad_thread_count\":\(preThreads),\"iadex\":\"\",\"req_type\":\(requestType),\"floor_info\":\"\",\"nad_core_version\":\"\(TiebaConstants.nadCoreVersion)\"}"
    }

    func frsBearSid() -> String {
        device.networkType == TiebaNetworkType.wifi ? "6051009916-1474920995" : "6051009917-328151198"
    }

    /// The stoken form field protobuf requests carry next to the message, when logged in.
    func stokenField() -> [(String, String)] {
        sessionStore.session?.stoken.map { [("stoken", $0)] } ?? []
    }
}
