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
    /// The stored credential was refused by the server, so the account looks signed in
    /// while nothing signed in works. RootView shows the login page for this.
    @Published var sessionInvalid = false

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
        sessionInvalid = false
        await refreshUser()
        return session
    }

    func refreshUser() async {
        guard isSignedIn else { return }
        do {
            user = try await AccountAPI.shared.userInfo()
            sessionInvalid = false
            // A failed refresh must not wipe the last good badge: the counts stay until a
            // refresh actually arrives, instead of flashing to zero on a blip.
            if let fresh = try? await FormAPI.shared.reminder() {
                reminder = fresh
            }
        } catch {
            // A server refusal on the identity call means the credential was rejected — a
            // transport failure would have thrown before the server answered. Only the
            // refusal prompts a re-login; anything else is shown as an error.
            if error is TiebaServerError {
                sessionInvalid = true
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    func switchTo(_ id: String) {
        SessionStore.shared.switchTo(id)
        reload()
        sessionInvalid = false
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
        sessionInvalid = false
    }
}
