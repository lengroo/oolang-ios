import Foundation

/// The order a forum opens in: the one last picked in that forum, or the global default
/// from Settings when the forum has no pick of its own. Upstream keeps one per forum
/// (ForumSortStore) and opens the forum in it directly, so the first page already comes
/// in the picked order instead of being asked for again — rc.5's "open a forum in the
/// order picked for it".
enum ForumSortStore {
    static func sortType(for forumName: String, default defaultSort: Int) -> Int {
        UserDefaults.standard.object(forKey: key(forumName)) as? Int ?? defaultSort
    }

    static func save(_ sortType: Int, for forumName: String) {
        UserDefaults.standard.set(sortType, forKey: key(forumName))
    }

    private static func key(_ forumName: String) -> String {
        "forum_sort_type.\(forumName)"
    }
}
