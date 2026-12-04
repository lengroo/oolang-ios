import SwiftUI

/// A round avatar with a fallback initial, used by every list. `ring` draws the hairline
/// ring every avatar in the app carries, so call sites stop adding their own.
struct AvatarView: View {
    let url: URL?
    let name: String
    var size: CGFloat = 36
    var ring: Bool = false

    var body: some View {
        Group {
            if url != nil {
                PhotoImage(url: url)
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            if ring {
                Circle().stroke(OolongTheme.separator.opacity(0.6), lineWidth: 0.5)
            }
        }
    }

    private var fallback: some View {
        ZStack {
            OolongTheme.card
            Text(name.first.map(String.init) ?? "吧")
                .font(.system(size: max(11, size * 0.45), weight: .semibold))
                .foregroundStyle(OolongTheme.secondaryText)
        }
    }
}

/// A picture inside a post or a thread preview, laid out in the list. Tapping it opens the
/// viewer at that picture, over the whole set it belongs to.
struct ContentImageView: View {
    let content: RichContent
    /// Every picture of the post, so the viewer can swipe between them.
    var siblings: [RichContent] = []
    var maxWidth: CGFloat = 220
    var onOpen: ((Int) -> Void)?

    private var index: Int {
        siblings.firstIndex(of: content) ?? 0
    }

    var body: some View {
        if let url = content.imageURL {
            Button {
                if let onOpen {
                    onOpen(index)
                }
            } label: {
                PhotoImage(url: url)
                    .frame(maxWidth: maxWidth, maxHeight: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        if content.width > 0, content.height > 0,
                           Double(content.height) / Double(content.width) > 2.5 {
                            Text("长图")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 4))
                                .padding(6)
                        }
                    }
            }
            .buttonStyle(.plain)
        }
    }
}

/// A forum's name as a soft pill, used where a thread shows where it comes from.
struct ForumChip: View {
    let name: String

    var body: some View {
        Text(name)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(OolongTheme.accentSoft, in: Capsule())
            .foregroundStyle(OolongTheme.accentText)
    }
}

/// An unread count as a red pill; nothing when there is nothing unread.
struct CountPill: View {
    let count: Int

    var body: some View {
        if count > 0 {
            Text(count > 99 ? "99+" : "\(count)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.red, in: Capsule())
        }
    }
}

/// A thread's preview pictures: one wide picture on its own, several as a square grid,
/// with the count of the rest on the last cell.
struct PreviewImageGrid: View {
    let images: [RichContent]
    var onOpen: ((Int) -> Void)?

    var body: some View {
        if images.count == 1, let first = images.first {
            ContentImageView(content: first, siblings: images, onOpen: onOpen)
                .padding(.top, 2)
        } else if images.count > 1 {
            let shown = Array(images.prefix(3))
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: shown.count),
                spacing: 6
            ) {
                ForEach(shown.indices, id: \.self) { index in
                    // A Button, not a bare tap area: the cell sits inside the row's
                    // NavigationLink, and only a Button swallows the tap — onTapGesture
                    // lets the link fire too, so the tap both opened the viewer and
                    // pushed the thread and the viewer never came up right. The label
                    // is exactly this square (the frame below pins it), so the hit area
                    // stays inside the picture and taps on the title above it still
                    // fall through to the link and open the thread.
                    Button {
                        onOpen?(index)
                    } label: {
                        ZStack {
                            PhotoImage(url: shown[index].imageURL)
                                .aspectRatio(1, contentMode: .fill)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .clipped()
                            if index == 2, images.count > 3 {
                                Color.black.opacity(0.45)
                                Text("+\(images.count - 3)")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 2)
        }
    }
}

/// A neutral tag, such as 置顶 or 精品.
struct TagBadge: View {
    let text: String
    var tint: Color = OolongTheme.accentText

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .foregroundStyle(tint)
    }
}

/// The one place a load error shows up, with a retry: a soft red card, not a red slab.
struct ErrorBanner: View {
    let message: String
    var retry: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
            Text(message).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
            if let retry {
                Button("重试", action: retry).font(.footnote.weight(.semibold))
            }
        }
        .foregroundStyle(OolongTheme.errorText)
        .padding(10)
        .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.horizontal, OolongTheme.padding)
    }
}

/// A spinner with the app's accent colour.
struct LoadingRow: View {
    var body: some View {
        HStack {
            Spacer()
            ProgressView().tint(OolongTheme.accent)
            Spacer()
        }
        .padding(.vertical, 16)
    }
}

/// A quiet note for a list that has nothing to show yet.
struct EmptyHint: View {
    let title: String
    var systemImage: String = "tray"
    var detail: String?

    var body: some View {
        VStack(spacing: 12) {
            // Neutral, not accent: the accent is spent on interactive elements and
            // status, and an empty-state icon is decoration. One signature element
            // is enough; this one stays quiet.
            Image(systemName: systemImage)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(OolongTheme.secondaryText)
                .frame(width: 64, height: 64)
                .background(OolongTheme.card, in: Circle())
            Text(title)
                .font(.subheadline)
                .foregroundStyle(OolongTheme.secondaryText)
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(OolongTheme.secondaryText.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}

/// An icon in a tinted rounded square, the way iOS settings rows mark each entry.
/// One colour keeps the app on-brand; the tile, not a bare glyph, is what makes a
/// menu row read as designed.
struct MenuIcon: View {
    let systemName: String
    var tint: Color = OolongTheme.accentText

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: OolongTheme.iconTile, height: OolongTheme.iconTile)
            .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

/// One count with its icon — replies, likes, views — the same everywhere a row shows
/// numbers, so the lists stop drifting apart in size and spacing.
struct StatLabel: View {
    let systemName: String
    let text: String

    var body: some View {
        Label(text, systemImage: systemName)
            .font(.caption2)
            .foregroundStyle(OolongTheme.secondaryText)
    }
}

/// The one "load more" every list ends with: a full-width soft button instead of bare
/// text, so the end of a list looks finished and is easy to hit.
struct LoadMoreButton: View {
    var label: String = "加载更多"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.footnote.weight(.medium))
                .foregroundStyle(OolongTheme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(OolongTheme.card, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
