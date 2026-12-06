import SwiftUI

/// The emoticon sheet a reply can pull up: the pictures Tieba keeps for image_emoticonN, tapped to
/// drop that token into the text.
struct EmoticonPicker: View {
    @ObservedObject private var settings = SettingsStore.shared
    let onPick: (String) -> Void

    @ObservedObject private var store = EmoticonStore.shared

    /// Which ids the server actually has pictures for: 1 through 50, then 61 onward.
    private static let ids: [Int] = Array(1...50) + Array(61...90)

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(Self.ids, id: \.self) { number in
                    Button {
                        onPick("image_emoticon\(number)")
                    } label: {
                        cell(number)
                    }
                    .buttonStyle(PressButtonStyle(scale: 0.9))
                }
            }
            .padding(OolongTheme.padding)
        }
        .frame(height: 240)
    }

    @ViewBuilder
    private func cell(_ number: Int) -> some View {
        let id = "image_emoticon\(number)"
        ZStack {
            if let image = store.image(id) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .transition(.opacity)
            } else {
                Text("\(number)")
                    .font(.system(size: 11))
                    .foregroundStyle(OolongTheme.secondaryText)
                    .transition(.opacity)
            }
        }
        .animation(OolongMotion.fadeIn, value: store.image(id) != nil)
        .frame(width: 48, height: 48)
        .background(OolongTheme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
