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
        AccentChoice(rawValue: SettingsStore.shared.accentName)?.textColor ?? AccentChoice.blue.textColor
    }
    /// The darker accent as a fill, for prominent buttons and the active tab pill:
    /// white text on the brand hue is only 3.0–4.8:1, on this it is 4.5:1 or
    /// better for every accent, in both appearances.
    static var accentDeep: Color {
        AccentChoice(rawValue: SettingsStore.shared.accentName)?.deepColor ?? AccentChoice.blue.deepColor
    }
    /// Selection emphasis, the way upstream uses it: in light mode black for plain,
    /// the accent for bright; in dark mode NightBlue #5588D7 for the default blue,
    /// the lightened accent for anything else. Selected tabs, badges and the active
    /// pill read this, not the accent — the accent is for actions, emphasis is for
    /// state. The settings are baked in when the token is read (during body
    /// evaluation); the trait closure only picks light or dark, so a view that
    /// observes SettingsStore picks the new emphasis up on the next render.
    static var emphasis: Color {
        let dark = emphasisUIColor(dark: true)
        let light = emphasisUIColor(dark: false)
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    /// The emphasis colour for one appearance, for the preview cards (which draw
    /// dark while the app may be light) and the trait-resolved token above.
    static func emphasis(forDark dark: Bool) -> Color {
        Color(uiColor: emphasisUIColor(dark: dark))
    }

    private static func emphasisUIColor(dark: Bool) -> UIColor {
        let choice = currentChoice
        if dark {
            if choice == .blue {
                return UIColor(red: 0x55 / 255, green: 0x88 / 255, blue: 0xD7 / 255, alpha: 1)
            }
            let c = choice.textRGB(dark: true)
            return UIColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
        }
        if SettingsStore.shared.colorStyle == "bright" {
            return UIColor(red: choice.rgb.r, green: choice.rgb.g, blue: choice.rgb.b, alpha: 1)
        }
        return .black
    }

    /// What sits on an emphasis fill: white, except in dark mode with a lifted
    /// accent, where the dark background reads better (upstream's withAccent).
    static var onEmphasis: Color {
        let darkBackground = darkUIColors(SettingsStore.shared.darkTheme).background
        let darkIsBlue = currentChoice == .blue
        return Color(uiColor: UIColor { traits in
            guard traits.userInterfaceStyle == .dark else { return .white }
            return darkIsBlue ? .white : darkBackground
        })
    }

    /// The accent as the dark theme draws it: the brand blue for the default,
    /// the lightened accent for anything else (upstream's withAccent).
    static var darkAccent: Color {
        let choice = currentChoice
        if choice == .blue { return choice.color }
        let c = choice.textRGB(dark: true)
        return Color(red: c.r, green: c.g, blue: c.b)
    }

    private static var currentChoice: AccentChoice {
        AccentChoice(rawValue: SettingsStore.shared.accentName) ?? .blue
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
    /// Emphasis at pill strength: the selected tab bubble and selected chips sit on
    /// this, with primary-coloured text on top.
    static var emphasisSoft: Color { emphasis.opacity(0.12) }
    /// The inset surface: chips, the search field, the poll card, the quote card
    /// and the replies box sit on this, one step in from the page. #F8F8F8 in light
    /// mode; in dark mode the chosen dark theme's inset. Cards and the page are both
    /// white in light mode now, so anything that needs to read as a surface on the
    /// page uses this.
    static var inset: Color {
        let dark = darkUIColors(SettingsStore.shared.darkTheme).inset
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : UIColor(red: 0xF8 / 255, green: 0xF8 / 255, blue: 0xF8 / 255, alpha: 1)
        })
    }

    /// One dark theme's surfaces, by the chosen dark background (upstream's
    /// Palettes.kt). The tokens below and the preview cards both read from
    /// here, so the two never drift apart.
    static func darkPalette(_ name: String) -> (background: Color, card: Color, inset: Color, chip: Color, searchField: Color) {
        let c = darkUIColors(name)
        return (Color(uiColor: c.background), Color(uiColor: c.card), Color(uiColor: c.inset),
                Color(uiColor: c.chip), Color(uiColor: c.searchField))
    }

    private static func darkUIColors(_ name: String) -> (background: UIColor, card: UIColor, inset: UIColor, chip: UIColor, searchField: UIColor) {
        func u(_ r: Int, _ g: Int, _ b: Int) -> UIColor {
            UIColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
        }
        switch name {
        case "grey_dark": // 深邃灰
            return (u(0x20, 0x20, 0x20), u(0x2A, 0x2A, 0x2A), u(0x1E, 0x1E, 0x1E), u(0x32, 0x32, 0x32), u(0x2C, 0x2C, 0x2C))
        case "blue_dark": // 静谧蓝
            return (u(0x17, 0x21, 0x2B), u(0x20, 0x2B, 0x37), u(0x24, 0x2F, 0x3D), u(0x24, 0x2F, 0x3D), u(0x24, 0x2F, 0x3D))
        default: // amoled_dark, 纯黑
            return (u(0, 0, 0), u(0x10, 0x10, 0x10), u(0x1E, 0x1E, 0x1E), u(0x1E, 0x1E, 0x1E), u(0x1E, 0x1E, 0x1E))
        }
    }

    /// Upstream's surfaces: white cards on a white page in light mode; in dark mode
    /// the chosen dark theme's page and card. The system background is close in
    /// light mode but grey in dark mode, so both are spelled out instead of borrowed.
    static var background: Color {
        let dark = darkUIColors(SettingsStore.shared.darkTheme).background
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : .white
        })
    }
    static var card: Color {
        let dark = darkUIColors(SettingsStore.shared.darkTheme).card
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : .white
        })
    }
    /// The hairline between rows: a pale grey on white in light mode, the chosen
    /// dark theme's inset colour in dark mode.
    static var separator: Color {
        let dark = darkUIColors(SettingsStore.shared.darkTheme).inset
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : UIColor(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF5 / 255, alpha: 1)
        })
    }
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

extension Color {
    /// "#RRGGBB" as a colour, or nil when the string is not one. The # is optional.
    init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt64(text, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }

    /// The colour as "#RRGGBB", for the hex field in the custom-colour sheet.
    func toHex() -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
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
