import FamilyControls
import Foundation
import ManagedSettings

#if targetEnvironment(simulator)
/// Sample identifiers only. The simulator has no authorized Screen Time picker.
enum SampleApp: String, CaseIterable, Codable, Identifiable {
    case wechat, douyin, maps, drawing, piano, books, camera, puzzle, calculator
    var id: Self { self }
}
#endif

struct TimedApps: Codable, Equatable {
    // Older records had no explicit scope or removal preference. Never widen
    // the restrictions of a saved selection when updating the app.
    private var savedScope: LimitScope?
    private var removalProtection: Bool?

    init(scope: LimitScope = .wholeDevice) {
        savedScope = scope
        removalProtection = AccessRule.defaultPreventRemoval
    }

    // Apply new defaults only to the draft the parent is reviewing. Restoring
    // an older timer with no saved preference must leave its policy unchanged.
    mutating func prepareForConfirmation(onChildDevice: Bool) {
        // Family Sharing protects this app without blocking deletion of all apps.
        removalProtection = onChildDevice ? nil : (removalProtection ?? AccessRule.defaultPreventRemoval)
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
    private static let settings = ManagedSettingsStore(named: .init("HappyTime"))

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
