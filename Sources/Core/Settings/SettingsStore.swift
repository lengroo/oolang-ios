import SwiftUI
import Combine

/// The app's settings, each under the key the Android app has always stored it by, so the two can
/// be read side by side. Values live in UserDefaults and the object announces each change, which
/// is what the views observe.
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    private let defaults = UserDefaults.standard

    private init() {
        // The old three-value 加载方式 had 2 = never load; the new four-value one
        // (upstream's ImageLoadType) has 2 = always best and 3 = never load, so a
        // stored 2 moves to 3 once.
        if defaults.object(forKey: Keys.imageLoadTypeMigrated) == nil {
            if defaults.object(forKey: Keys.imageLoadType) as? Int == 2 {
                defaults.set(3, forKey: Keys.imageLoadType)
            }
            defaults.set(true, forKey: Keys.imageLoadTypeMigrated)
        }
    }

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

    // MARK: - 外观

    /// The search field at the top of 首页 (true) or beside the floating bar (false, upstream default).
    var searchAtTop: Bool {
        get { flag(Keys.searchAtTop, false) }
        set { set(newValue, Keys.searchAtTop) }
    }

    /// How the replies under a floor open: "timeline" (inline, the current behaviour)
    /// or "classic" (a dedicated page, upstream's SubPostsRoute).
    var subPostStyle: String {
        get { defaults.string(forKey: Keys.subPostStyle) ?? "timeline" }
        set { set(newValue, Keys.subPostStyle) }
    }

    /// The text size chosen in 外观， as one of upstream's TextScale steps; 1.0 is the default size.
    var fontScale: Double {
        get { defaults.object(forKey: Keys.fontScale) as? Double ?? 1.0 }
        set { set(newValue, Keys.fontScale) }
    }

    /// Whether the app follows the system's text size instead of fontScale.
    var fontScaleFollowSystem: Bool {
        get { flag(Keys.fontScaleFollowSystem, true) }
        set { set(newValue, Keys.fontScaleFollowSystem) }
    }

    /// The chosen scale as a Dynamic Type category, or nil when the system's size is followed.
    /// Upstream caps chrome (bars, tabs, buttons) at 1.3; iOS has no per-view cap here, so the
    /// largest steps grow everything, chrome included.
    var effectiveSizeCategory: ContentSizeCategory? {
        guard !fontScaleFollowSystem else { return nil }
        switch fontScale {
        case ..<0.85: return .extraSmall
        case ..<0.95: return .small
        case ..<1.05: return .large
        case ..<1.15: return .extraLarge
        case ..<1.275: return .extraExtraLarge
        case ..<1.425: return .extraExtraExtraLarge
        case ..<1.625: return .accessibilityMedium
        case ..<1.875: return .accessibilityLarge
        default: return .accessibilityExtraLarge
        }
    }

    // MARK: - 浏览

    /// The order of the replies under a floor: "hot" (most liked first, then earliest)
    /// or "earliest" (oldest first, upstream's SubPostSort.Earliest).
    var subPostSort: String {
        get { defaults.string(forKey: Keys.subPostSort) ?? "hot" }
        set { set(newValue, Keys.subPostSort) }
    }

    /// Show "昵称（用户名）" wherever a name is shown, upstream's ShowBothUsernameAndNickname.
    var showBothUsernameAndNickname: Bool {
        get { flag(Keys.showBothUsernameAndNickname, false) }
        set { set(newValue, Keys.showBothUsernameAndNickname) }
    }

    /// Hide the IP location after a post's time.
    var hideIpLocation: Bool {
        get { flag(Keys.hideIpLocation, false) }
        set { set(newValue, Keys.hideIpLocation) }
    }

    /// Opening a collected thread shows only the original poster.
    var collectThreadSeeLz: Bool {
        get { flag(Keys.collectThreadSeeLz, true) }
        set { set(newValue, Keys.collectThreadSeeLz) }
    }

    /// Opening a collected thread sorts newest first.
    var collectThreadDescSort: Bool {
        get { flag(Keys.collectThreadDescSort, false) }
        set { set(newValue, Keys.collectThreadDescSort) }
    }

    /// The pinned section of a forum starts as one collapsed row.
    var forumTopsFolded: Bool {
        get { flag(Keys.forumTopsFolded, false) }
        set { set(newValue, Keys.forumTopsFolded) }
    }

    /// What the floating button on a forum list does: "hide" (upstream default),
    /// "back_to_top" or "refresh".
    var forumFabFunction: String {
        get { defaults.string(forKey: Keys.forumFabFunction) ?? "hide" }
        set { set(newValue, Keys.forumFabFunction) }
    }

    /// Offer a Tieba link found on the clipboard when the app comes forward.
    var clipboardLinks: Bool {
        get { flag(Keys.clipboardLinks, true) }
        set { set(newValue, Keys.clipboardLinks) }
    }

    /// The last clipboard link already offered, so the same link is not offered twice.
    var lastClipboardLink: String {
        get { defaults.string(forKey: Keys.lastClipboardLink) ?? "" }
        set { set(newValue, Keys.lastClipboardLink) }
    }

    /// The sub-posts of one floor, in the order the 楼中楼排序 setting asks for.
    func sortedSubPosts(_ subs: [SubPostModel]) -> [SubPostModel] {
        if subPostSort == "earliest" {
            return subs.sorted { $0.time < $1.time }
        }
        return subs.sorted {
            if $0.agreeNum != $1.agreeNum { return $0.agreeNum > $1.agreeNum }
            return $0.time < $1.time
        }
    }

    // MARK: - 发帖与回帖

    /// The watermark on uploaded pictures: 0 none, 1 username, 2 forum name (upstream default).
    var picWatermarkType: Int {
        get { defaults.object(forKey: Keys.picWatermarkType) as? Int ?? 2 }
        set { set(newValue, Keys.picWatermarkType) }
    }

    /// Show the risk notice in the composers ("在本应用回帖，账号可能受到限制").
    var postOrReplyWarning: Bool {
        get { flag(Keys.postOrReplyWarning, true) }
        set { set(newValue, Keys.postOrReplyWarning) }
    }

    // MARK: - 屏蔽

    var blockVideo: Bool {
        get { flag(Keys.blockVideo, false) }
        set { set(newValue, Keys.blockVideo) }
    }

    /// Hide official activity threads (thread_type 41), on by default like upstream.
    var blockActivity: Bool {
        get { flag(Keys.blockActivity, true) }
        set { set(newValue, Keys.blockActivity) }
    }

    var blockLowLevel: Bool {
        get { flag(Keys.blockLowLevel, false) }
        set { set(newValue, Keys.blockLowLevel) }
    }

    /// The level below which a user is filtered, upstream's DefaultLowLevel = 3 (range 2...18).
    var blockLowLevelBelow: String {
        get { defaults.string(forKey: Keys.blockLowLevelBelow) ?? "3" }
        set { set(newValue, Keys.blockLowLevelBelow) }
    }

    /// Whether blocked content vanishes entirely (true) or folds to one row (false, upstream default).
    var hideBlockedContent: Bool {
        get { flag(Keys.hideBlockedContent, false) }
        set { set(newValue, Keys.hideBlockedContent) }
    }

    // MARK: - 一键签到

    /// Slow sign-in: 3.5–8s between forums instead of 2s (upstream OKSigner.getSignDelay).
    var oksignSlowMode: Bool {
        get { flag(Keys.oksignSlowMode, true) }
        set { set(newValue, Keys.oksignSlowMode) }
    }

    /// Try the official one-click sign-in (msign) first, then sign the rest one by one.
    var oksignUseOfficialOksign: Bool {
        get { flag(Keys.oksignUseOfficialOksign, true) }
        set { set(newValue, Keys.oksignUseOfficialOksign) }
    }

    /// The pause between two forums while signing, in seconds.
    var signDelaySeconds: Double {
        oksignSlowMode ? Double.random(in: 3.5...8.0) : 2.0
    }

    /// The last one-click sign-in: when it ran, and how many forums it signed out of how many.
    var lastSignDate: Double {
        get { defaults.object(forKey: Keys.lastSignDate) as? Double ?? 0 }
        set { set(newValue, Keys.lastSignDate) }
    }

    var lastSignSigned: Int {
        get { defaults.object(forKey: Keys.lastSignSigned) as? Int ?? 0 }
        set { set(newValue, Keys.lastSignSigned) }
    }

    var lastSignTotal: Int {
        get { defaults.object(forKey: Keys.lastSignTotal) as? Int ?? 0 }
        set { set(newValue, Keys.lastSignTotal) }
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
        static let searchAtTop = "searchAtTop"
        static let subPostStyle = "subPostStyle"
        static let fontScale = "fontScale"
        static let fontScaleFollowSystem = "fontScaleFollowSystem"
        static let subPostSort = "subPostSort"
        static let showBothUsernameAndNickname = "show_both_username_and_nickname"
        static let hideIpLocation = "hideIpLocation"
        static let collectThreadSeeLz = "collect_thread_see_lz"
        static let collectThreadDescSort = "collect_thread_desc_sort"
        static let forumTopsFolded = "forum_tops_folded"
        static let forumFabFunction = "forumFabFunction"
        static let clipboardLinks = "clipboard_links"
        static let lastClipboardLink = "last_clipboard_link"
        static let picWatermarkType = "pic_watermark_type"
        static let postOrReplyWarning = "postOrReplyWarning"
        static let blockVideo = "blockVideo"
        static let blockActivity = "blockActivity"
        static let blockLowLevel = "blockLowLevel"
        static let blockLowLevelBelow = "blockLowLevelBelow"
        static let hideBlockedContent = "hideBlockedContent"
        static let oksignSlowMode = "oksign_slow_mode"
        static let oksignUseOfficialOksign = "oksign_use_official_oksign"
        static let lastSignDate = "last_sign_date"
        static let lastSignSigned = "last_sign_signed"
        static let lastSignTotal = "last_sign_total"
        static let imageLoadTypeMigrated = "image_load_type_migrated"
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
