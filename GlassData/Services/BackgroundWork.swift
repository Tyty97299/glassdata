import BackgroundTasks
import Foundation
import UIKit

/// The background side of the sampler: a refresh about every fifteen minutes when iOS allows,
/// and a longer catch-up. Both take one sample the moment they wake.
enum BackgroundWork {
    static let refreshID = "com.tyty97299.glassdata.refresh"
    static let processingID = "com.tyty97299.glassdata.catchup"

    /// Call once, at launch, before the app finishes starting.
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshID, using: nil) { task in
            run(task, source: .background)
        }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: processingID, using: nil) { task in
            run(task, source: .processing)
        }
    }

    /// Asks iOS for the next window. A new request replaces the old one.
    static func schedule() {
        let refresh = BGAppRefreshTaskRequest(identifier: refreshID)
        refresh.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(refresh)

        let catchUp = BGProcessingTaskRequest(identifier: processingID)
        catchUp.requiresNetworkConnectivity = false
        catchUp.requiresExternalPower = false
        catchUp.earliestBeginDate = Date(timeIntervalSinceNow: 2 * 60 * 60)
        try? BGTaskScheduler.shared.submit(catchUp)
    }

    /// True when iOS allows background refresh for this app.
    @MainActor
    static var refreshAllowed: Bool {
        UIApplication.shared.backgroundRefreshStatus == .available
    }

    private static func run(_ task: BGTask, source: DeviceSampler.Source) {
        let box = TaskBox(task)
        task.expirationHandler = {
            box.task.setTaskCompleted(success: false)
        }
        Task { @MainActor in
            let store = UsageStore()
            store.catchUpSample(source: source)
            box.task.setTaskCompleted(success: true)
            BackgroundWork.schedule()
        }
    }
}

/// `BGTask` is not sendable, so it travels in a small box.
private final class TaskBox: @unchecked Sendable {
    let task: BGTask

    init(_ task: BGTask) {
        self.task = task
    }
}
