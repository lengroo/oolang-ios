import SwiftUI

/// The account tab: who is signed in, and the way out.
struct MeView: View {
    @EnvironmentObject private var account: AccountModel
    @State private var showLogin = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if account.isSignedIn {
                        HStack(spacing: 12) {
                            AvatarView(url: account.user?.portraitURL, name: account.user?.displayName ?? "我", size: 48)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.user?.displayName ?? account.session?.userName ?? "已登录")
                                    .font(.headline)
                                if let level = account.user?.level, level > 0 {
                                    Text("等级 \(level)").font(.caption).foregroundStyle(OolongTheme.secondaryText)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    } else {
                        Button {
                            showLogin = true
                        } label: {
                            Label("登录", systemImage: "person.crop.circle.badge.plus")
                        }
                    }
                }

                Section {
                    LabeledContent("版本", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    LabeledContent("客户端身份", value: "22.10.1.0")
                } header: {
                    Text("关于")
                } footer: {
                    Text("Oolong 的非官方 iOS 移植。贴吧接口随手机会变，出问题时先看帖子页的报错。")
                }

                if account.isSignedIn {
                    Section {
                        Button("退出登录", role: .destructive) {
                            account.signOut()
                        }
                    }
                }
            }
            .navigationTitle("我的")
            .sheet(isPresented: $showLogin) {
                LoginView().environmentObject(account)
            }
            .task {
                await account.refreshUser()
            }
        }
    }
}
