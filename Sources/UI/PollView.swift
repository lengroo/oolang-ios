import SwiftUI

/// A thread's vote: the choices with their counts, and the voting itself.
struct PollView: View {
    let poll: Poll
    let threadId: Int64
    let forumId: Int64
    let onNeedLogin: () -> Void
    let onVoted: () async -> Void

    @EnvironmentObject private var account: AccountModel
    @State private var selected: Set<Int> = []
    @State private var voting = false
    @State private var justVoted = false
    @State private var errorMessage: String?

    /// The choices this account already picked, from the vote's own record.
    private var picked: Set<Int> {
        Set(poll.polledValue.split(separator: ",").compactMap { Int($0) })
    }

    private var showsResults: Bool { poll.isPolled || justVoted }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(poll.title.isEmpty ? "投票" : poll.title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(poll.totalVotes) 票")
                    .font(.caption)
                    .foregroundStyle(OolongTheme.secondaryText)
            }
            ForEach(poll.options) { option in
                optionRow(option)
            }
            if !showsResults {
                Button {
                    Task { await vote() }
                } label: {
                    Text(voting ? "提交中…" : "投票")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(OolongTheme.accentDeep)
                .disabled(selected.isEmpty || voting)
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(OolongTheme.errorText)
            }
        }
        .padding()
        .background(OolongTheme.card, in: RoundedRectangle(cornerRadius: OolongTheme.cardRadius, style: .continuous))
        .padding(.horizontal, OolongTheme.padding)
        .padding(.vertical, 8)
    }

    private func optionRow(_ option: PollOption) -> some View {
        let share = Double(option.votes) / Double(max(poll.totalVotes, 1))
        // The picked or chosen option sits on the accent tint, so the state reads at a
        // glance instead of only from the small check mark.
        let highlighted = showsResults ? picked.contains(option.id) : selected.contains(option.id)
        return Button {
            guard !showsResults else { return }
            if poll.isMulti {
                if selected.contains(option.id) {
                    selected.remove(option.id)
                } else {
                    selected.insert(option.id)
                }
            } else {
                selected = [option.id]
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    if !showsResults {
                        Image(systemName: selected.contains(option.id)
                              ? (poll.isMulti ? "checkmark.square.fill" : "checkmark.circle.fill")
                              : (poll.isMulti ? "square" : "circle"))
                            .foregroundStyle(selected.contains(option.id) ? OolongTheme.accentText : OolongTheme.secondaryText)
                    }
                    Text(option.text)
                        .font(.subheadline)
                        .lineLimit(2)
                    Spacer()
                    if showsResults {
                        Text("\(Int(share * 100))%")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(OolongTheme.secondaryText)
                        Text("\(option.votes)")
                            .font(.caption)
                            .foregroundStyle(OolongTheme.secondaryText)
                        if picked.contains(option.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(OolongTheme.accentText)
                        }
                    } else if !option.image.isEmpty {
                        PhotoImage(url: URL(string: option.image))
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                if showsResults {
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(OolongTheme.separator)
                            Capsule()
                                .fill(OolongTheme.accent)
                                .frame(width: max(8, geometry.size.width * share))
                        }
                    }
                    .frame(height: 8)
                }
            }
            .padding(10)
            .background(highlighted ? OolongTheme.accentSoft : Color.clear, in: RoundedRectangle(cornerRadius: OolongTheme.smallRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(showsResults)
    }

    private func vote() async {
        guard account.isSignedIn else { onNeedLogin(); return }
        guard !selected.isEmpty, !voting else { return }
        voting = true
        defer { voting = false }
        do {
            try await ProtobufAPI.shared.vote(threadId: threadId, forumId: forumId, optionIds: Array(selected))
            justVoted = true
            errorMessage = nil
            await onVoted()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
