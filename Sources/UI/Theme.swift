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
        AccentChoice(rawValue: SettingsStore.shared.accentName)?.textColor ?? AccentChoice.tieba.textColor
    }
    /// The darker accent as a fill, for prominent buttons and the active tab pill:
    /// white text on the brand hue is only 3.0–3.8:1, on this it is 5.5:1 or
    /// better for every accent, in both appearances.
    static var accentDeep: Color {
        AccentChoice(rawValue: SettingsStore.shared.accentName)?.deepColor ?? AccentChoice.tieba.deepColor
    }
    /// Selection emphasis, the way upstream uses it: black in light mode, NightBlue
    /// #5588D7 in dark mode. Selected tabs, badges and the active pill read this,
    /// not the accent — the accent is for actions, emphasis is for state.
    static let emphasis = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.333, green: 0.533, blue: 0.843, alpha: 1)
            : UIColor(red: 0, green: 0, blue: 0, alpha: 1)
    })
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
    /// Emphasis at pill strength: the selected tab bubble and selected chips sit on
    /// this, with primary-coloured text on top.
    static var emphasisSoft: Color { emphasis.opacity(0.12) }
    /// The inset surface: chips, the search field, the poll card, the quote card
    /// and the replies box sit on this, one step in from the page. #F8F8F8 in light
    /// mode, #242F3D in dark mode. Cards and the page are both white in light mode
    /// now, so anything that needs to read as a surface on the page uses this.
    static let inset = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x24 / 255, green: 0x2F / 255, blue: 0x3D / 255, alpha: 1)
            : UIColor(red: 0xF8 / 255, green: 0xF8 / 255, blue: 0xF8 / 255, alpha: 1)
    })
    /// Upstream's surfaces: white cards on a white page in light mode; a blue-tinted
    /// dark page (#17212B) with slightly lighter cards (#202B37) in dark mode.
    /// The system background is close in light mode but grey in dark mode, so both
    /// are spelled out instead of borrowed.
    static let background = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x17 / 255, green: 0x21 / 255, blue: 0x2B / 255, alpha: 1)
            : UIColor.white
    })
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x20 / 255, green: 0x2B / 255, blue: 0x37 / 255, alpha: 1)
            : UIColor.white
    })
    /// The hairline between rows: a pale grey on white in light mode, the same
    /// #242F3D as the inset surfaces in dark mode.
    static let separator = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x24 / 255, green: 0x2F / 255, blue: 0x3D / 255, alpha: 1)
            : UIColor(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF5 / 255, alpha: 1)
    })
    static let secondaryText = Color(uiColor: .secondaryLabel)
    static let corner: CGFloat = 14
    static let padding: CGFloat = 16
    /// Cards and the poll box.
    static let cardRadius: CGFloat = 12
    /// Thumbnails, chips and the replies box inside a post.
    static let smallRadius: CGFloat = 8
    /// The tinted square an icon sits in on menu rows.
    static let iconTile: CGFloat = 28
    /// Breathing room above and below a thread row's content.
    static let rowPadding: CGFloat = 4
}

extension Date {
    /// Upstream's relative time: 刚刚, N 分钟前, 今天 HH:mm, 昨天 HH:mm,
    /// 今年内 M月d日 HH:mm, 更早 yyyy年M月d日 HH:mm.
    var relativeDescription: String {
        let calendar = Calendar.current
        let now = Date()
        let seconds = Int(now.timeIntervalSince(self))
        if seconds < 60 { return "刚刚" }
        if seconds < 3600 { return "\(seconds / 60) 分钟前" }
        let time = DateFormatter()
        time.dateFormat = "HH:mm"
        if calendar.isDateInToday(self) { return "今天 \(time.string(from: self))" }
        if calendar.isDateInYesterday(self) { return "昨天 \(time.string(from: self))" }
        let formatter = DateFormatter()
        if calendar.component(.year, from: self) == calendar.component(.year, from: now) {
            formatter.dateFormat = "M月d日 HH:mm"
        } else {
            formatter.dateFormat = "yyyy年M月d日 HH:mm"
        }
        return formatter.string(from: self)
    }
}

extension Int {
    /// 12345 -> "1.2万", the way the lists abbreviate. No space, as upstream has it.
    var abbreviated: String {
        if self < 10000 { return "\(self)" }
        let wan = Double(self) / 10000
        return String(format: "%.1f万", wan)
    }
}
