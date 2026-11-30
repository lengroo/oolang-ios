import Foundation
import BackgroundTasks
import UIKit

/// Wakes the app up now and then to sign the forums the account follows, the way the Android app
/// does with WorkManager. iOS decides when a background task actually runs, so the time in the
/// settings is a wish, not a promise.
final class BackgroundSigner {
    static let shared = BackgroundSigner()
    static let taskIdentifier = "oolong.client.sign"

    private init() {}

    /// Registers the task. Called once, before the app finishes launching.
    func register() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: Self.taskIdentifier,
            using: nil
        ) { task in
            guard let task = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            self.handle(task)
        }
    }

    /// Asks the system for the next run, at the hour the settings name.
    func schedule() {
        guard SettingsStore.shared.autoSign else {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskIdentifier)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: Self.taskIdentifier)
        request.earliestBeginDate = Self.nextRunDate()
        do {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskIdentifier)
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // The system refuses when the app has no background entitlement; nothing to do then.
        }
    }

    private static func nextRunDate() -> Date {
        let parts = SettingsStore.shared.autoSignTime.split(separator: ":")
        let hour = Int(parts.first ?? "9") ?? 9
        let minute = parts.count > 1 ? (Int(parts[1]) ?? 0) : 0
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = hour
        components.minute = minute
        var date = calendar.date(from: components) ?? Date()
        if date <= Date() {
            date = calendar.date(byAdding: .day, value: 1, to: date) ?? date
        }
        return date
    }

    private func handle(_ task: BGAppRefreshTask) {
        schedule()

        let work = Task {
            var success = false
            if let session = SessionStore.shared.session {
                success = await Self.signAll(session: session)
            }
            task.setTaskCompleted(success: success)
        }

        task.expirationHandler = {
            work.cancel()
        }
    }

    /// Signs every forum the account follows, through the same flow the manual button uses.
    static func signAll(session: Session) async -> Bool {
        guard session.tbs != nil else { return false }
        do {
            let report = try await SignAll.run()
            return report.failed == 0
        } catch {
            return false
        }
    }
}

/// The app delegate the background task needs; SwiftUI owns everything else.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        BackgroundSigner.shared.register()
        BackgroundSigner.shared.schedule()
        return true
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        BackgroundSigner.shared.schedule()
    }
}
