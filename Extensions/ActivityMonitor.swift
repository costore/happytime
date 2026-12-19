import DeviceActivity
import Foundation
import OSLog

final class ActivityMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        checkDeadline(for: activity)
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        checkDeadline(for: activity)
    }

    private func checkDeadline(for activity: DeviceActivityName) {
        guard let id = Protection.sessionID(for: activity) else { return }
        do {
            let store = try FamilyStore(directory: AppGroup.directory())
            try store.refresh(at: .now, from: id, apply: Protection.enforce)
        } catch {
            Logger().error("Could not apply the family limit: \(error.localizedDescription, privacy: .private)")
        }
    }
}
