import SwiftUI

/// A round avatar with a fallback initial, used by every list.
struct AvatarView: View {
    let url: URL?
    let name: String
    var size: CGFloat = 36

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var fallback: some View {
        ZStack {
            OolongTheme.card
            Text(name.first.map(String.init) ?? "吧")
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(OolongTheme.secondaryText)
        }
    }
}

/// A picture inside a post or a thread preview, laid out in the list.
struct ContentImageView: View {
    let content: RichContent
    var maxWidth: CGFloat = 220

    var body: some View {
        if let url = content.imageURL {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                case .failure:
                    Color(uiColor: .tertiarySystemFill)
                        .overlay(Image(systemName: "photo").foregroundStyle(OolongTheme.secondaryText))
                default:
                    Color(uiColor: .tertiarySystemFill)
                }
            }
            .frame(maxWidth: maxWidth, maxHeight: 200)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}

/// A neutral tag, such as 置顶 or 精品.
struct TagBadge: View {
    let text: String
    var tint: Color = OolongTheme.accent

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .foregroundStyle(tint)
    }
}

/// The one place a load error shows up, with a retry.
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
        .foregroundStyle(.white)
        .padding(10)
        .background(Color.red.opacity(0.85), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
