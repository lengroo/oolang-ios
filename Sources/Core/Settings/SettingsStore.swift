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
        get { defaults.string(forKey: Keys.accentName) ?? AccentChoice.tieba.rawValue }
        set { set(newValue, Keys.accentName) }
    }

    var reduceMotion: Bool {
        get { flag(Keys.reduceMotion, false) }
        set { set(newValue, Keys.reduceMotion) }
    }

    /// Appearance override for the night-mode switch: 0 follows the system,
    /// 1 forces light, 2 forces dark. Upstream puts the switch on the Me page.
    var appearance: Int {
        get { defaults.object(forKey: Keys.appearance) as? Int ?? 0 }
        set { set(newValue, Keys.appearance) }
    }

    /// Incognito mode (the mask switch on the Me page): while on, threads are
    /// not written to the browsing history.
    var incognito: Bool {
        get { flag(Keys.incognito, false) }
        set { set(newValue, Keys.incognito) }
    }

    /// Whether the home followed list is a two-column grid (upstream) or a single
    /// column, toggled from the home toolbar. 2 is the default.
    var followedGridColumns: Int {
        get { defaults.object(forKey: Keys.followedGridColumns) as? Int ?? 2 }
        set { set(newValue, Keys.followedGridColumns) }
    }

    /// The forums pinned to the top of the home followed list, in pin order.
    var pinnedForumIds: [Int64] {
        get {
            (defaults.string(forKey: Keys.pinnedForumIds) ?? "")
                .split(separator: ",").compactMap { Int64($0) }
        }
        set { set(newValue.map(String.init).joined(separator: ","), Keys.pinnedForumIds) }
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
        static let appearance = "appearance"
        static let incognito = "incognito"
        static let pinnedForumIds = "pinnedForumIds"
        static let followedGridColumns = "followedGridColumns"
    }
}

/// The accent colours the settings offer, named as the Android themes are.
enum AccentChoice: String, CaseIterable, Identifiable {
    case oolong = "乌龙绿"
    case tieba = "贴吧蓝"
    case sunset = "晚霞橙"
    case ink = "墨色"

    var id: String { rawValue }

    /// The accent's fixed RGB, the brand hue itself. Tieba blue is upstream's
    /// #4477E0; lime is kept as a choice but is no longer the default.
    var rgb: (r: Double, g: Double, b: Double) {
        switch self {
        case .oolong: return (0.44, 0.60, 0.13)
        case .tieba: return (0.267, 0.467, 0.878)
        case .sunset: return (0.93, 0.45, 0.20)
        case .ink: return (0.28, 0.30, 0.34)
        }
    }

    var color: Color {
        Color(red: rgb.r, green: rgb.g, blue: rgb.b)
    }

    /// How far the text variant darkens toward black in light mode (1.0 = unchanged).
    /// Chosen so the text reads at least 4.5:1 on white and on the 12%/15% tints:
    /// lime 0.75 (5.5:1 / 4.8:1), blue 0.80 (6.1:1 / 5.3:1), orange 0.70 (5.5:1 / 4.9:1),
    /// ink already passes in light mode, so it stays put.
    var lightTextScale: Double {
        switch self {
        case .oolong: return 0.75
        case .tieba: return 0.80
        case .sunset: return 0.70
        case .ink: return 1.0
        }
    }

    /// How far the text variant lightens toward white in dark mode (0.0 = unchanged).
    /// The dark surfaces are blue-tinted now (#17212B background, #202B37 card), not
    /// black, so every hue needs lightening to hold 4.5:1 on the card and on the 12%
    /// tint over it: lime 0.20, blue 0.30, orange 0.10, ink 0.45.
    var darkTextLighten: Double {
        switch self {
        case .oolong: return 0.20
        case .tieba: return 0.30
        case .sunset: return 0.10
        case .ink: return 0.45
        }
    }

    /// The accent as text: darkened in light mode, lightened in dark mode where the
    /// fixed hue would vanish, so accent-coloured text reaches 4.5:1 on its
    /// background. The brand hue never changes; only the lightness moves. Resolves
    /// from the trait collection at render time, so it follows the appearance.
    var textColor: Color {
        let base = rgb
        let light = (r: base.r * lightTextScale, g: base.g * lightTextScale, b: base.b * lightTextScale)
        let dark = (
            r: base.r + (1 - base.r) * darkTextLighten,
            g: base.g + (1 - base.g) * darkTextLighten,
            b: base.b + (1 - base.b) * darkTextLighten
        )
        return Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
        })
    }

    /// The light-mode text value as a fixed fill: prominent buttons and the active
    /// tab pill put white text on the accent, and white on the brand hue is only
    /// 3.0–3.8:1. This darker fill reads 5.5:1 or better for every accent, in both
    /// appearances, while still reading as the same hue.
    var deepColor: Color {
        let base = rgb
        return Color(
            red: base.r * lightTextScale,
            green: base.g * lightTextScale,
            blue: base.b * lightTextScale
        )
    }
}

/// Reads the chosen accent, falling back to upstream's blue. The fallback is the
/// choice itself, not OolongTheme.accent: that one reads this value, so pointing back
/// at it would recurse forever.
enum AccentPalette {
    static var current: Color {
        AccentChoice(rawValue: SettingsStore.shared.accentName)?.color ?? AccentChoice.tieba.color
    }
}
