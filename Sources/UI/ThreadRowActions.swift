import SwiftUI

/// The like and open actions shared by every thread list: 发现, 吧内列表, 收藏,
/// 赞过的, 话题详情. One instance per list keeps its own like flips and the
/// thread the comment button opened, so every row behaves the same.
@MainActor
final class ThreadRowActions: ObservableObject {
    /// The thread the comment button opened; drives navigation so the button does
    /// not depend on the row's own tap.
    @Published var selectedThread: ThreadSummary?
    @Published var showLogin = false
    /// A Bool binding for the iOS 16 navigationDestination(isPresented:) form:
    /// navigationDestination(item:) needs iOS 17, and this project targets iOS 16.
    var isThreadPresented: Binding<Bool> {
        Binding(
            get: { self.selectedThread != nil },
            set: { if !$0 { self.selectedThread = nil } }
        )
    }
    /// Like flips made from this list, keyed by thread id: the server's hasAgree
    /// is the base, a tap here overrides it until the list reloads.
    @Published private(set) var agreeOverrides: [Int64: Bool] = [:]

    func isLiked(_ thread: ThreadSummary) -> Bool {
        agreeOverrides[thread.id] ?? thread.hasAgree
    }

    /// Likes or unlikes a thread from the list, the way the Android app's feed
    /// card does: the thread itself, identified by its first floor. Returns an
    /// error message when the call fails, nil when it went through.
    func agree(_ thread: ThreadSummary, account: AccountModel) async -> String? {
        guard account.isSignedIn else { showLogin = true; return nil }
        guard thread.firstPostId != 0 else {
            // The server did not send this thread's first floor; liking needs it,
            // so open the thread, where the first floor is known.
            selectedThread = thread
            return nil
        }
        let liked = isLiked(thread)
        do {
            _ = try await FormAPI.shared.opAgree(
                target: .thread(threadId: thread.id, firstPostId: thread.firstPostId),
                forumId: thread.forumId,
                undo: liked
            )
            agreeOverrides[thread.id] = !liked
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
