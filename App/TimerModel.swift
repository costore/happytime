import DeviceActivity
import FamilyControls
import Foundation
import SwiftUI

@MainActor
final class TimerModel: ObservableObject {
    enum Panel: String, Identifiable {
        case custom, settings, start, manage, chooseApps, viewApps
        var id: String { rawValue }
    }

    @Published private(set) var record = FamilyRecord()
    @Published private(set) var remaining = 0
    @Published private(set) var storageError = false
    @Published private(set) var monitoringIssue = false
    @Published var minutes = 30
    @Published var panel: Panel?

    private var store: FamilyStore {
        get throws { try FamilyStore(directory: AppGroup.directory()) }
    }

    var locked: Bool { record.session?.isLocked == true }

    static var approved: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        let status = AuthorizationCenter.shared.authorizationStatus
        if #available(iOS 26.4, *), status == .approvedWithDataAccess { return true }
        return status == .approved
        #endif
    }

    static func canStart(with selection: TimedApps) -> Bool {
        approved && selection.isValid
    }

    func restore() {
        do {
            let now = Date()
            let state = try store.refresh(at: now, apply: Protection.enforce)
            record = state
            remaining = state.session?.remaining(at: now) ?? 0
            if let session = state.session { minutes = session.minutes }
            storageError = false
            restoreMonitoring()
            if locked && panel == .viewApps { panel = nil }
            if AppGroup.takeRequest(), state.session != nil { panel = .manage }
        } catch {
            storageError = true
        }
    }

    private func restoreMonitoring() {
        monitoringIssue = Self.approved && !Protection.repair(record.session, at: .now)
    }

    func tick() {
        guard let session = record.session, !session.isLocked, !storageError else { return }
        let seconds = session.remaining(at: .now)
        if seconds == 0 { restore() }
        else if seconds != remaining { remaining = seconds }
    }

    func start(minutes: Int, selection: TimedApps) throws {
        guard Self.canStart(with: selection),
              let next = PlaySession(minutes: minutes, now: .now) else { throw TimerIssue.configuration }
        let previous = record.session
        do { try Protection.register(next) }
        catch { throw TimerIssue.monitor }
        do {
            record = try store.update({
                $0 = FamilyRecord(session: next, selection: selection)
            }, apply: Protection.enforce)
        } catch {
            Protection.cancel(next)
            throw error
        }
        Protection.cancel(previous)
        monitoringIssue = false
        self.minutes = minutes
        remaining = next.remaining(at: .now)
        panel = nil
    }

    func saveSelection(_ selection: TimedApps) throws {
        guard Self.canStart(with: selection) else { throw TimerIssue.configuration }
        record = try store.update({ $0.selection = selection }, apply: Protection.enforce)
        restoreMonitoring()
    }

    func unlock() throws {
        let previous = record.session
        record = try store.update({ $0.session = nil }, apply: Protection.enforce)
        Protection.cancel(previous)
        monitoringIssue = false
        remaining = 0
        panel = nil
    }

    enum TimerIssue: LocalizedError {
        case configuration, monitor
        var errorDescription: String? {
            switch self {
            case .configuration: return localized("请先授权屏幕使用时间，并确认限时范围。")
            case .monitor: return localized("系统未能开启计时限制，请检查屏幕使用时间权限后重试。")
            }
        }
    }
}
