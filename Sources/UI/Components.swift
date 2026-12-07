import SwiftUI

/// A round avatar with a fallback initial, used by every list. `ring` draws the hairline
/// ring every avatar in the app carries, so call sites stop adding their own.
/// `roundedRect` draws it as a rounded square instead, the way forum avatars look
/// in the home recent grid upstream.
struct AvatarView: View {
    @ObservedObject private var settings = SettingsStore.shared
    let url: URL?
    let name: String
    var size: CGFloat = 36
    var ring: Bool = false
    var roundedRect: Bool = false

    var body: some View {
        Group {
            if url != nil {
                PhotoImage(url: url)
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(roundedRect ? AnyShape(RoundedRectangle(cornerRadius: 8, style: .continuous)) : AnyShape(Circle()))
        .overlay {
            if ring {
                (roundedRect ? AnyShape(RoundedRectangle(cornerRadius: 8, style: .continuous)) : AnyShape(Circle()))
                    .stroke(OolongTheme.separator.opacity(0.6), lineWidth: 0.5)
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
/// `fullWidth` lays it out the way upstream lays out a post picture: a wide picture spans
/// the row at its natural ratio (no taller than 220pt); a tall picture is capped at 220pt
/// wide and a 4:3 height. Otherwise the old 220pt cap applies.
struct ContentImageView: View {
    let content: RichContent
    /// Every picture of the post, so the viewer can swipe between them.
    var siblings: [RichContent] = []
    var maxWidth: CGFloat = 220
    var fullWidth: Bool = false
    var onOpen: ((Int) -> Void)?

    private var index: Int {
        siblings.firstIndex(of: content) ?? 0
    }

    /// The picture's own ratio when the server sent dimensions, so a wide picture
    /// keeps its shape instead of being squeezed into a square.
    private var aspectRatio: CGFloat? {
        guard content.width > 0, content.height > 0 else { return nil }
        return CGFloat(content.width) / CGFloat(content.height)
    }

    private var isTall: Bool {
        guard content.width > 0, content.height > 0 else { return false }
        return content.height > content.width
    }

    var body: some View {
        if let url = content.imageURL {
            Button {
                if let onOpen {
                    onOpen(index)
                }
            } label: {
                PhotoImage(url: url)
                    .aspectRatio(aspectRatio, contentMode: .fit)
                    .frame(
                        maxWidth: fullWidth ? (isTall ? 220 : .infinity) : maxWidth,
                        maxHeight: fullWidth ? (isTall ? 293 : 220) : 200
                    )
                    .clipShape(RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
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

/// A forum's name as a chip, used where a thread shows where it comes from.
/// Neutral now, the way upstream has it: inset background, primary text, 12pt bold.
struct ForumChip: View {
    @ObservedObject private var settings = SettingsStore.shared
    let name: String

    var body: some View {
        Text(name)
            .font(.system(size: 12, weight: .bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(OolongTheme.inset, in: Capsule())
            .foregroundStyle(Color.primary)
    }
}

/// An unread count as a pill; nothing when there is nothing unread. Red with
/// white text, the way Nagram draws its tab badges — the accent is for actions,
/// not for counts.
struct CountPill: View {
    let count: Int

    var body: some View {
        if count > 0 {
            Text(count > 99 ? "99+" : "\(count)")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.red, in: Capsule())
        }
    }
}

/// A thread's preview pictures: one wide picture on its own, several as a square grid,
/// with the total count on the last cell. Upstream: 4pt gaps, 8pt corners, and the badge
/// shows the total number of pictures with a photo icon, not just the hidden remainder.
struct PreviewImageGrid: View {
    let images: [RichContent]
    var onOpen: ((Int) -> Void)?

    /// Whether a preview picture is long: the server's own flag, or its
    /// decoded proportions. Long pictures keep the square crop in the grid;
    /// anything else scales proportionally (see the cell below).
    private func isLong(_ content: RichContent) -> Bool {
        if content.isLongPic { return true }
        guard content.width > 0, content.height > 0 else { return false }
        return Double(content.height) / Double(content.width) > 2.5
    }

    var body: some View {
        if images.count == 1, let first = images.first {
            ContentImageView(content: first, siblings: images, fullWidth: true, onOpen: onOpen)
                .padding(.top, 2)
        } else if images.count > 1 {
            let shown = Array(images.prefix(3))
            // An HStack, not a LazyVGrid: the grid's flexible columns size
            // from the content's ideal size, and a picture's natural size can
            // inflate a cell past its column so it overlaps its neighbour.
            // Upstream is a Row of equal weights; the HStack hands each cell
            // an equal share, and aspectRatio(1) keeps the cell square. The
            // picture inside is not forced into that square: a non-long one
            // scales proportionally, whole and undistorted, and only a long
            // one keeps the square crop (scaled to fit, it would be a thin
            // unreadable strip).
            HStack(spacing: 4) {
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
                            PhotoImage(url: shown[index].imageURL, contentMode: isLong(shown[index]) ? .fill : .fit)
                                .aspectRatio(1, contentMode: isLong(shown[index]) ? .fill : .fit)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .clipped()
                            if index == 2, images.count > 3 {
                                Color.black.opacity(0.45)
                                HStack(spacing: 3) {
                                    Image(systemName: "photo")
                                        .font(.caption2.weight(.semibold))
                                    Text("\(images.count)")
                                        .font(.subheadline.weight(.semibold))
                                }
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
    var tint: Color = OolongTheme.emphasis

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
    @ObservedObject private var settings = SettingsStore.shared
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
    @ObservedObject private var settings = SettingsStore.shared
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
    @ObservedObject private var settings = SettingsStore.shared
    var label: String = "加载更多"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.footnote.weight(.medium))
                .foregroundStyle(OolongTheme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(OolongTheme.inset, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// The list's end state, the way upstream draws it: a 56pt row that is a spinner while
/// loading, an error with a retry when the page failed, and a quiet "没有更多了" when
/// the list is done. Replaces the manual load-more button on the feed, forum and
/// thread lists; loading more is automatic when the last row appears.
struct LoadMoreFooter: View {
    @ObservedObject private var settings = SettingsStore.shared
    var isLoading: Bool = false
    var errorMessage: String? = nil
    var retry: (() -> Void)? = nil

    var body: some View {
        HStack {
            Spacer()
            if isLoading {
                ProgressView().tint(OolongTheme.accent)
            } else if let errorMessage {
                HStack(spacing: 8) {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(OolongTheme.errorText)
                        .lineLimit(1)
                    if let retry {
                        Button("重试", action: retry)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(OolongTheme.accentText)
                    }
                }
            } else {
                Text("没有更多了")
                    .font(.caption)
                    .foregroundStyle(OolongTheme.secondaryText)
            }
            Spacer()
        }
        .frame(height: 56)
    }
}

/// Upstream's tab row: the tabs sit in one capsule on an inset surface, and the
/// selected tab is an emphasis bubble that slides between them. Used by the explore
/// and message pages (and the forum list's sort tabs).
struct CapsuleTabRow<T: Hashable>: View {
    @ObservedObject private var settings = SettingsStore.shared
    let tabs: [T]
    let label: (T) -> String
    @Binding var selection: T
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs, id: \.self) { tab in
                let active = tab == selection
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selection = tab }
                } label: {
                    Text(label(tab))
                        .font(.subheadline.weight(active ? .semibold : .regular))
                        .foregroundStyle(active ? Color.primary : OolongTheme.secondaryText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background {
                            if active {
                                Capsule()
                                    .fill(OolongTheme.emphasisSoft)
                                    .matchedGeometryEffect(id: "capsule", in: namespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(OolongTheme.inset, in: Capsule())
    }
}

/// Swipe left/right on a tab's root page to move to the next/previous tab.
/// It lives on the tab's NavigationStack, not on its list: a gesture on
/// the list is starved by the scroll view, which delays touches to its
/// content until it decides the touch is not a vertical scroll. On the
/// stack the gesture sees the touch at once, and the depth gate below keeps
/// pushed pages on the system's back gesture. It runs alongside the list's
/// scroll, so vertical scrolling is untouched; only a clearly horizontal,
/// far-enough swipe moves.
struct TabSwipeModifier: ViewModifier {
    @ObservedObject private var router = Router.shared
    @ObservedObject private var settings = SettingsStore.shared
    /// The live swipe translation, owned by the gesture itself: a
    /// @GestureState resets to its initial value when the gesture ends
    /// OR is cancelled. The Router's dragOffset is only written from
    /// onChanged/onEnded, and onEnded never fires for a cancelled
    /// gesture, so without this the pages could strand mid-offset after
    /// a swipe the list's scroll stole (the build-25 video: the tab had
    /// already flipped to 动态 while the pages sat a third of a page off
    /// for over a second). Watching this state reset is what catches
    /// that case and springs the pages back.
    @GestureState private var swipeTranslation: CGFloat = 0

    /// One page wide: the swipe never moves a tab past its neighbour.
    private var pageWidth: CGFloat { UIScreen.main.bounds.width }

    private var order: [Int] {
        var list = [0, 1, 2, 3]
        if settings.hideExplore { list.removeAll { $0 == 1 } }
        return list
    }

    /// Spring the pages back to the selected tab: the swipe did not commit.
    private func snapBack() {
        withAnimation(.spring(response: 0.3, dampingFraction: 1.0)) {
            router.dragOffset = 0
            router.dragTarget = nil
        }
    }

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                // minimumDistance must stay above zero: at 0 the drag claims
                // the touch the moment it lands, so no tap and no vertical
                // scroll ever reaches the list or a button (build 18 broke
                // both). At 10 a tap never reaches the threshold and the list
                // still gets its scroll, while the stack attachment (not the
                // list) is what took the lag out of the swipe.
                DragGesture(minimumDistance: 10)
                    .updating($swipeTranslation) { value, state, _ in
                        state = value.translation.width
                    }
                    .onChanged { value in
                        // Only the tab's root page swipes: the gesture lives on
                        // the stack, so it also sees pushed pages, where it must
                        // stay out of the way of the system's back gesture. The
                        // depth rule is the same one that hides the floating bar.
                        guard (router.tabDepths[router.selectedTab] ?? 0) == 0,
                              router.openPushes.isEmpty else { return }
                        let dx = value.translation.width
                        let dy = value.translation.height
                        // The swipe locks to horizontal once it starts: before it
                        // starts, the drag must be more horizontal than vertical,
                        // or the list keeps the touch for its scroll; after it
                        // starts, the page keeps following the finger even if the
                        // finger drifts diagonally. The old 2x rule held the page
                        // still until the drag was clearly horizontal, so the page
                        // lagged the finger at the start of every swipe.
                        let dragging = router.dragTarget != nil || router.dragOffset != 0
                        guard dragging || abs(dx) > abs(dy) else { return }
                        guard let current = order.firstIndex(of: router.selectedTab) else { return }
                        let targetIndex = dx < 0 ? current + 1 : current - 1
                        guard targetIndex >= 0, targetIndex < order.count else {
                            // Past the first or last tab: resist a little and
                            // spring back, instead of moving nowhere at all.
                            router.dragTarget = nil
                            router.dragOffset = dx * 0.2
                            return
                        }
                        router.dragTarget = order[targetIndex]
                        router.dragOffset = max(-pageWidth, min(pageWidth, dx))
                    }
                    .onEnded { value in
                        // A fling commits on its predicted end, not just on how
                        // far the finger travelled: a quick flick over a short
                        // distance still moves to the next tab, the way upstream's
                        // pager does. The settle keeps the finger's velocity
                        // (interactive spring) instead of a fixed 0.25s ease, so
                        // the motion continues from where the finger left it.
                        // The target comes from the predicted end direction, not
                        // from router.dragTarget: the safety net below may clear
                        // dragTarget when a cancelled gesture's state resets, and
                        // a stale dragTarget must never commit the wrong tab.
                        let predictedDx = value.predictedEndTranslation.width
                        let predictedDy = value.predictedEndTranslation.height
                        guard abs(predictedDx) > 60, abs(predictedDx) > abs(predictedDy),
                              let current = order.firstIndex(of: router.selectedTab) else {
                            // Not far enough, or not horizontal: snap back.
                            snapBack()
                            return
                        }
                        let targetIndex = predictedDx < 0 ? current + 1 : current - 1
                        guard targetIndex >= 0, targetIndex < order.count else {
                            // Past the first or last tab: snap back.
                            snapBack()
                            return
                        }
                        // Commit: flip the tab and reset the offset in the same
                        // transaction, so the spring carries the pages from where
                        // the finger left them to their settled places.
                        withAnimation(.interactiveSpring(response: 0.35, dampingFraction: 0.9, blendDuration: 0)) {
                            router.selectedTab = order[targetIndex]
                            router.dragOffset = 0
                            router.dragTarget = nil
                        }
                    }
            )
            .onChange(of: swipeTranslation) { value in
                // The gesture state reset to zero: the swipe ended or was
                // cancelled. If onEnded already settled it, the offset is
                // already zero and there is nothing to do. If the offset is
                // still non-zero, onEnded never ran (the gesture was
                // cancelled, e.g. the list's scroll took the touch) — spring
                // the pages back to the selected tab instead of leaving
                // them stranded mid-offset.
                guard value == 0, router.dragOffset != 0 else { return }
                snapBack()
            }
    }
}

extension View {
    /// Swipe left/right to switch tabs, on a tab's root page. The content
    /// follows the finger while swiping, the way upstream's pager does.
    func tabSwipe() -> some View { modifier(TabSwipeModifier()) }
}
