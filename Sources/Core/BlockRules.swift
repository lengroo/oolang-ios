import Foundation

/// One keyword block rule, the minimal form of upstream's BlockRules engine: a word or phrase
/// that hides threads whose title or preview contains it. Upstream's engine also has user, level,
/// forum, IP and content-kind conditions, scopes and allow-exceptions; this port only carries the
/// keyword condition, which is the one the 屏蔽 page exposes. A rule with an expiry is a 防剧透
/// rule: it stops matching once the date passes.
struct BlockRule: Codable, Identifiable, Hashable {
    var id: UUID
    var keyword: String
    var enabled: Bool
    var createdAt: Date
    /// Nil means the rule never expires; a date is the 防剧透 7-day expiry.
    var expiresAt: Date?

    init(keyword: String, expiresAt: Date? = nil) {
        self.id = UUID()
        self.keyword = keyword
        self.enabled = true
        self.createdAt = Date()
        self.expiresAt = expiresAt
    }

    var isActive: Bool {
        guard enabled else { return false }
        if let expiresAt, expiresAt <= Date() { return false }
        return true
    }
}

/// The stored keyword rules, plus the block checks the thread lists share. The checks run in
/// upstream's order: video and activity threads are removed outright (ForumRepository's filter),
/// while keyword and low-level blocks fold to one row or vanish, per 隐藏屏蔽内容.
@MainActor
final class BlockRuleStore: ObservableObject {
    static let shared = BlockRuleStore()

    @Published private(set) var rules: [BlockRule] = []

    private let key = "block_rules_v1"
    private let defaults = UserDefaults.standard

    private init() {
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([BlockRule].self, from: data) {
            rules = decoded
        }
    }

    private func persist() {
        objectWillChange.send()
        if let data = try? JSONEncoder().encode(rules) {
            defaults.set(data, forKey: key)
        }
    }

    /// Adds a rule, or re-enables the identical one if it already exists.
    func add(keyword: String, expiresAt: Date? = nil) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let index = rules.firstIndex(where: { self.normalize($0.keyword) == self.normalize(trimmed) }) {
            rules[index].enabled = true
            rules[index].expiresAt = expiresAt
        } else {
            rules.append(BlockRule(keyword: trimmed, expiresAt: expiresAt))
        }
        persist()
    }

    /// A 防剧透 rule: the keyword is blocked for 7 days, then the rule expires on its own.
    func addSpoiler(keyword: String) {
        add(keyword: keyword, expiresAt: Date().addingTimeInterval(7 * 24 * 60 * 60))
    }

    func remove(_ rule: BlockRule) {
        rules.removeAll { $0.id == rule.id }
        persist()
    }

    func toggle(_ rule: BlockRule) {
        guard let index = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        rules[index].enabled.toggle()
        persist()
    }

    /// Upstream's keyword match: compatibility-normalize (full-width to ASCII), lowercase,
    /// and compare. The thread text is its title plus the preview, which is what the lists show.
    func normalize(_ text: String) -> String {
        text.precomposedStringWithCompatibilityMapping.lowercased()
    }

    private func matches(_ rule: BlockRule, thread: ThreadSummary) -> Bool {
        guard rule.isActive else { return false }
        let needle = normalize(rule.keyword)
        guard !needle.isEmpty else { return false }
        // The bar name counts too: a keyword like 狩 must catch a promo thread
        // even if its title were ever phrased without the word.
        let haystack = normalize(thread.title + " " + thread.previewText + " " + thread.forumName)
        return haystack.contains(needle)
    }

    /// Why this thread is blocked, or nil when it is not: video, activity, low level, keyword.
    func blockReason(for thread: ThreadSummary) -> String? {
        let settings = SettingsStore.shared
        if settings.blockVideo, thread.video != nil {
            return "视频帖"
        }
        if settings.blockActivity, thread.isActivity {
            return "官方活动帖"
        }
        if settings.blockLowLevel,
           let level = thread.author?.level,
           let below = Int(settings.blockLowLevelBelow),
           level >= 1, level < below {
            return "低等级用户"
        }
        if let rule = rules.first(where: { self.matches($0, thread: thread) }) {
            return "关键词「\(rule.keyword)」"
        }
        return nil
    }

    /// Video and activity threads are removed outright, like upstream's forum filter.
    func shouldRemove(_ thread: ThreadSummary) -> Bool {
        let settings = SettingsStore.shared
        if settings.blockVideo, thread.video != nil { return true }
        if settings.blockActivity, thread.isActivity { return true }
        return false
    }

    /// Keyword and low-level blocks vanish entirely when 完全隐藏 is chosen.
    func shouldHide(_ thread: ThreadSummary) -> Bool {
        guard SettingsStore.shared.hideBlockedContent else { return false }
        return blockReason(for: thread) != nil && !shouldRemove(thread)
    }

    /// The reason to show on the folded row, when the thread is blocked but kept visible.
    func foldedReason(for thread: ThreadSummary) -> String? {
        guard !SettingsStore.shared.hideBlockedContent, !shouldRemove(thread) else { return nil }
        return blockReason(for: thread)
    }

    /// The rules as shareable JSON, for 导出规则; the import side decodes the same shape.
    func exportData() -> Data? {
        try? JSONEncoder().encode(rules)
    }

    /// Merges imported rules in, skipping keywords already stored.
    func importData(_ data: Data) {
        guard let imported = try? JSONDecoder().decode([BlockRule].self, from: data) else { return }
        for rule in imported where !rules.contains(where: { self.normalize($0.keyword) == self.normalize(rule.keyword) }) {
            rules.append(rule)
        }
        persist()
    }
}

