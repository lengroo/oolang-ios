import SwiftUI

/// The accounts the app knows, and which one is in use — data/account on Android.
@MainActor
final class AccountModel: ObservableObject {
    @Published private(set) var session: Session?
    @Published private(set) var accounts: [Session] = []
    @Published private(set) var user: TiebaUser?
    @Published private(set) var reminder: ReminderResult?
    @Published var errorMessage: String?
    @Published var isBusy = false

    init() {
        reload()
    }

    func reload() {
        session = SessionStore.shared.session
        accounts = SessionStore.shared.accounts
    }

    var isSignedIn: Bool { session != nil }

    func completeLogin(cookies: LoginCookies) async throws -> Session {
        isBusy = true
        defer { isBusy = false }
        let session = try await AccountAPI.shared.completeLogin(
            bduss: cookies.bduss,
            stoken: cookies.stoken,
            baiduId: cookies.baiduId,
            cookie: cookies.cookie
        )
        reload()
        await refreshUser()
        return session
    }

    func refreshUser() async {
        guard isSignedIn else { return }
        do {
            user = try await AccountAPI.shared.userInfo()
            reminder = try? await FormAPI.shared.reminder()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func switchTo(_ id: String) {
        SessionStore.shared.switchTo(id)
        reload()
        Task { await refreshUser() }
    }

    func signOut(_ id: String? = nil) {
        if let id {
            SessionStore.shared.remove(id)
        } else {
            SessionStore.shared.clear()
        }
        reload()
        user = nil
        reminder = nil
    }
}
