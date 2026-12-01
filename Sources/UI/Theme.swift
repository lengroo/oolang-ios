import Foundation
import SwiftUI

/// The port's colours and metrics. Oolong's own designsystem is Material 3 with a lime accent;
/// this keeps the accent and the flat cards, in SwiftUI's idiom.
enum OolongTheme {
    static let accent = Color(red: 0.44, green: 0.60, blue: 0.13)
    /// The accent at pill strength: chips, badges and the empty-state icon sit on this.
    static let accentSoft = Color(red: 0.44, green: 0.60, blue: 0.13).opacity(0.12)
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
