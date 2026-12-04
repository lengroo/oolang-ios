import SwiftUI

/// The account tab: who is signed in, the accounts kept on the device, unread counts and the way out.
struct MeView: View {
    @EnvironmentObject private var account: AccountModel
    @State private var showLogin = false
    @State private var showSignOutConfirm = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if account.isSignedIn {
                        NavigationLink {
                            UserProfileView(uid: account.session?.uidValue ?? 0)
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(url: account.user?.portraitURL ?? account.session?.portraitURL, name: account.user?.displayName ?? account.session?.displayName ?? "我", size: 64, ring: true)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(account.user?.displayName ?? account.session?.displayName ?? "已登录")
                                            .font(.title3.weight(.semibold))
                                        if let level = account.user?.level, level > 0 {
                                            TagBadge(text: "Lv.\(level)", tint: OolongTheme.secondaryText)
                                        }
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    } else {
                        Button {
                            showLogin = true
                        } label: {
                            HStack(spacing: 10) {
                                MenuIcon(systemName: "person.crop.circle.badge.plus")
                                Text("登录").font(.subheadline.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 4)
                        }
                    }
                }

                if account.isSignedIn {
                    Section("消息") {
                        NavigationLink {
                            MessageView()
                        } label: {
                            LabeledContent {
                                CountPill(count: account.reminder?.replyMe ?? 0)
                            } label: {
                                HStack(spacing: 10) {
                                    MenuIcon(systemName: "bubble.left")
                                    Text("回复我的")
                                }
                            }
                        }
                        NavigationLink {
                            MessageView(mode: .atMe)
                        } label: {
                            LabeledContent {
                                CountPill(count: account.reminder?.atMe ?? 0)
                            } label: {
                                HStack(spacing: 10) {
                                    MenuIcon(systemName: "at")
                                    Text("@我的")
                                }
                            }
                        }
                        NavigationLink {
                            MessageView(mode: .agreeMe)
                        } label: {
                            LabeledContent {
                                CountPill(count: account.reminder?.agreeMe ?? 0)
                            } label: {
                                HStack(spacing: 10) {
                                    MenuIcon(systemName: "hand.thumbsup")
                                    Text("赞我的")
                                }
                            }
                        }
                    }

                    Section("我的") {
                        NavigationLink {
                            FollowedForumsView()
                        } label: {
                            HStack(spacing: 10) {
                                MenuIcon(systemName: "list.bullet")
                                Text("关注的吧")
                            }
                        }
                        NavigationLink {
                            ThreadStoreView()
                        } label: {
                            HStack(spacing: 10) {
                                MenuIcon(systemName: "bookmark")
                                Text("我的收藏")
                            }
                        }
                        NavigationLink {
                            LikedView()
                        } label: {
                            HStack(spacing: 10) {
                                MenuIcon(systemName: "heart")
                                Text("赞过的")
                            }
                        }
                        NavigationLink {
                            ThreadHistoryView()
                        } label: {
                            HStack(spacing: 10) {
                                MenuIcon(systemName: "clock")
                                Text("最近浏览")
                            }
                        }
                        NavigationLink {
                            DislikedForumsView()
                        } label: {
                            HStack(spacing: 10) {
                                MenuIcon(systemName: "eye.slash")
                                Text("屏蔽的吧")
                            }
                        }
                        NavigationLink {
                            BlackListView()
                        } label: {
                            HStack(spacing: 10) {
                                MenuIcon(systemName: "person.slash")
                                Text("拉黑的用户")
                            }
                        }
                    }

                    if account.accounts.count > 1 {
                        Section("切换账号") {
                            ForEach(account.accounts) { item in
                                Button {
                                    account.switchTo(item.id)
                                } label: {
                                    HStack {
                                        Text(item.displayName)
                                        Spacer()
                                        if item.id == account.session?.id {
                                            Image(systemName: "checkmark").foregroundStyle(OolongTheme.accentText)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Section {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        HStack(spacing: 10) {
                            MenuIcon(systemName: "gearshape")
                            Text("设置")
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
                            showSignOutConfirm = true
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("我的")
            .confirmationDialog("退出登录？", isPresented: $showSignOutConfirm) {
                Button("退出登录", role: .destructive) { account.signOut() }
                Button("取消", role: .cancel) {}
            }
            .sheet(isPresented: $showLogin) {
                WebLoginView().environmentObject(account)
            }
            .task {
                await account.refreshUser()
            }
        }
    }
}
