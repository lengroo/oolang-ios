import SwiftUI

/// The settings hub, in upstream's shape: the account on top, then the seven pages
/// (外观 / 浏览 / 发帖与回帖 / 屏蔽 / 隐私 / 一键签到 / 通用）, then 关于.
/// The old single page's switches live in the page they belong to now.
struct SettingsView: View {
    @ObservedObject private var settings = SettingsStore.shared
    @EnvironmentObject private var account: AccountModel

    @State private var showLogin = false

    var body: some View {
        Form {
            Section {
                if account.isSignedIn {
                    NavigationLink {
                        AccountManageView().environmentObject(account)
                    } label: {
                        HStack(spacing: 12) {
                            AvatarView(url: account.user?.portraitURL ?? account.session?.portraitURL, name: account.user?.displayName ?? account.session?.displayName ?? "我", size: 44, ring: true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.user?.displayName ?? account.session?.displayName ?? "已登录")
                                    .font(.headline)
                                Text("切换账号")
                                    .font(.caption)
                                    .foregroundStyle(OolongTheme.secondaryText)
                            }
                        }
                    }
                } else {
                    Button("登录") {
                        showLogin = true
                    }
                }
            } header: {
                Text("账号")
            }

            Section {
                NavigationLink("外观") { AppearanceSettingsView() }
                NavigationLink("浏览") { BrowseSettingsView() }
                NavigationLink("发帖与回帖") { PostSettingsView() }
                NavigationLink("屏蔽") { BlockSettingsView() }
                NavigationLink("隐私") { PrivacySettingsView() }
                NavigationLink("一键签到") { SignSettingsView().environmentObject(account) }
                NavigationLink("通用") { GeneralSettingsView() }
            }

            Section {
                LabeledContent("版本", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                LabeledContent("构建", value: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")
                LabeledContent("客户端身份", value: "22.10.1.0")
                NavigationLink("关于") { AboutView() }
            } header: {
                Text("关于")
            } footer: {
                Text("Oolong 的非官方 iOS 移植，协议层与安卓端一致。")
            }
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .tint(OolongTheme.accent)
        .sheet(isPresented: $showLogin) {
            WebLoginView().environmentObject(account)
        }

        .modifier(PushDepthReporter())
    }
}
