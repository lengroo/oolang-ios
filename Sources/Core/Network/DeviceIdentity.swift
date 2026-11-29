import Foundation
import UIKit
import Network

/// Identifiers and properties of this device, as sent in common parameters.
///
/// Values must stay the same across requests and app updates: when they change, the server sees
/// the logged-in account move to a new device, which can trigger verification. Ported from
/// identity/DeviceIdentity.kt and identity/InstallIdentity.kt.
struct DeviceIdentity {
    struct Install {
        var clientId: String?
        var sampleId: String?
        var baiduId: String?
        var activeTimestamp: Int64
        var firstInstallTime: Int64
        var lastUpdateTime: Int64
    }

    let androidId: String
    let cuid: String
    let c3Aid: String
    let imei: String
    let oaid: String
    let model: String
    let brand: String
    let osVersion: String
    let screenWidth: Int
    let screenHeight: Int
    let screenDensity: Double
    let networkType: Int
    let carrier: Int
    let timeZone: String
    let deviceScore: Double
    let webViewUserAgent: String
    let install: Install
}

/// Reads and persists the values that must not change, in the app's defaults.
final class IdentityStore {
    static let shared = IdentityStore()

    private let defaults = UserDefaults.standard
    private let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")

    private func persisted(_ key: String, _ make: () -> String) -> String {
        let storageKey = "identity.\(key)"
        if let existing = defaults.string(forKey: storageKey), !existing.isEmpty {
            return existing
        }
        let made = make()
        defaults.set(made, forKey: storageKey)
        return made
    }

    private func hex(_ count: Int) -> String {
        var out = ""
        for _ in 0..<count {
            out.append(String(format: "%x", Int.random(in: 0...15)))
        }
        return out
    }

    private func base32(_ count: Int) -> String {
        var out = ""
        for _ in 0..<count {
            out.append(letters[Int.random(in: 0..<letters.count)])
        }
        return out
    }

    /// Settings.Secure.ANDROID_ID as is (16 hex digits).
    var androidId: String { persisted("androidId") { self.hex(16) } }

    /// cuid, also sent as cuid_galaxy2: 32 hex digits, "|V", 8 base32 characters.
    var cuid: String {
        persisted("cuid") { self.hex(32) + "|V" + self.base32(8) }
    }

    /// c3_aid: "A00-", 32 base32 characters, "-", 8 base32 characters.
    var c3Aid: String {
        persisted("c3Aid") { "A00-" + self.base32(32) + "-" + self.base32(8) }
    }

    var firstInstallTime: Int64 {
        if defaults.object(forKey: "identity.firstInstallTime") == nil {
            let now = Int64(Date().timeIntervalSince1970 * 1000)
            defaults.set(now, forKey: "identity.firstInstallTime")
            defaults.set(now, forKey: "identity.lastUpdateTime")
            return now
        }
        return defaults.object(forKey: "identity.firstInstallTime") as? Int64 ?? Int64(Date().timeIntervalSince1970 * 1000)
    }

    var lastUpdateTime: Int64 {
        defaults.object(forKey: "identity.lastUpdateTime") as? Int64 ?? firstInstallTime
    }

    var activeTimestamp: Int64 {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        defaults.set(now, forKey: "identity.activeTimestamp")
        return now
    }

    var clientId: String? {
        get { defaults.string(forKey: "identity.clientId") }
        set {
            if let newValue { defaults.set(newValue, forKey: "identity.clientId") }
        }
    }

    var sampleId: String? {
        get { defaults.string(forKey: "identity.sampleId") }
        set {
            if let newValue { defaults.set(newValue, forKey: "identity.sampleId") }
        }
    }

    var baiduId: String? {
        get { defaults.string(forKey: "identity.baiduId") }
        set {
            if let newValue { defaults.set(newValue, forKey: "identity.baiduId") }
        }
    }
}

/// The current connection, as the net_type codes.
final class NetworkStatus {
    static let shared = NetworkStatus()

    private(set) var type: Int = TiebaNetworkType.wifi
    private let monitor = NWPathMonitor()

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            if path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet) {
                self?.type = TiebaNetworkType.wifi
            } else if path.usesInterfaceType(.cellular) {
                self?.type = TiebaNetworkType.mobile4G
            } else if path.status == .satisfied {
                self?.type = TiebaNetworkType.wifi
            } else {
                self?.type = TiebaNetworkType.none
            }
        }
        monitor.start(queue: DispatchQueue(label: "oolong.network.monitor"))
    }
}

enum DeviceIdentityFactory {
    static func make() -> DeviceIdentity {
        let osVersion = UIDevice.current.systemVersion
        let screen = UIScreen.main.bounds
        let scale = Double(UIScreen.main.scale)
        let webViewUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS "
            + osVersion.replacingOccurrences(of: ".", with: "_")
            + " like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"
        let store = IdentityStore.shared
        return DeviceIdentity(
            androidId: store.androidId,
            cuid: store.cuid,
            c3Aid: store.c3Aid,
            imei: "000000000000000",
            oaid: "",
            model: "iPhone",
            brand: "Apple",
            osVersion: osVersion,
            screenWidth: Int((screen.width * CGFloat(scale)).rounded()),
            screenHeight: Int((screen.height * CGFloat(scale)).rounded()),
            screenDensity: scale,
            networkType: NetworkStatus.shared.type,
            carrier: 0,
            timeZone: TimeZone.current.identifier,
            deviceScore: 0.95,
            webViewUserAgent: webViewUserAgent,
            install: DeviceIdentity.Install(
                clientId: store.clientId,
                sampleId: store.sampleId,
                baiduId: store.baiduId,
                activeTimestamp: store.activeTimestamp,
                firstInstallTime: store.firstInstallTime,
                lastUpdateTime: store.lastUpdateTime
            )
        )
    }
}
