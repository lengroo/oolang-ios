import Foundation

/// Signing in to every forum the account follows, the way OKSigner does it on Android.
///
/// The flow is not "send every id to msign": the server only covers forums at or above a level it
/// names, and only as many at a time as it allows. Anything outside those limits is signed one by
/// one with c/c/forum/sign, and a forum already signed today is skipped.
enum SignAll {
    struct Report {
        var signed = 0
        var skipped = 0
        var failed = 0

        var summary: String {
            if signed == 0 && failed == 0 && skipped > 0 { return "今天已经签过 \(skipped) 个吧" }
            var parts = ["签到成功 \(signed) 个吧"]
            if skipped > 0 { parts.append("跳过已签 \(skipped)") }
            if failed > 0 { parts.append("失败 \(failed)") }
            return parts.joined(separator: "，")
        }
    }

    private static let maxPerRequest = 50

    /// Signs every followed forum. Reports as it goes so a caller can show progress.
    static func run(progress: ((String) -> Void)? = nil) async throws -> Report {
        var report = Report()

        // 1. What one-click sign-in covers. When the server will not say, every forum is fair
        // game and the batch limit carries it — a failed lookup should not stop the sign-in.
        let limits = try? await FormAPI.shared.signForumList()
        let lowestLevel = limits?.minLevel ?? 0
        var budget = limits?.stepNumber ?? maxPerRequest

        // 2. The forums, a page at a time.
        var forums: [ForumSummary] = []
        var page = 1
        while page <= 10 {
            // Only the first page has to arrive: losing page three does not undo pages one and two.
            guard let result = try? await FormAPI.shared.followedForums(page: page, pageSize: 50) else {
                if page == 1 { throw TiebaClientError.unreadable("拿不到关注的吧") }
                break
            }
            forums.append(contentsOf: result.forums)
            if !result.hasMore || result.forums.isEmpty { break }
            page += 1
        }

        if forums.isEmpty { return report }

        // 3. Forums already signed today are not asked about again.
        let pending = forums.filter { !$0.isSigned }
        report.skipped = forums.count - pending.count
        if pending.isEmpty { return report }

        // 4. One-click sign-in covers the eligible ones, as many as the server allows.
        var eligible: [Int64] = []
        for forum in pending where forum.level >= lowestLevel && budget > 0 {
            eligible.append(forum.id)
            budget -= 1
        }

        var index = 0
        while index < eligible.count {
            let batch = Array(eligible[index..<min(index + maxPerRequest, eligible.count)])
            progress?("正在签到 \(index + 1)–\(index + batch.count) 个吧…")
            do {
                let result = try await FormAPI.shared.multiSign(forumIds: batch)
                report.signed += result.signedCount
                report.failed += result.failedCount
            } catch {
                report.failed += batch.count
            }
            index += maxPerRequest
        }

        // 5. Whatever one-click signing could not take, goes one forum at a time.
        let remaining = pending.filter { !eligible.contains($0.id) }
        for forum in remaining {
            progress?("正在签到 \(forum.name)")
            do {
                let result = try await FormAPI.shared.signForum(forumId: forum.id, forumName: forum.name)
                if result.isSigned { report.signed += 1 } else { report.failed += 1 }
            } catch {
                report.failed += 1
            }
        }

        return report
    }
}
