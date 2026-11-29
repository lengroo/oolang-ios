import Foundation

/// How a response body is encoded.
enum TiebaProtocolKind {
    case protobuf
    case form
}

/// The two network stacks; they send different headers, cookies and common parameters.
enum TiebaStack {
    /// NetWork: sign-in, likes, follows, login, sync and uploads.
    case classic
    /// TbHttpMessageTask: protobuf requests, posting and some form requests.
    case messageTask
    /// Requests the in-app web pages make, such as the search page.
    case webView
}

/// The client identities requests are sent as. The version numbers live only here, exactly as
/// they do in Oolong's core/network/TiebaProfile.kt.
struct TiebaProfile {
    let kind: TiebaProtocolKind
    let stack: TiebaStack
    let baseURL: URL

    static let proto = TiebaProfile(kind: .protobuf, stack: .messageTask, baseURL: URL(string: "https://tiebac.baidu.com/")!)
    static let form = TiebaProfile(kind: .form, stack: .classic, baseURL: URL(string: "https://tiebac.baidu.com/")!)
    static let messageForm = TiebaProfile(kind: .form, stack: .messageTask, baseURL: URL(string: "https://tiebac.baidu.com/")!)
    static let web = TiebaProfile(kind: .form, stack: .webView, baseURL: URL(string: "https://tieba.baidu.com/")!)

    var version: String { "22.10.1.0" }
    var frameworkVersion: String { "4220001" }
    var sdkVersion: String { "3.36.0" }
    var swanGameVersion: String { "2035000" }
    /// The version of the bundled thread page, which protobuf requests name.
    var packageVersion: String { "hybrid-main-pb_1.0.386.1" }
}

/// Constants shared by every request, from Oolong's CommonParams.kt and FrsAds.kt.
enum TiebaConstants {
    static let channel = "1020031h"
    /// The picture formats the client takes, as it spells them.
    static let supportedImages = "jepgwebp"
    /// What Android has returned for the MAC address since Android 6.
    static let macAddress = "02:00:00:00:00:00"
    static let nadCoreVersion = "6.54.5"
    static let frsCallFrom = 3
    static let frsStType = "recom_flist"
    /// "{}", percent-encoded.
    static let frsLogParam = "%7B%7D"
    static let multipartBoundary = "--------7da3d81520810*"
}

/// The net_type codes.
enum TiebaNetworkType {
    static let none = 0
    static let wifi = 1
    static let mobile2G = 2
    static let mobile3G = 3
    static let mobile4G = 4
    static let mobile5G = 5
}
