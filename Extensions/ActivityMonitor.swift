import DeviceActivity
import Foundation
import OSLog

final class ActivityMonitor: DeviceActivityMonitor {
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard let id = Protection.sessionID(for: activity) else { return }
        do {
            let store = try FamilyStore(directory: AppGroup.directory())
            try store.refresh(at: .now, from: id, apply: Protection.enforce)
        } catch {
            Logger().error("Could not apply the family limit: \(error.localizedDescription, privacy: .private)")
        }
    }
}
