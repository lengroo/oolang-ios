import Foundation

/// The signed-in account, as the app keeps it. BDUSS is the credential every request carries.
struct Session: Codable, Equatable {
    var bduss: String
    var stoken: String?
    var zid: String?
    var uid: String
    var userName: String
    var portrait: String
    var tbs: String?

    var uidValue: Int64 { Int64(uid) ?? 0 }
}

/// Keeps the session across launches and hands it to the request builders.
final class SessionStore {
    static let shared = SessionStore()

    private let key = "session.current"
    private let defaults = UserDefaults.standard

    private(set) var session: Session?

    init() {
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(Session.self, from: data) {
            session = decoded
        }
    }

    func save(_ session: Session) {
        self.session = session
        if let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: key)
        }
    }

    func updateTbs(_ tbs: String) {
        guard var current = session, !tbs.isEmpty else { return }
        current.tbs = tbs
        save(current)
    }

    func clear() {
        session = nil
        defaults.removeObject(forKey: key)
    }
}
