import SwiftUI

/// The reply sheet: c/c/post/add, with the business fields PostRepository.toRequest sends.
struct ReplyComposer: View {
    let threadId: Int64
    let forumId: Int64
    let forumName: String
    let replyTo: PostModel?

    @EnvironmentObject private var account: AccountModel
    @Environment(\.dismiss) private var dismiss

    @State private var content = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var didPost = false

    init(threadId: Int64, forumId: Int64, forumName: String, replyTo: PostModel?) {
        self.threadId = threadId
        self.forumId = forumId
        self.forumName = forumName
        self.replyTo = replyTo
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                if let replyTo, let author = replyTo.author {
                    Text("回复 \(author.displayName) 的 \(replyTo.floorLabel)")
                        .font(.caption)
                        .foregroundStyle(OolongTheme.secondaryText)
                        .padding(.horizontal)
                }

                TextEditor(text: $content)
                    .font(.body)
                    .padding(8)
                    .frame(minHeight: 180)
                    .background(OolongTheme.card, in: RoundedRectangle(cornerRadius: OolongTheme.corner, style: .continuous))
                    .padding(.horizontal)

                if let errorMessage {
                    Text(errorMessage).font(.footnote).foregroundStyle(.red).padding(.horizontal)
                }

                if didPost {
                    Text("已发送").font(.footnote).foregroundStyle(OolongTheme.accent).padding(.horizontal)
                }

                Spacer()
            }
            .padding(.top, 8)
            .navigationTitle("回复")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await send() }
                    } label: {
                        if isSending { ProgressView() } else { Text("发送").bold() }
                    }
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
                }
            }
        }
    }

    private func send() async {
        isSending = true
        errorMessage = nil
        defer { isSending = false }
        do {
            let text = content.trimmingCharacters(in: .whitespacesAndNewlines)
            _ = try await OolongAPI.shared.addPost(
                threadId: threadId,
                forumId: forumId,
                forumName: forumName,
                content: text,
                replyToPostId: replyTo?.id,
                replyToUserId: replyTo?.author?.id,
                posterName: account.user?.displayName ?? ""
            )
            didPost = true
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
