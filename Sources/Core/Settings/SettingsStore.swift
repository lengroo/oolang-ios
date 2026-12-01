import SwiftUI
import Combine

/// The app's settings, each under the key the Android app has always stored it by, so the two can
/// be read side by side. Values live in UserDefaults and the object announces each change, which
/// is what the views observe.
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    private let defaults = UserDefaults.standard

    private init() {}

    private func flag(_ key: String, _ fallback: Bool) -> Bool {
        defaults.object(forKey: key) as? Bool ?? fallback
    }

    private func set(_ value: Any, _ key: String) {
        objectWillChange.send()
        defaults.set(value, forKey: key)
    }

    // MARK: - 浏览

    var hideMedia: Bool {
        get { flag(Keys.hideMedia, false) }
        set { set(newValue, Keys.hideMedia) }
    }

    var hideReply: Bool {
        get { flag(Keys.hideReply, false) }
        set { set(newValue, Keys.hideReply) }
    }

    var hideExplore: Bool {
        get { flag(Keys.hideExplore, false) }
        set { set(newValue, Keys.hideExplore) }
    }

    var subPostsCollapsed: Bool {
        get { flag(Keys.subPostsCollapsed, false) }
        set { set(newValue, Keys.subPostsCollapsed) }
    }

    var feedAutoRefresh: Bool {
        get { flag(Keys.feedAutoRefresh, true) }
        set { set(newValue, Keys.feedAutoRefresh) }
    }

    var homePageShowHistoryForum: Bool {
        get { flag(Keys.homePageShowHistoryForum, true) }
        set { set(newValue, Keys.homePageShowHistoryForum) }
    }

    var recordThreadHistory: Bool {
        get { flag(Keys.recordThreadHistory, true) }
        set { set(newValue, Keys.recordThreadHistory) }
    }

    var defaultSortType: Int {
        get { defaults.object(forKey: Keys.defaultSortType) as? Int ?? 0 }
        set { set(newValue, Keys.defaultSortType) }
    }

    // MARK: - 图片与视频

    var imageLoadType: Int {
        get { defaults.object(forKey: Keys.imageLoadType) as? Int ?? 0 }
        set { set(newValue, Keys.imageLoadType) }
    }

    var imageDarkenWhenNightMode: Bool {
        get { flag(Keys.imageDarkenWhenNightMode, true) }
        set { set(newValue, Keys.imageDarkenWhenNightMode) }
    }

    var videoAutoPip: Bool {
        get { flag(Keys.videoAutoPip, true) }
        set { set(newValue, Keys.videoAutoPip) }
    }

    /// Whether the picture viewer keeps swiping past the opening post's pictures into the
    /// replies' pictures.
    var viewerLoadsReplyImages: Bool {
        get { flag(Keys.viewerLoadsReplyImages, true) }
        set { set(newValue, Keys.viewerLoadsReplyImages) }
    }

    /// Whether the viewer also loads the pictures inside sub-replies (楼中楼) while
    /// swiping through a thread. Off by default: those pictures belong to a reply
    /// inside a reply, not to the thread itself.
    var viewerLoadsSubReplyImages: Bool {
        get { flag(Keys.viewerLoadsSubReplyImages, false) }
        set { set(newValue, Keys.viewerLoadsSubReplyImages) }
    }

    // MARK: - 外观

    var accentName: String {
        get { defaults.string(forKey: Keys.accentName) ?? AccentChoice.oolong.rawValue }
        set { set(newValue, Keys.accentName) }
    }

    var reduceMotion: Bool {
        get { flag(Keys.reduceMotion, false) }
        set { set(newValue, Keys.reduceMotion) }
    }

    // MARK: - 签到

    var autoSign: Bool {
        get { flag(Keys.autoSign, false) }
        set { set(newValue, Keys.autoSign) }
    }

    var autoSignTime: String {
        get { defaults.string(forKey: Keys.autoSignTime) ?? "09:00" }
        set { set(newValue, Keys.autoSignTime) }
    }

    /// The keys, matching SettingKeys.kt where the Android app has the same setting.
    private enum Keys {
        static let hideMedia = "hideMedia"
        static let hideReply = "hideReply"
        static let hideExplore = "hideExplore"
        static let defaultSortType = "default_sort_type"
        static let subPostsCollapsed = "subPostsCollapsed"
        static let imageLoadType = "image_load_type"
        static let imageDarkenWhenNightMode = "imageDarkenWhenNightMode"
        static let videoAutoPip = "videoAutoPip"
        static let viewerLoadsReplyImages = "viewerLoadsReplyImages"
        static let viewerLoadsSubReplyImages = "viewerLoadsSubReplyImages"
        static let feedAutoRefresh = "feedAutoRefresh"
        static let homePageShowHistoryForum = "homePageShowHistoryForum"
        static let recordThreadHistory = "recordThreadHistory"
        static let autoSign = "auto_sign"
        static let autoSignTime = "auto_sign_time"
        static let reduceMotion = "reduceMotion"
        static let accentName = "accentName"
    }
}

/// The accent colours the settings offer, named as the Android themes are.
enum AccentChoice: String, CaseIterable, Identifiable {
    case oolong = "乌龙绿"
    case tieba = "贴吧蓝"
    case sunset = "晚霞橙"
    case ink = "墨色"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .oolong: return Color(red: 0.44, green: 0.60, blue: 0.13)
        case .tieba: return Color(red: 0.20, green: 0.51, blue: 0.90)
        case .sunset: return Color(red: 0.93, green: 0.45, blue: 0.20)
        case .ink: return Color(red: 0.28, green: 0.30, blue: 0.34)
        }
    }
}

/// Reads the chosen accent, falling back to the app's own green. The fallback is the
/// choice itself, not OolongTheme.accent: that one reads this value, so pointing back
/// at it would recurse forever.
enum AccentPalette {
    static var current: Color {
        AccentChoice(rawValue: SettingsStore.shared.accentName)?.color ?? AccentChoice.oolong.color
    }
}
