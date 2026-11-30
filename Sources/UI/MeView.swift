import SwiftUI

/// The account tab: who is signed in, the accounts kept on the device, unread counts and the way out.
struct MeView: View {
    @EnvironmentObject private var account: AccountModel
    @State private var showLogin = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if account.isSignedIn {
                        NavigationLink {
                            UserProfileView(uid: account.session?.uidValue ?? 0)
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(url: account.user?.portraitURL ?? account.session?.portraitURL, name: account.user?.displayName ?? account.session?.displayName ?? "我", size: 56)
                                    .overlay(Circle().stroke(OolongTheme.separator.opacity(0.6), lineWidth: 0.5))
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(account.user?.displayName ?? account.session?.displayName ?? "已登录")
                                            .font(.headline)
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
                            Label("登录", systemImage: "person.crop.circle.badge.plus")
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
                                Label("回复我的", systemImage: "bubble.left")
                            }
                        }
                        NavigationLink {
                            MessageView(mode: .atMe)
                        } label: {
                            LabeledContent {
                                CountPill(count: account.reminder?.atMe ?? 0)
                            } label: {
                                Label("@我的", systemImage: "at")
                            }
                        }
                        NavigationLink {
                            MessageView(mode: .agreeMe)
                        } label: {
                            LabeledContent {
                                CountPill(count: account.reminder?.agreeMe ?? 0)
                            } label: {
                                Label("赞我的", systemImage: "hand.thumbsup")
                            }
                        }
                    }

                    Section("我的") {
                        NavigationLink {
                            FollowedForumsView()
                        } label: {
                            Label("关注的吧", systemImage: "list.bullet")
                        }
                        NavigationLink {
                            ThreadStoreView()
                        } label: {
                            Label("我的收藏", systemImage: "bookmark")
                        }
                        NavigationLink {
                            LikedView()
                        } label: {
                            Label("赞过的", systemImage: "heart")
                        }
                        NavigationLink {
                            ThreadHistoryView()
                        } label: {
                            Label("最近浏览", systemImage: "clock")
                        }
                        NavigationLink {
                            DislikedForumsView()
                        } label: {
                            Label("屏蔽的吧", systemImage: "eye.slash")
                        }
                        NavigationLink {
                            BlackListView()
                        } label: {
                            Label("拉黑的用户", systemImage: "person.slash")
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
                                            Image(systemName: "checkmark").foregroundStyle(OolongTheme.accent)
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
                        Label("设置", systemImage: "gearshape")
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
                WebLoginView().environmentObject(account)
            }
            .task {
                await account.refreshUser()
            }
        }
    }
}
