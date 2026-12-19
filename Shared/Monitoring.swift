import DeviceActivity
import Foundation

protocol ActivityScheduling {
    var activities: [DeviceActivityName] { get }
    func startMonitoring(_ activity: DeviceActivityName, during schedule: DeviceActivitySchedule,
                         events: [DeviceActivityEvent.Name: DeviceActivityEvent]) throws
    func stopMonitoring(_ activities: [DeviceActivityName])
}

extension DeviceActivityCenter: ActivityScheduling {}

extension Protection {
    private enum Monitor: String, CaseIterable {
        // Keep the original one-shot identifier so upgrades retain live timers.
        case deadline = "happy-time."
        case recovery = "happy-time.recovery."
        case followUp = "happy-time.followup."

        func name(_ session: PlaySession) -> DeviceActivityName {
            DeviceActivityName(rawValue + session.id.uuidString)
        }
    }

    private static var systemCenter: (any ActivityScheduling)? {
        #if targetEnvironment(simulator)
        nil
        #else
        DeviceActivityCenter()
        #endif
    }

    static func name(_ session: PlaySession) -> DeviceActivityName {
        Monitor.deadline.name(session)
    }

    static func sessionID(for name: DeviceActivityName) -> UUID? {
        for kind in Monitor.allCases where name.rawValue.hasPrefix(kind.rawValue) {
            let suffix = name.rawValue.dropFirst(kind.rawValue.count)
            if let id = UUID(uuidString: String(suffix)) { return id }
        }
        return nil
    }

    static func schedule(for session: PlaySession) -> DeviceActivitySchedule {
        let window = session.monitorWindow
        return makeSchedule(window, anchoredAt: window.end, repeating: false)
    }

    private static func makeSchedule(_ window: DateInterval, anchoredAt deadline: Date,
                                     repeating: Bool) -> DeviceActivitySchedule {
        var calendar = Calendar(identifier: .gregorian)
        var fields: Set<Calendar.Component> = [.calendar, .timeZone, .hour, .minute, .second]
        if !repeating { fields.formUnion([.year, .month, .day]) }
        // Use one UTC offset for all boundaries, including across a DST transition.
        let offset = TimeZone.current.secondsFromGMT(for: deadline)
        calendar.timeZone = TimeZone(secondsFromGMT: offset) ?? .current
        return DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(fields, from: window.start),
            intervalEnd: calendar.dateComponents(fields, from: window.end),
            repeats: repeating
        )
    }

    private typealias Entry = (name: DeviceActivityName, schedule: DeviceActivitySchedule)

    private static func plan(for session: PlaySession) -> [Entry] {
        // A powered-off phone can miss an interval entirely. Give the system
        // a start callback at expiry and an independent end one minute later.
        // The two overlapping windows cover every subsequent day, without
        // granting time at midnight or depending on the main app launching.
        let halfDay: TimeInterval = 12 * 3600
        let end = session.monitorWindow.end
        let first = DateInterval(start: end, duration: halfDay + 60)
        let second = DateInterval(start: end.addingTimeInterval(halfDay), duration: halfDay + 60)
        return [
            (name(session), schedule(for: session)),
            (Monitor.recovery.name(session), makeSchedule(first, anchoredAt: end, repeating: true)),
            (Monitor.followUp.name(session), makeSchedule(second, anchoredAt: end, repeating: true))
        ]
    }

    static func register(_ session: PlaySession, center: (any ActivityScheduling)? = systemCenter) throws {
        guard let center else { return }
        // New grants always have fresh IDs. Keep the previous grant intact
        // until every monitor is installed and the app commits the new grant.
        var installed: [DeviceActivityName] = []
        do {
            for entry in plan(for: session) {
                try center.startMonitoring(entry.name, during: entry.schedule, events: [:])
                installed.append(entry.name)
            }
        } catch {
            if !installed.isEmpty { center.stopMonitoring(installed) }
            throw error
        }
    }

    static func cancel(_ session: PlaySession?, center: (any ActivityScheduling)? = systemCenter) {
        guard let session, let center else { return }
        center.stopMonitoring(Monitor.allCases.map { $0.name(session) })
    }

    /// Called from the foreground only. Do not re-enter DeviceActivityCenter
    /// from a monitor callback, or while holding the shared session file lock.
    static func repair(_ session: PlaySession?, at now: Date,
                       center: (any ActivityScheduling)? = systemCenter) -> Bool {
        guard let center else { return true }
        let wanted = session.map { grant in
            plan(for: grant).filter { $0.schedule.repeats || grant.remaining(at: now) > 0 }
        } ?? []
        let names = Set(wanted.map(\.name))
        let existing = Set(center.activities)
        let obsolete = existing.filter { !names.contains($0) && sessionID(for: $0) != nil }
        if !obsolete.isEmpty { center.stopMonitoring(Array(obsolete)) }
        var complete = true
        for entry in wanted where !existing.contains(entry.name) {
            do { try center.startMonitoring(entry.name, during: entry.schedule, events: [:]) }
            catch { complete = false } // Keep all the other working monitors.
        }
        return complete
    }
}
