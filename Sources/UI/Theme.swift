import Foundation
import SwiftUI

/// The port's colours and metrics. Oolong's own designsystem is Material 3 with a lime accent;
/// this keeps the accent and the flat cards, in SwiftUI's idiom.
///
/// List styles, one per content type: `.insetGrouped` for settings-like screens
/// (home, settings, profile), `.plain` for feeds (thread lists, search results,
/// explore). The home and settings screens already follow this; a new list picks
/// from the rule instead of taking the default.
enum OolongTheme {
    /// The accent follows the choice in Settings (AccentPalette.current), so every
    /// place that reads this updates the moment the choice changes. It used to be a
    /// fixed lime constant here, which is why switching the accent only moved the
    /// system tint (tab bar, toggles) and left every custom-coloured element lime.
    static var accent: Color { AccentPalette.current }
    /// The accent as text, darkened in light mode and lightened in dark mode where
    /// the fixed hue would vanish, so accent-coloured text reaches 4.5:1 on white
    /// and on the tints. Every place that puts the accent on words reads this;
    /// fills and the app tint keep `accent` itself.
    static var accentText: Color {
        AccentChoice(rawValue: SettingsStore.shared.accentName)?.textColor ?? AccentChoice.oolong.textColor
    }
    /// The darker accent as a fill, for prominent buttons and the active tab pill:
    /// white text on the brand hue is only 3.0–3.8:1, on this it is 5.5:1 or
    /// better for every accent, in both appearances.
    static var accentDeep: Color {
        AccentChoice(rawValue: SettingsStore.shared.accentName)?.deepColor ?? AccentChoice.oolong.deepColor
    }
    /// Error text: system red is 3.6:1 on white, so multi-word error messages use
    /// this darker red instead (6.2:1 on white, 5.4:1 on the banner tint). Short
    /// labels and icons can stay system red.
    static let errorText = Color(red: 0.75, green: 0.10, blue: 0.10)
    /// Warning text, appearance-aware like `accentText`: a dark burnt orange in
    /// light mode, system orange in dark mode (4.8:1 and 8.3:1 on the orange tint).
    /// System orange text on white is only 2.2:1, so it never goes on words as-is.
    static let warningText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1.0, green: 0.58, blue: 0.0, alpha: 1)
            : UIColor(red: 0.62, green: 0.36, blue: 0.0, alpha: 1)
    })
    /// The accent at pill strength: chips, badges and the empty-state icon sit on this.
    static var accentSoft: Color { AccentPalette.current.opacity(0.12) }
    static let background = Color(uiColor: .systemBackground)
    static let card = Color(uiColor: .secondarySystemBackground)
    static let separator = Color(uiColor: .separator)
    static let secondaryText = Color(uiColor: .secondaryLabel)
    static let corner: CGFloat = 14
    static let padding: CGFloat = 14
    /// Cards and the poll box.
    static let cardRadius: CGFloat = 16
    /// Thumbnails, chips and the replies box inside a post.
    static let smallRadius: CGFloat = 10
    /// The tinted square an icon sits in on menu rows.
    static let iconTile: CGFloat = 28
    /// Breathing room above and below a thread row's content.
    static let rowPadding: CGFloat = 4
}

extension Date {
    /// "3 分钟前", as the Android lists show it.
    var relativeDescription: String {
        let seconds = Int(Date().timeIntervalSince(self))
        if seconds < 60 { return "刚刚" }
        if seconds < 3600 { return "\(seconds / 60) 分钟前" }
        if seconds < 86400 { return "\(seconds / 3600) 小时前" }
        if seconds < 86400 * 30 { return "\(seconds / 86400) 天前" }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: self)
    }
}

extension Int {
    /// 12345 -> "1.2 万", the way the lists abbreviate.
    var abbreviated: String {
        if self < 10000 { return "\(self)" }
        let wan = Double(self) / 10000
        return String(format: "%.1f 万", wan)
    }
}
