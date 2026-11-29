import BackgroundTasks
import SwiftUI
import VoltGuardiOSCore

@main
struct VoltGuardAppEntry: App {
    @Environment(\.scenePhase) private var scenePhase
    private static let refreshTaskID = "id.zixew.voltguard.ios.refresh"

    init() {
        #if os(iOS)
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.refreshTaskID, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Self.scheduleBackgroundRefresh()
            let runner = Task {
                await VoltGuardiOSStore.performBackgroundRefresh()
                refreshTask.setTaskCompleted(success: true)
            }
            refreshTask.expirationHandler = {
                runner.cancel()
            }
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            VoltGuardiOSRootView()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .background {
                Self.scheduleBackgroundRefresh()
            }
        }
    }

    private static func scheduleBackgroundRefresh() {
        #if os(iOS)
        let request = BGAppRefreshTaskRequest(identifier: refreshTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
        #endif
    }
}
