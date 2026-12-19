import Foundation

enum LimitScope: String, Codable {
    case wholeDevice, selected
}

/// One deadline for the entire session. Protection against deletion is a
/// separate parent choice and must not block app use before that deadline.
struct AccessRule: Equatable {
    static let defaultPreventRemoval = true
    private let shields: LimitScope?
    let denyAppRemoval: Bool

    init(scope: LimitScope?, session: PlaySession?, at now: Date,
         preventRemoval: Bool = AccessRule.defaultPreventRemoval) {
        guard let session, let scope else {
            shields = nil
            denyAppRemoval = false
            return
        }
        shields = session.remaining(at: now) == 0 ? scope : nil
        denyAppRemoval = preventRemoval
    }

    var shieldAllCategories: Bool { shields == .wholeDevice }

    /// A nil value removes any explicit application shield from our store.
    func applicationSetting<App: Hashable>(_ selected: Set<App>) -> Set<App>? {
        shields == .selected && !selected.isEmpty ? selected : nil
    }

    func shieldedApps<App: Hashable>(_ selected: Set<App>, among available: Set<App>) -> Set<App> {
        if shieldAllCategories { return available }
        return applicationSetting(selected)?.intersection(available) ?? []
    }

    static func valid(apps: Int, scope: LimitScope = .selected) -> Bool {
        scope == .wholeDevice || (1...50).contains(apps)
    }
}
