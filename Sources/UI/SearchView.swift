import SwiftUI

/// Search: suggestions from c/s/searchSug, then the web stack's search pages
/// (mo/q/search/thread, forum, user), each a JSON page opened in a reader.
struct SearchView: View {
    @State private var keyword = ""
    @State private var suggestions: [String] = []
    @State private var submitted: String?
    @State private var errorMessage: String?
    @State private var showLogin = false

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage {
                    ErrorBanner(message: errorMessage)
                }

                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(OolongTheme.secondaryText)
                        TextField("搜帖子、吧、用户", text: $keyword)
                            .submitLabel(.search)
                            .onSubmit { submit(keyword) }
                        if !keyword.isEmpty {
                            Button("搜索") { submit(keyword) }
                                .font(.footnote.weight(.semibold))
                                .buttonStyle(.borderless)
                        }
                    }
                }

                if !suggestions.isEmpty && submitted == nil {
                    Section("联想") {
                        ForEach(suggestions, id: \.self) { word in
                            Button(word) { submit(word) }
                                .buttonStyle(.plain)
                        }
                    }
                }

                if let submitted {
                    Section("在贴吧搜「\(submitted)」") {
                        NavigationLink("帖子") {
                            SearchResultView(keyword: submitted, kind: .thread)
                        }
                        NavigationLink("吧") {
                            SearchResultView(keyword: submitted, kind: .forum)
                        }
                        NavigationLink("用户") {
                            SearchResultView(keyword: submitted, kind: .user)
                        }
                    }
                }
            }
            .navigationTitle("搜索")
            .onChange(of: keyword) { value in
                Task { await loadSuggestions(value) }
            }
        }
    }

    private func loadSuggestions(_ value: String) async {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 1 else { suggestions = []; return }
        do {
            suggestions = Array(try await ProtobufAPI.shared.searchSuggestions(keyword: trimmed).prefix(8))
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func submit(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        keyword = trimmed
        submitted = trimmed
    }
}

/// One of the three search pages, opened in a web view — the same pages the Android app opens.
struct SearchResultView: View {
    enum Kind: String {
        case thread = "mo/q/search/thread"
        case forum = "mo/q/search/forum"
        case user = "mo/q/search/user"
    }

    let keyword: String
    let kind: Kind

    init(keyword: String, kind: Kind) {
        self.keyword = keyword
        self.kind = kind
    }

    var body: some View {
        TiebaWebView(url: url)
            .navigationTitle(keyword)
            .navigationBarTitleDisplayMode(.inline)
    }

    private var url: URL {
        var components = URLComponents(string: "https://tieba.baidu.com/" + kind.rawValue)!
        components.queryItems = [
            URLQueryItem(name: "word", value: keyword),
            URLQueryItem(name: "_client_version", value: "22.10.1.0"),
        ]
        return components.url!
    }
}