/// One blocked forum, kept locally so the block holds even when the server-side
/// dislike never lands (a promo thread can arrive with forum id 0, which the
/// server will not record) and even after a relaunch (the old in-memory set
/// forgot the block). The name is stored beside the id so a thread whose id is
/// 0 but whose displayed bar name matches is still caught. Unblocking from the
/// server-side 屏蔽的吧 page clears the local entry too.
struct BlockedForum: Codable, Hashable {
    var id: Int64
    var name: String
}

@MainActor
final class BlockedForumsStore: ObservableObject {
    static let shared = BlockedForumsStore()

    @Published private(set) var forums: [BlockedForum] = []

    private let key = "blocked_forums_v1"
    private let defaults = UserDefaults.standard

    private init() {
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode([BlockedForum].self, from: data) {
            forums = decoded
        }
    }

    private func persist() {
        objectWillChange.send()
        if let data = try? JSONEncoder().encode(forums) {
            defaults.set(data, forKey: key)
        }
    }

    func block(id: Int64, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // No id and no name means the forum cannot be identified at all; there
        // is nothing to match later, so do not store an empty entry.
        guard id != 0 || !trimmed.isEmpty else { return }
        if let index = forums.firstIndex(where: {
            (id != 0 && $0.id == id) || (id == 0 && !trimmed.isEmpty && $0.name == trimmed)
        }) {
            if forums[index].name.isEmpty, !trimmed.isEmpty {
                forums[index].name = trimmed
                persist()
            }
            return
        }
        forums.append(BlockedForum(id: id, name: trimmed))
        persist()
    }

    func unblock(id: Int64, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        forums.removeAll { (id != 0 && $0.id == id) || (!$0.name.isEmpty && $0.name == trimmed) }
        persist()
    }

    /// A thread is blocked when its forum id matches, or — for promo threads
    /// that arrive with id 0 — when its displayed bar name matches.
    func isBlocked(_ thread: ThreadSummary) -> Bool {
        isBlocked(id: thread.forumId, name: thread.forumName)
    }

    func isBlocked(id: Int64, name: String) -> Bool {
        if id != 0, forums.contains(where: { $0.id == id }) { return true }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, forums.contains(where: { $0.name == trimmed }) { return true }
        return false
    }
}
