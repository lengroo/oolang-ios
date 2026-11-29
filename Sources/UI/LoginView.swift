import SwiftUI

/// Signing in with a BDUSS copied out of a browser or another client, which is what a
/// third-party Tieba client can do without the account's password.
struct LoginView: View {
    @EnvironmentObject private var account: AccountModel
    @Environment(\.dismiss) private var dismiss

    @State private var bduss = ""
    @State private var stoken = ""
    @State private var isBusy = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("BDUSS", text: $bduss, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .lineLimit(3...6)
                        .font(.system(.footnote, design: .monospaced))
                    TextField("STOKEN（可选）", text: $stoken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(.footnote, design: .monospaced))
                } header: {
                    Text("登录凭据")
                } footer: {
                    Text("贴吧客户端的登录凭据是 BDUSS cookie。在浏览器登录贴吧后，从 cookie 里复制 BDUSS；STOKEN 只有部分接口需要，可以不填。")
                }

                Section {
                    Button {
                        Task { await signIn() }
                    } label: {
                        HStack {
                            if isBusy { ProgressView().tint(.white) }
                            Text(isBusy ? "登录中…" : "登录")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(bduss.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isBusy)
                    .listRowBackground(OolongTheme.accent)
                    .foregroundStyle(.white)
                }

                if let error = account.errorMessage {
                    Section {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("登录")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }

    private func signIn() async {
        isBusy = true
        defer { isBusy = false }
        let ok = await account.signIn(bduss: bduss, stoken: stoken.isEmpty ? nil : stoken)
        if ok { dismiss() }
    }
}

/// The signed-in account as the views see it.
@MainActor
final class AccountModel: ObservableObject {
    @Published private(set) var session: Session?
    @Published private(set) var user: TiebaUser?
    @Published var errorMessage: String?
    @Published var isBusy = false

    init() {
        session = SessionStore.shared.session
    }

    var isSignedIn: Bool { session != nil }

    func signIn(bduss: String, stoken: String?) async -> Bool {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let user = try await OolongAPI.shared.signIn(bduss: bduss, stoken: stoken)
            self.user = user
            self.session = SessionStore.shared.session
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func refreshUser() async {
        guard isSignedIn else { return }
        do {
            user = try await OolongAPI.shared.userInfo()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() {
        SessionStore.shared.clear()
        session = nil
        user = nil
    }
}
