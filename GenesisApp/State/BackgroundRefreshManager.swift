@preconcurrency import BackgroundTasks
import Foundation
@preconcurrency import UserNotifications

@MainActor
public final class BackgroundRefreshManager {
    public static let shared = BackgroundRefreshManager()
    public static let taskIdentifier = "com.genesis.manga.library-refresh"

    private var isRegistered = false
    private var refreshHandler: (@MainActor () async -> Int)?

    private init() {}

    public func register(handler: @escaping @MainActor () async -> Int) {
        self.refreshHandler = handler
        guard !isRegistered else { return }
        isRegistered = true

        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.taskIdentifier, using: nil) { task in
            guard let appRefreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            BackgroundRefreshManager.shared.handleAppRefresh(task: appRefreshTask)
        }
    }

    public func scheduleNextRefresh(intervalHours: Int = 6) {
        let req = BGAppRefreshTaskRequest(identifier: Self.taskIdentifier)
        req.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(max(1, intervalHours) * 3600))
        try? BGTaskScheduler.shared.submit(req)
    }

    public func requestNotificationPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    public func postNewChaptersNotification(count: Int, titles: [String]) {
        guard count > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = count == 1 ? "New Chapter Available" : "\(count) New Chapters Available"
        let preview = titles.prefix(3).joined(separator: ", ")
        content.body = preview.isEmpty
            ? "Open Genesis to read your newly synced chapters."
            : "Updated: \(preview)"
        content.sound = .default

        let req = UNNotificationRequest(
            identifier: "genesis-drop-\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(req)
    }

    private nonisolated func handleAppRefresh(task: BGAppRefreshTask) {
        let work = Task { @MainActor in
            BackgroundRefreshManager.shared.scheduleNextRefresh()
            guard let handler = BackgroundRefreshManager.shared.refreshHandler else {
                task.setTaskCompleted(success: false)
                return
            }
            let updated = await handler()
            task.setTaskCompleted(success: updated >= 0)
        }

        task.expirationHandler = {
            work.cancel()
        }
    }
}
