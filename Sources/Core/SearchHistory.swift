import Foundation

/// The words this account searched, newest first, kept on the device only — the same idea as the
/// app's search history table.
final class SearchHistory {
    static let shared = SearchHistory()

    private let key = "oolong.search.history"
    private let limit = 20

    private init() {}

    var words: [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    func add(_ word: String) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var list = words.filter { $0 != trimmed }
        list.insert(trimmed, at: 0)
        if list.count > limit { list = Array(list.prefix(limit)) }
        UserDefaults.standard.set(list, forKey: key)
    }

    func remove(_ word: String) {
        UserDefaults.standard.set(words.filter { $0 != word }, forKey: key)
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
