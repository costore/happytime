import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

#if targetEnvironment(simulator)
/// Sample identifiers only. The simulator has no authorized Screen Time picker.
enum SampleApp: String, CaseIterable, Codable, Identifiable {
    case wechat, douyin, maps, drawing, piano, books, camera, puzzle, calculator
    var id: Self { self }

    var title: String {
        switch self {
        case .wechat: return "微信"
        case .douyin: return "抖音"
        case .maps: return "地图"
        case .drawing: return "画板"
        case .piano: return "钢琴"
        case .books: return "阅读"
        case .camera: return "相机"
        case .puzzle: return "拼图"
        case .calculator: return "计算器"
        }
    }

    var symbol: String {
        switch self {
        case .wechat: return "bubble.left.and.bubble.right.fill"
        case .douyin: return "music.note"
        case .maps: return "map.fill"
        case .drawing: return "paintpalette.fill"
        case .piano: return "pianokeys"
        case .books: return "book.fill"
        case .camera: return "camera.fill"
        case .puzzle: return "puzzlepiece.fill"
        case .calculator: return "plus.forwardslash.minus"
        }
    }
}
#endif

struct TimedApps: Codable, Equatable {
    // Older records had no explicit scope or removal preference. Never widen
    // the restrictions of a saved selection when updating the app.
    private var savedScope: LimitScope?
    private var removalProtection: Bool?

    init(scope: LimitScope = .wholeDevice) {
        savedScope = scope
    }

    var scope: LimitScope {
        get { savedScope ?? .selected }
        set { savedScope = newValue }
    }

    var preventRemoval: Bool {
        get { removalProtection == true }
        set { removalProtection = newValue }
    }

    #if targetEnvironment(simulator)
    var samples: Set<SampleApp> = []
    var appCount: Int { samples.count }
    #else
    var activities = FamilyActivitySelection(includeEntireCategory: true)
    var appCount: Int { activities.applicationTokens.count }
    #endif

    var isValid: Bool { AccessRule.valid(apps: appCount, scope: scope) }
    var summary: String {
        if scope == .wholeDevice { return "整机计时" }
        return appCount == 0 ? "请选择应用" : "已选 \(appCount) 个"
    }
}

extension SessionRecord where Selection == TimedApps {
    func rule(at now: Date) -> AccessRule {
        AccessRule(scope: selection?.scope, session: session, at: now,
                   preventRemoval: selection?.preventRemoval == true)
    }

    #if targetEnvironment(simulator)
    func shieldedApps(at now: Date) -> Set<SampleApp> {
        rule(at: now).shieldedApps(selection?.samples ?? [], among: Set(SampleApp.allCases))
    }
    #endif
}

typealias FamilyRecord = SessionRecord<TimedApps>
typealias FamilyStore = SessionStore<TimedApps>

// These native policy values can be checked without writing to a device.
extension AccessRule {
    var removalSetting: Bool? { denyAppRemoval ? true : nil }

    var appCategories: ShieldSettings.ActivityCategoryPolicy<Application>? {
        shieldAllCategories ? .all(except: []) : nil
    }

    var siteCategories: ShieldSettings.ActivityCategoryPolicy<WebDomain>? {
        shieldAllCategories ? .all(except: []) : nil
    }
}

enum Protection {
    private static let prefix = "happy-time."
    private static let settings = ManagedSettingsStore(named: .init("HappyTime"))

    static func schedule(for session: PlaySession) -> DeviceActivitySchedule {
        let window = session.monitorWindow
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let fields: Set<Calendar.Component> = [.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second]
        return DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(fields, from: window.start),
            intervalEnd: calendar.dateComponents(fields, from: window.end),
            repeats: false
        )
    }

    static func name(_ session: PlaySession) -> DeviceActivityName {
        DeviceActivityName(prefix + session.id.uuidString)
    }

    static func sessionID(for name: DeviceActivityName) -> UUID? {
        guard name.rawValue.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(name.rawValue.dropFirst(prefix.count)))
    }

    static func register(_ session: PlaySession) throws {
        #if !targetEnvironment(simulator)
        try DeviceActivityCenter().startMonitoring(name(session), during: schedule(for: session))
        #endif
    }

    static func cancel(_ session: PlaySession?) {
        #if !targetEnvironment(simulator)
        guard let session else { return }
        DeviceActivityCenter().stopMonitoring([name(session)])
        #endif
    }

    static func enforce(_ record: FamilyRecord) {
        #if !targetEnvironment(simulator)
        let rule = record.rule(at: .now)
        let selected = record.selection?.activities.applicationTokens ?? []
        // Write the entire policy to this app's own named store. In particular,
        // clear all old category shields when restarting in selected mode.
        settings.application.denyAppRemoval = rule.removalSetting
        settings.shield.applications = rule.applicationSetting(selected)
        settings.shield.applicationCategories = rule.appCategories
        settings.shield.webDomainCategories = rule.siteCategories
        settings.shield.webDomains = nil
        #endif
    }
}
