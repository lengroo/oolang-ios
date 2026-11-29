import SwiftUI

/// The forum tab: type a forum's name and read it, or come back to one read before. Oolong's
/// Android home also lists the forums the account follows and a personalised feed; this port
/// starts with the forum list itself, which is the part every other screen hangs off.
struct ForumHomeView: View {
    @EnvironmentObject private var account: AccountModel
    @State private var keyword = ""
    @State private var recents: [String] = ForumRecents.load()
    @State private var showLogin = false
    @State private var path: [String] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(OolongTheme.secondaryText)
                        TextField("输入吧名，例如「孙笑川」「原神」", text: $keyword)
                            .submitLabel(.go)
                            .onSubmit { open(keyword) }
                        if !keyword.isEmpty {
                            Button {
                                open(keyword)
                            } label: {
                                Text("进入").font(.footnote.weight(.semibold))
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                if !recents.isEmpty {
                    Section("最近逛过") {
                        ForEach(recents, id: \.self) { name in
                            NavigationLink(value: name) {
                                Label(name, systemImage: "bubble.left.and.bubble.right")
                            }
                        }
                        .onDelete { offsets in
                            recents.remove(atOffsets: offsets)
                            ForumRecents.save(recents)
                        }
                    }
                }

                if !account.isSignedIn {
                    Section {
                        Button {
                            showLogin = true
                        } label: {
                            Label("登录后可以回复、点赞和关注", systemImage: "person.crop.circle")
                        }
                    } footer: {
                        Text("浏览吧和帖子不需要登录。")
                    }
                }
            }
            .navigationTitle("逛吧")
            .navigationDestination(for: String.self) { name in
                ForumThreadListView(forumName: name)
            }
            .sheet(isPresented: $showLogin) {
                WebLoginView().environmentObject(account)
            }
        }
    }

    private func open(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        recents.removeAll { $0 == trimmed }
        recents.insert(trimmed, at: 0)
        if recents.count > 12 { recents.removeLast(recents.count - 12) }
        ForumRecents.save(recents)
        keyword = ""
        path.append(trimmed)
    }
}

/// The forums read on this device, newest first.
enum ForumRecents {
    private static let key = "recents.forums"

    static func load() -> [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    static func save(_ names: [String]) {
        UserDefaults.standard.set(names, forKey: key)
    }
}
